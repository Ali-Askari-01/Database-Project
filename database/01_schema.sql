/* =====================================================================
   OEMS - Online Examination Management System
   01_schema.sql : database + tables, keys, CHECK constraints
   Target : SQL Server 2022 (Express is fine)
   Run    : via database\run_all.ps1  (DROPS and recreates OEMS_DB)
   All timestamps are stored in UTC (DATETIME2, SYSUTCDATETIME()).
   ===================================================================== */
USE master;
GO
IF DB_ID(N'OEMS_DB') IS NOT NULL
BEGIN
    ALTER DATABASE OEMS_DB SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE OEMS_DB;
END
GO
CREATE DATABASE OEMS_DB;
GO
USE OEMS_DB;
GO

/* ---------- 1. Accounts & academic structure ------------------------ */
CREATE TABLE dbo.Admin (
    AdminID       INT IDENTITY(1,1) CONSTRAINT PK_Admin PRIMARY KEY,
    Name          NVARCHAR(100) NOT NULL,
    Email         NVARCHAR(150) NOT NULL CONSTRAINT UQ_Admin_Email UNIQUE,
    PasswordHash  VARCHAR(255)  NOT NULL,           -- bcrypt hash, never plain text (FR-A3)
    PasswordChangedAt DATETIME2(0) NULL,            -- sessions issued before this are rejected
    CreatedAt     DATETIME2(0)  NOT NULL CONSTRAINT DF_Admin_Created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_Admin_Email CHECK (Email LIKE '%_@_%._%')
);

CREATE TABLE dbo.Subject (
    SubjectID     INT IDENTITY(1,1) CONSTRAINT PK_Subject PRIMARY KEY,
    SubjectCode   VARCHAR(20)   NOT NULL CONSTRAINT UQ_Subject_Code UNIQUE,
    SubjectName   NVARCHAR(100) NOT NULL CONSTRAINT UQ_Subject_Name UNIQUE,
    CreatedByAdminID INT NULL
        CONSTRAINT FK_Subject_Admin REFERENCES dbo.Admin(AdminID) ON DELETE SET NULL,
    CreatedAt     DATETIME2(0)  NOT NULL CONSTRAINT DF_Subject_Created DEFAULT SYSUTCDATETIME()
);

CREATE TABLE dbo.Teacher (
    TeacherID     INT IDENTITY(1,1) CONSTRAINT PK_Teacher PRIMARY KEY,
    Name          NVARCHAR(100) NOT NULL,
    Email         NVARCHAR(150) NOT NULL CONSTRAINT UQ_Teacher_Email UNIQUE,
    PasswordHash  VARCHAR(255)  NOT NULL,
    PasswordChangedAt DATETIME2(0) NULL,
    SubjectID     INT NOT NULL CONSTRAINT FK_Teacher_Subject REFERENCES dbo.Subject(SubjectID),
    IsActive      BIT NOT NULL CONSTRAINT DF_Teacher_Active DEFAULT 1,
    CreatedByAdminID INT NULL
        CONSTRAINT FK_Teacher_Admin REFERENCES dbo.Admin(AdminID) ON DELETE SET NULL,
    CreatedAt     DATETIME2(0)  NOT NULL CONSTRAINT DF_Teacher_Created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_Teacher_Email CHECK (Email LIKE '%_@_%._%'),
    -- target of composite FKs below: guarantees "teacher X belongs to subject Y"
    CONSTRAINT UQ_Teacher_IdSubject UNIQUE (TeacherID, SubjectID)
);

CREATE TABLE dbo.Student (
    StudentID          INT IDENTITY(1,1) CONSTRAINT PK_Student PRIMARY KEY,
    Name               NVARCHAR(100) NOT NULL,
    Email              NVARCHAR(150) NOT NULL CONSTRAINT UQ_Student_Email UNIQUE,
    PasswordHash       VARCHAR(255)  NOT NULL,
    PasswordChangedAt  DATETIME2(0) NULL,
    RegistrationNumber VARCHAR(50)   NOT NULL CONSTRAINT UQ_Student_Reg UNIQUE,
    IsActive           BIT NOT NULL CONSTRAINT DF_Student_Active DEFAULT 1,
    CreatedAt          DATETIME2(0)  NOT NULL CONSTRAINT DF_Student_Created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_Student_Email CHECK (Email LIKE '%_@_%._%')
);
GO

/* ---------- 2. Question bank ---------------------------------------- */
CREATE TABLE dbo.Question (
    QuestionID    INT IDENTITY(1,1) CONSTRAINT PK_Question PRIMARY KEY,
    SubjectID     INT NOT NULL,
    TeacherID     INT NOT NULL,                      -- author
    QuestionText  NVARCHAR(1000) NOT NULL,
    Difficulty    VARCHAR(10) NOT NULL CONSTRAINT DF_Question_Diff DEFAULT 'Medium',
    IsActive      BIT NOT NULL CONSTRAINT DF_Question_Active DEFAULT 1,   -- soft delete once used
    CreatedAt     DATETIME2(0) NOT NULL CONSTRAINT DF_Question_Created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_Question_Diff CHECK (Difficulty IN ('Easy','Medium','Hard')),
    CONSTRAINT CK_Question_Text CHECK (LEN(LTRIM(RTRIM(QuestionText))) > 0),
    -- author must be a teacher OF THIS SUBJECT (FR-C3, FR-C7)
    CONSTRAINT FK_Question_Teacher FOREIGN KEY (TeacherID, SubjectID)
        REFERENCES dbo.Teacher(TeacherID, SubjectID),
    CONSTRAINT FK_Question_Subject FOREIGN KEY (SubjectID) REFERENCES dbo.Subject(SubjectID)
);

CREATE TABLE dbo.AnswerOption (
    OptionID      INT IDENTITY(1,1) CONSTRAINT PK_AnswerOption PRIMARY KEY,
    QuestionID    INT NOT NULL
        CONSTRAINT FK_Option_Question REFERENCES dbo.Question(QuestionID) ON DELETE CASCADE,
    OptionText    NVARCHAR(500) NOT NULL,
    IsCorrect     BIT NOT NULL CONSTRAINT DF_Option_Correct DEFAULT 0,
    CONSTRAINT CK_Option_Text CHECK (LEN(LTRIM(RTRIM(OptionText))) > 0),
    -- target of the composite FK from StudentAnswer: "option belongs to question" (FR-I6)
    CONSTRAINT UQ_Option_QuestionOption UNIQUE (QuestionID, OptionID)
);
GO

/* ---------- 3. Exams ------------------------------------------------- */
CREATE TABLE dbo.Exam (
    ExamID          INT IDENTITY(1,1) CONSTRAINT PK_Exam PRIMARY KEY,
    Title           NVARCHAR(150) NOT NULL,
    SubjectID       INT NOT NULL,
    TeacherID       INT NOT NULL,                    -- responsible teacher (creator)
    StartTime       DATETIME2(0) NOT NULL,           -- window opens (UTC)
    EndTime         DATETIME2(0) NOT NULL,           -- window closes (UTC)
    DurationMinutes INT NOT NULL,                    -- per-attempt time limit
    TotalMarks      INT NOT NULL,
    MaxAttempts     INT NOT NULL CONSTRAINT DF_Exam_MaxAtt DEFAULT 1,
    ResultRelease   VARCHAR(12) NOT NULL CONSTRAINT DF_Exam_Release DEFAULT 'Immediate',
    Status          VARCHAR(10) NOT NULL CONSTRAINT DF_Exam_Status DEFAULT 'Draft',
    CreatedAt       DATETIME2(0) NOT NULL CONSTRAINT DF_Exam_Created DEFAULT SYSUTCDATETIME(),
    CONSTRAINT CK_Exam_Title    CHECK (LEN(LTRIM(RTRIM(Title))) > 0),
    CONSTRAINT CK_Exam_Duration CHECK (DurationMinutes BETWEEN 1 AND 600),
    CONSTRAINT CK_Exam_Marks    CHECK (TotalMarks > 0),
    CONSTRAINT CK_Exam_Attempts CHECK (MaxAttempts BETWEEN 1 AND 10),
    CONSTRAINT CK_Exam_Window   CHECK (EndTime > StartTime
                                       AND DATEDIFF(MINUTE, StartTime, EndTime) >= DurationMinutes),
    CONSTRAINT CK_Exam_Release  CHECK (ResultRelease IN ('Immediate','AfterClose','ScoreOnly')),
    CONSTRAINT CK_Exam_Status   CHECK (Status IN ('Draft','Published')),
    -- an exam's teacher must belong to the exam's subject (FR-E1, FR-I3)
    CONSTRAINT FK_Exam_Teacher FOREIGN KEY (TeacherID, SubjectID)
        REFERENCES dbo.Teacher(TeacherID, SubjectID),
    CONSTRAINT FK_Exam_Subject FOREIGN KEY (SubjectID) REFERENCES dbo.Subject(SubjectID)
);

-- M:N between Exam and Question carrying per-exam marks (FR-C8, FR-E3, FR-E4)
CREATE TABLE dbo.ExamQuestion (
    ExamID      INT NOT NULL CONSTRAINT FK_EQ_Exam REFERENCES dbo.Exam(ExamID) ON DELETE CASCADE,
    QuestionID  INT NOT NULL CONSTRAINT FK_EQ_Question REFERENCES dbo.Question(QuestionID),
    Marks       INT NOT NULL,
    SortOrder   INT NOT NULL CONSTRAINT DF_EQ_Sort DEFAULT 0,
    CONSTRAINT PK_ExamQuestion PRIMARY KEY (ExamID, QuestionID),
    CONSTRAINT CK_EQ_Marks CHECK (Marks > 0)
);
GO

/* ---------- 4. Attempts & answers ------------------------------------ */
CREATE TABLE dbo.ExamAttempt (
    AttemptID    INT IDENTITY(1,1) CONSTRAINT PK_ExamAttempt PRIMARY KEY,
    StudentID    INT NOT NULL CONSTRAINT FK_Attempt_Student REFERENCES dbo.Student(StudentID),
    ExamID       INT NOT NULL CONSTRAINT FK_Attempt_Exam REFERENCES dbo.Exam(ExamID),
    AttemptNo    INT NOT NULL CONSTRAINT DF_Attempt_No DEFAULT 1,
    StartedAt    DATETIME2(0) NOT NULL CONSTRAINT DF_Attempt_Start DEFAULT SYSUTCDATETIME(),
    DeadlineAt   DATETIME2(0) NOT NULL,              -- server-enforced end of this attempt
    SubmittedAt  DATETIME2(0) NULL,
    Score        INT NULL,                           -- stored result of grading (no Result table)
    Status       VARCHAR(10) NOT NULL CONSTRAINT DF_Attempt_Status DEFAULT 'InProgress',
    CONSTRAINT CK_Attempt_Status CHECK (Status IN ('InProgress','Submitted','TimedOut')),
    CONSTRAINT CK_Attempt_No     CHECK (AttemptNo >= 1),
    CONSTRAINT CK_Attempt_Deadline CHECK (DeadlineAt > StartedAt),
    CONSTRAINT CK_Attempt_Score  CHECK (Score IS NULL OR Score >= 0),
    -- state machine: a final attempt always has a submit time and a score; an open one has neither (FR-X7, FR-R4)
    CONSTRAINT CK_Attempt_State CHECK (
        (Status = 'InProgress' AND SubmittedAt IS NULL AND Score IS NULL)
     OR (Status IN ('Submitted','TimedOut') AND SubmittedAt IS NOT NULL AND Score IS NOT NULL)),
    CONSTRAINT UQ_Attempt_StudentExamNo UNIQUE (StudentID, ExamID, AttemptNo)
);

CREATE TABLE dbo.StudentAnswer (
    AttemptID   INT NOT NULL CONSTRAINT FK_SA_Attempt REFERENCES dbo.ExamAttempt(AttemptID) ON DELETE CASCADE,
    QuestionID  INT NOT NULL CONSTRAINT FK_SA_Question REFERENCES dbo.Question(QuestionID),
    OptionID    INT NULL,                            -- NULL = unanswered
    IsCorrect   BIT NULL,                            -- filled at grading time
    CONSTRAINT PK_StudentAnswer PRIMARY KEY (AttemptID, QuestionID),   -- one answer per question per attempt
    -- selected option MUST belong to the answered question (FR-X6, FR-I6). NULL OptionID skips the check.
    CONSTRAINT FK_SA_QuestionOption FOREIGN KEY (QuestionID, OptionID)
        REFERENCES dbo.AnswerOption(QuestionID, OptionID)
);
GO

/* ---------- 5. Configuration data (no business constants hard-coded in code) -- */
CREATE TABLE dbo.Setting (
    SettingKey   VARCHAR(50)  NOT NULL CONSTRAINT PK_Setting PRIMARY KEY,
    SettingValue VARCHAR(100) NOT NULL,
    Description  NVARCHAR(200) NULL
);
INSERT dbo.Setting VALUES
 ('PassPercentage',     '50', N'Minimum percentage counted as a pass'),
 ('AnswerGraceSeconds', '5',  N'Seconds after the deadline during which a late save/submit is still accepted');

CREATE TABLE dbo.GradeBand (
    MinPercentage DECIMAL(5,2) NOT NULL CONSTRAINT PK_GradeBand PRIMARY KEY,
    Grade         VARCHAR(2)   NOT NULL CONSTRAINT UQ_GradeBand_Grade UNIQUE,
    CONSTRAINT CK_GradeBand_Pct CHECK (MinPercentage BETWEEN 0 AND 100)
);
INSERT dbo.GradeBand VALUES (90,'A+'),(80,'A'),(70,'B'),(60,'C'),(50,'D'),(0,'F');

-- one counter per area; bumped by triggers (07_live_sync.sql) so other devices can detect changes
CREATE TABLE dbo.ChangeCounter (
    Scope   VARCHAR(20) NOT NULL CONSTRAINT PK_ChangeCounter PRIMARY KEY,
    Version BIGINT      NOT NULL CONSTRAINT DF_ChangeCounter DEFAULT 0
);
INSERT dbo.ChangeCounter (Scope) VALUES ('catalog'), ('exams'), ('attempts');
GO

CREATE OR ALTER FUNCTION dbo.fn_Setting (@Key VARCHAR(50))
RETURNS INT
AS
BEGIN
    RETURN (SELECT TRY_CAST(SettingValue AS INT) FROM dbo.Setting WHERE SettingKey = @Key);
END;
GO

