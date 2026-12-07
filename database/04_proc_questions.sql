/* Question bank procedures */
USE OEMS_DB;
GO

/* ------------------------------------------------------------------
   Question bank: create/update a question with its options atomically
   @OptionsJson = [{"text":"...","isCorrect":true}, ...]   (FR-C3..C7)
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_SaveQuestion
    @QuestionID   INT = NULL,
    @TeacherID    INT,
    @QuestionText NVARCHAR(1000),
    @Difficulty   VARCHAR(10),
    @OptionsJson  NVARCHAR(MAX)
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Subject INT, @Active BIT, @QSubject INT;
    SELECT @Subject = SubjectID FROM dbo.Teacher WHERE TeacherID = @TeacherID AND IsActive = 1;
    IF @Subject IS NULL THROW 50040, N'OEMS:403|Teacher not found or inactive.', 1;

    DECLARE @Opts TABLE (Seq INT IDENTITY(1,1), OptionText NVARCHAR(500) NOT NULL, IsCorrect BIT NOT NULL);
    INSERT @Opts (OptionText, IsCorrect)
    SELECT LTRIM(RTRIM(OptionText)), IsCorrect
    FROM OPENJSON(@OptionsJson) WITH (OptionText NVARCHAR(500) '$.text', IsCorrect BIT '$.isCorrect')
    WHERE OptionText IS NOT NULL AND LEN(LTRIM(RTRIM(OptionText))) > 0;

    IF (SELECT COUNT(*) FROM @Opts) < 2 OR (SELECT COUNT(*) FROM @Opts) > 6
        THROW 50041, N'OEMS:400|A question needs between 2 and 6 non-empty options.', 1;
    IF (SELECT COUNT(*) FROM @Opts WHERE IsCorrect = 1) <> 1
        THROW 50042, N'OEMS:400|Mark exactly one option as correct.', 1;
    IF EXISTS (SELECT OptionText FROM @Opts GROUP BY OptionText HAVING COUNT(*) > 1)
        THROW 50043, N'OEMS:400|Options must be different from each other.', 1;

    IF @QuestionID IS NOT NULL
    BEGIN
        SELECT @QSubject = SubjectID, @Active = IsActive FROM dbo.Question WHERE QuestionID = @QuestionID;
        IF @QSubject IS NULL    THROW 50044, N'OEMS:404|Question not found.', 1;
        IF @QSubject <> @Subject THROW 50045, N'OEMS:403|That question belongs to another subject.', 1;
        IF @Active = 0          THROW 50046, N'OEMS:409|A retired question cannot be edited.', 1;
        IF EXISTS (SELECT 1 FROM dbo.ExamQuestion eq JOIN dbo.ExamAttempt a ON a.ExamID = eq.ExamID
                   WHERE eq.QuestionID = @QuestionID)
            THROW 50047, N'OEMS:409|This question was already used in an attempted exam; it is locked. Retire it and create a new question instead.', 1;
    END

    BEGIN TRY
    BEGIN TRAN;
        IF @QuestionID IS NULL
        BEGIN
            INSERT dbo.Question (SubjectID, TeacherID, QuestionText, Difficulty)
            VALUES (@Subject, @TeacherID, @QuestionText, @Difficulty);
            SET @QuestionID = SCOPE_IDENTITY();
        END
        ELSE
        BEGIN
            UPDATE dbo.Question SET QuestionText = @QuestionText, Difficulty = @Difficulty WHERE QuestionID = @QuestionID;
            DELETE dbo.AnswerOption WHERE QuestionID = @QuestionID;   -- trigger is the backstop for the lock above
        END

        INSERT dbo.AnswerOption (QuestionID, OptionText, IsCorrect)
        SELECT @QuestionID, OptionText, IsCorrect FROM @Opts ORDER BY Seq;
    COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
    SELECT @QuestionID AS QuestionID;
END;
GO

/* Delete when unused, otherwise retire (soft delete) so exam history stays valid. */
CREATE OR ALTER PROCEDURE dbo.sp_DeleteQuestion
    @QuestionID INT,
    @TeacherID  INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Subject INT, @QSubject INT;
    SELECT @Subject = SubjectID FROM dbo.Teacher WHERE TeacherID = @TeacherID AND IsActive = 1;
    SELECT @QSubject = SubjectID FROM dbo.Question WHERE QuestionID = @QuestionID;
    IF @QSubject IS NULL        THROW 50050, N'OEMS:404|Question not found.', 1;
    IF @QSubject <> @Subject    THROW 50051, N'OEMS:403|That question belongs to another subject.', 1;

    IF EXISTS (SELECT 1 FROM dbo.ExamQuestion WHERE QuestionID = @QuestionID)
    BEGIN
        UPDATE dbo.Question SET IsActive = 0 WHERE QuestionID = @QuestionID;
        SELECT CAST('Retired' AS VARCHAR(10)) AS Result;
    END
    ELSE
    BEGIN
        DELETE dbo.Question WHERE QuestionID = @QuestionID;     -- options cascade
        SELECT CAST('Deleted' AS VARCHAR(10)) AS Result;
    END
END;
GO

