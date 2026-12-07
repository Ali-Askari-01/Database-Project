/* =====================================================================
   02_constraints_triggers.sql : rules a plain CHECK / FK cannot express
   ===================================================================== */
USE OEMS_DB;
GO

/* ---- Exactly one correct option per question (FR-C6) ---------------
   "At most one"  -> filtered unique index (declarative, always on)
   "At least one" -> checked by sp_SaveQuestion and by the ExamQuestion
                     trigger below (needs a cross-row condition).       */
CREATE UNIQUE INDEX UX_AnswerOption_OneCorrect
    ON dbo.AnswerOption(QuestionID) WHERE IsCorrect = 1;
GO

/* ---- Performance indexes (FK columns + leaderboard sort) ------------ */
CREATE INDEX IX_Teacher_Subject      ON dbo.Teacher(SubjectID);
CREATE INDEX IX_Question_Subject     ON dbo.Question(SubjectID, IsActive) INCLUDE (Difficulty, TeacherID);
CREATE INDEX IX_Option_Question      ON dbo.AnswerOption(QuestionID);
CREATE INDEX IX_Exam_Subject_Start   ON dbo.Exam(SubjectID, StartTime) INCLUDE (Status, TeacherID);
CREATE INDEX IX_EQ_Question          ON dbo.ExamQuestion(QuestionID);
CREATE INDEX IX_Attempt_Student      ON dbo.ExamAttempt(StudentID, ExamID) INCLUDE (Status, Score, SubmittedAt);
CREATE INDEX IX_Attempt_Leaderboard  ON dbo.ExamAttempt(ExamID, Status, Score DESC) INCLUDE (StudentID, SubmittedAt);
CREATE INDEX IX_Attempt_Expiry       ON dbo.ExamAttempt(DeadlineAt) WHERE Status = 'InProgress';
CREATE INDEX IX_SA_Question          ON dbo.StudentAnswer(QuestionID);
-- a student can have only ONE in-progress attempt per exam (FR-X7, race-safe)
CREATE UNIQUE INDEX UX_Attempt_OneOpen
    ON dbo.ExamAttempt(StudentID, ExamID) WHERE Status = 'InProgress';
GO

/* ---- Trigger 1: ExamQuestion validation (FR-C6, FR-C7, FR-E3, FR-C8)
   - question subject must equal exam subject
   - question must be active, have >= 2 options and exactly 1 correct
   - the exam must not have attempts yet (history must stay intact)    */
CREATE OR ALTER TRIGGER dbo.trg_ExamQuestion_Validate
ON dbo.ExamQuestion AFTER INSERT, UPDATE
AS
BEGIN
    SET NOCOUNT ON;

    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.Exam e ON e.ExamID = i.ExamID
               JOIN dbo.Question q ON q.QuestionID = i.QuestionID
               WHERE e.SubjectID <> q.SubjectID)
        THROW 50101, N'OEMS:400|A question can only be added to an exam of the same subject.', 1;

    IF EXISTS (SELECT 1 FROM inserted i
               JOIN dbo.Question q ON q.QuestionID = i.QuestionID
               WHERE q.IsActive = 0)
        THROW 50102, N'OEMS:400|An inactive (retired) question cannot be added to an exam.', 1;

    IF EXISTS (SELECT 1 FROM inserted i
               WHERE (SELECT COUNT(*) FROM dbo.AnswerOption o WHERE o.QuestionID = i.QuestionID) < 2
                  OR (SELECT COUNT(*) FROM dbo.AnswerOption o WHERE o.QuestionID = i.QuestionID AND o.IsCorrect = 1) <> 1)
        THROW 50103, N'OEMS:400|Every question in an exam needs at least 2 options and exactly 1 correct option.', 1;

    IF EXISTS (SELECT 1 FROM inserted i JOIN dbo.ExamAttempt a ON a.ExamID = i.ExamID)
        THROW 50104, N'OEMS:409|This exam already has attempts; its question list is locked.', 1;
END;
GO

CREATE OR ALTER TRIGGER dbo.trg_ExamQuestion_LockDelete
ON dbo.ExamQuestion AFTER DELETE
AS
BEGIN
    SET NOCOUNT ON;
    -- ON DELETE CASCADE from Exam also lands here; an exam with attempts can't be deleted anyway (FK).
    IF EXISTS (SELECT 1 FROM deleted d JOIN dbo.ExamAttempt a ON a.ExamID = d.ExamID)
        THROW 50104, N'OEMS:409|This exam already has attempts; its question list is locked.', 1;
END;
GO

/* ---- Trigger 2: protect graded history when options are edited ------ */
CREATE OR ALTER TRIGGER dbo.trg_AnswerOption_Lock
ON dbo.AnswerOption AFTER INSERT, UPDATE, DELETE
AS
BEGIN
    SET NOCOUNT ON;
    IF EXISTS (
        SELECT 1
        FROM (SELECT QuestionID FROM inserted UNION SELECT QuestionID FROM deleted) x
        JOIN dbo.ExamQuestion eq ON eq.QuestionID = x.QuestionID
        JOIN dbo.ExamAttempt  a  ON a.ExamID = eq.ExamID)
        THROW 50105, N'OEMS:409|This question was already used in an attempted exam; its options are locked. Retire it and create a new question instead.', 1;
END;
GO

/* ---- Trigger 3: critical exam fields are frozen after first attempt - */
CREATE OR ALTER TRIGGER dbo.trg_Exam_Lock
ON dbo.Exam AFTER UPDATE
AS
BEGIN
    SET NOCOUNT ON;
    IF (UPDATE(SubjectID) OR UPDATE(TeacherID) OR UPDATE(TotalMarks) OR UPDATE(DurationMinutes) OR UPDATE(MaxAttempts))
       AND EXISTS (SELECT 1 FROM inserted i JOIN deleted d ON d.ExamID = i.ExamID
                   JOIN dbo.ExamAttempt a ON a.ExamID = i.ExamID
                   WHERE i.SubjectID <> d.SubjectID OR i.TeacherID <> d.TeacherID OR i.TotalMarks <> d.TotalMarks
                      OR i.DurationMinutes <> d.DurationMinutes OR i.MaxAttempts <> d.MaxAttempts)
        THROW 50106, N'OEMS:409|Subject, marks, duration and attempt limit cannot change once students have attempted the exam.', 1;
END;
GO
