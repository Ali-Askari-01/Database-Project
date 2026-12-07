/* Exam builder procedures */
USE OEMS_DB;
GO

/* ------------------------------------------------------------------
   Exam builder: replace the exam's question list atomically (FR-E3, FR-E4)
   @QuestionsJson = [{"questionId":1,"marks":2}, ...]
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_SetExamQuestions
    @ExamID        INT,
    @TeacherID     INT,
    @QuestionsJson NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Subject INT, @ESubject INT, @Total INT;
    SELECT @Subject = SubjectID FROM dbo.Teacher WHERE TeacherID = @TeacherID AND IsActive = 1;
    SELECT @ESubject = SubjectID FROM dbo.Exam WHERE ExamID = @ExamID;
    IF @ESubject IS NULL     THROW 50060, N'OEMS:404|Exam not found.', 1;
    IF @ESubject <> @Subject THROW 50061, N'OEMS:403|That exam belongs to another subject.', 1;

    DECLARE @Q TABLE (Seq INT IDENTITY(1,1), QuestionID INT NOT NULL, Marks INT NOT NULL);
    INSERT @Q (QuestionID, Marks)
    SELECT QuestionID, Marks FROM OPENJSON(@QuestionsJson) WITH (QuestionID INT '$.questionId', Marks INT '$.marks');

    IF EXISTS (SELECT 1 FROM @Q WHERE Marks IS NULL OR Marks <= 0 OR QuestionID IS NULL)
        THROW 50062, N'OEMS:400|Every selected question needs marks greater than zero.', 1;
    IF EXISTS (SELECT QuestionID FROM @Q GROUP BY QuestionID HAVING COUNT(*) > 1)
        THROW 50063, N'OEMS:400|A question can only appear once in an exam.', 1;
    IF EXISTS (SELECT 1 FROM @Q x WHERE NOT EXISTS (SELECT 1 FROM dbo.Question q WHERE q.QuestionID = x.QuestionID))
        THROW 50064, N'OEMS:400|One or more selected questions do not exist.', 1;

    BEGIN TRY
    BEGIN TRAN;
        DELETE dbo.ExamQuestion WHERE ExamID = @ExamID;          -- trigger blocks if attempts exist
        INSERT dbo.ExamQuestion (ExamID, QuestionID, Marks, SortOrder)
        SELECT @ExamID, QuestionID, Marks, Seq FROM @Q;          -- trigger validates subject/options
    COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
    SELECT COUNT(*) AS QuestionCount, ISNULL(SUM(Marks),0) AS MarksSum FROM dbo.ExamQuestion WHERE ExamID = @ExamID;
END;
GO

/* ------------------------------------------------------------------
   Publish / unpublish (FR-E5: consistent configuration before students see it)
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_SetExamPublished
    @ExamID    INT,
    @TeacherID INT,
    @Publish   BIT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Subject INT, @ESubject INT, @Total INT, @End DATETIME2(0), @Sum INT, @Cnt INT;
    SELECT @Subject = SubjectID FROM dbo.Teacher WHERE TeacherID = @TeacherID AND IsActive = 1;
    SELECT @ESubject = SubjectID, @Total = TotalMarks, @End = EndTime FROM dbo.Exam WHERE ExamID = @ExamID;
    IF @ESubject IS NULL     THROW 50070, N'OEMS:404|Exam not found.', 1;
    IF @ESubject <> @Subject THROW 50071, N'OEMS:403|That exam belongs to another subject.', 1;

    IF @Publish = 1
    BEGIN
        SELECT @Cnt = COUNT(*), @Sum = ISNULL(SUM(Marks),0) FROM dbo.ExamQuestion WHERE ExamID = @ExamID;
        IF @Cnt = 0          THROW 50072, N'OEMS:409|Add at least one question before publishing.', 1;
        IF @Sum <> @Total
        BEGIN
            DECLARE @m NVARCHAR(200) = CONCAT(N'OEMS:409|Question marks add up to ', @Sum, N' but the exam total is ', @Total, N'.');
            THROW 50073, @m, 1;
        END
        IF @End <= SYSUTCDATETIME() THROW 50074, N'OEMS:409|The exam window has already ended.', 1;
        UPDATE dbo.Exam SET Status = 'Published' WHERE ExamID = @ExamID;
    END
    ELSE
    BEGIN
        IF EXISTS (SELECT 1 FROM dbo.ExamAttempt WHERE ExamID = @ExamID)
            THROW 50075, N'OEMS:409|Students have already attempted this exam; it cannot be unpublished.', 1;
        UPDATE dbo.Exam SET Status = 'Draft' WHERE ExamID = @ExamID;
    END
END;
GO

