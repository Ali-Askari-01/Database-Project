/* Attempt lifecycle procedures: start, save answer, submit, grade, auto-expire. Error convention: THROW 5xxxx, N'OEMS:<http>|<message>' */
USE OEMS_DB;
GO

/* ------------------------------------------------------------------
   Internal: grade + close one attempt in ONE transaction (FR-R1..R4, FR-I7)
   Either everything (answers marked, score stored, status final) commits, or nothing.
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_FinalizeAttempt
    @AttemptID INT,
    @FinalStatus VARCHAR(10)          -- 'Submitted' | 'TimedOut'
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @ExamID INT, @Status VARCHAR(10), @Deadline DATETIME2(0), @Score INT;

    BEGIN TRY
    BEGIN TRAN;
        SELECT @ExamID = ExamID, @Status = Status, @Deadline = DeadlineAt
        FROM dbo.ExamAttempt WITH (UPDLOCK, HOLDLOCK) WHERE AttemptID = @AttemptID;

        IF @ExamID IS NULL THROW 50001, N'OEMS:404|Attempt not found.', 1;
        IF @Status <> 'InProgress' THROW 50002, N'OEMS:409|This attempt has already been submitted.', 1;

        -- unanswered questions get an explicit NULL-answer row so review is complete
        INSERT dbo.StudentAnswer (AttemptID, QuestionID, OptionID, IsCorrect)
        SELECT @AttemptID, eq.QuestionID, NULL, 0
        FROM dbo.ExamQuestion eq
        WHERE eq.ExamID = @ExamID
          AND NOT EXISTS (SELECT 1 FROM dbo.StudentAnswer sa
                          WHERE sa.AttemptID = @AttemptID AND sa.QuestionID = eq.QuestionID);

        -- compare each selected option with the stored answer key
        UPDATE sa
        SET    sa.IsCorrect = CASE WHEN ao.IsCorrect = 1 THEN 1 ELSE 0 END
        FROM   dbo.StudentAnswer sa
        LEFT JOIN dbo.AnswerOption ao ON ao.OptionID = sa.OptionID
        WHERE  sa.AttemptID = @AttemptID;

        SELECT @Score = ISNULL(SUM(eq.Marks), 0)
        FROM   dbo.StudentAnswer sa
        JOIN   dbo.ExamQuestion eq ON eq.ExamID = @ExamID AND eq.QuestionID = sa.QuestionID
        WHERE  sa.AttemptID = @AttemptID AND sa.IsCorrect = 1;

        UPDATE dbo.ExamAttempt
        SET    Status = @FinalStatus,
               SubmittedAt = CASE WHEN @FinalStatus = 'TimedOut' THEN DeadlineAt ELSE SYSUTCDATETIME() END,
               Score = @Score
        WHERE  AttemptID = @AttemptID;
    COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;     -- all-or-nothing: nothing half-graded is ever visible
        THROW;
    END CATCH
END;
GO

/* ------------------------------------------------------------------
   Auto-submit every attempt whose deadline (+5 s grace) has passed (FR-X9)
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_FinalizeExpired
    @StudentID INT = NULL,
    @FinalizedCount INT = NULL OUTPUT
AS
BEGIN
    SET NOCOUNT ON;
    DECLARE @id INT, @n INT = 0;
    DECLARE c CURSOR LOCAL FAST_FORWARD FOR
        SELECT AttemptID FROM dbo.ExamAttempt
        WHERE Status = 'InProgress'
          AND DeadlineAt < DATEADD(SECOND, -dbo.fn_Setting('AnswerGraceSeconds'), SYSUTCDATETIME())
          AND (@StudentID IS NULL OR StudentID = @StudentID);
    OPEN c; FETCH NEXT FROM c INTO @id;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        BEGIN TRY
            EXEC dbo.sp_FinalizeAttempt @id, 'TimedOut'; SET @n += 1;
        END TRY
        BEGIN CATCH
            -- already finalised by a concurrent request: ignore
        END CATCH
        FETCH NEXT FROM c INTO @id;
    END
    CLOSE c; DEALLOCATE c;
    SET @FinalizedCount = @n;
END;
GO

/* ------------------------------------------------------------------
   Student starts (or resumes) an attempt (FR-X1..X3)
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_StartAttempt
    @StudentID INT,
    @ExamID    INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @now DATETIME2(0) = SYSUTCDATETIME();
    DECLARE @Start DATETIME2(0), @End DATETIME2(0), @Dur INT, @Max INT, @Status VARCHAR(10);
    DECLARE @Open INT, @Used INT, @Deadline DATETIME2(0), @NewID INT;

    EXEC dbo.sp_FinalizeExpired @StudentID = @StudentID;   -- close this student's stale attempts first

    SELECT @Start = StartTime, @End = EndTime, @Dur = DurationMinutes, @Max = MaxAttempts, @Status = Status
    FROM dbo.Exam WHERE ExamID = @ExamID;

    IF @Status IS NULL                    THROW 50010, N'OEMS:404|Exam not found.', 1;
    IF @Status <> 'Published'             THROW 50011, N'OEMS:409|This exam is not published.', 1;
    IF NOT EXISTS (SELECT 1 FROM dbo.ExamQuestion WHERE ExamID = @ExamID)
                                          THROW 50012, N'OEMS:409|This exam has no questions.', 1;

    -- resume an open attempt that is still within its time
    SELECT @Open = AttemptID, @Deadline = DeadlineAt
    FROM dbo.ExamAttempt WHERE StudentID = @StudentID AND ExamID = @ExamID AND Status = 'InProgress';
    IF @Open IS NOT NULL
    BEGIN
        SELECT @Open AS AttemptID, @Deadline AS DeadlineAt, CAST(1 AS BIT) AS Resumed;
        RETURN;
    END

    IF @now < @Start THROW 50013, N'OEMS:409|This exam has not started yet.', 1;
    IF @now >= @End  THROW 50014, N'OEMS:409|This exam window has closed.', 1;

    SELECT @Used = COUNT(*) FROM dbo.ExamAttempt WHERE StudentID = @StudentID AND ExamID = @ExamID;
    IF @Used >= @Max THROW 50015, N'OEMS:409|You have used all allowed attempts for this exam.', 1;

    SET @Deadline = DATEADD(MINUTE, @Dur, @now);
    IF @Deadline > @End SET @Deadline = @End;              -- never run past the window

    INSERT dbo.ExamAttempt (StudentID, ExamID, AttemptNo, StartedAt, DeadlineAt, Status)
    VALUES (@StudentID, @ExamID, @Used + 1, @now, @Deadline, 'InProgress');
    SET @NewID = SCOPE_IDENTITY();

    SELECT @NewID AS AttemptID, @Deadline AS DeadlineAt, CAST(0 AS BIT) AS Resumed;
END;
GO

/* ------------------------------------------------------------------
   Autosave one answer (FR-X5, FR-X6). @OptionID NULL clears the answer.
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_SaveAnswer
    @AttemptID  INT,
    @StudentID  INT,
    @QuestionID INT,
    @OptionID   INT = NULL
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Owner INT, @Exam INT, @Status VARCHAR(10), @Deadline DATETIME2(0);

    BEGIN TRY
    BEGIN TRAN;
        SELECT @Owner = StudentID, @Exam = ExamID, @Status = Status, @Deadline = DeadlineAt
        FROM dbo.ExamAttempt WITH (UPDLOCK) WHERE AttemptID = @AttemptID;

        IF @Owner IS NULL      THROW 50020, N'OEMS:404|Attempt not found.', 1;
        IF @Owner <> @StudentID THROW 50021, N'OEMS:403|This attempt belongs to another student.', 1;
        IF @Status <> 'InProgress' THROW 50022, N'OEMS:409|This attempt is already submitted.', 1;
        IF SYSUTCDATETIME() > DATEADD(SECOND, dbo.fn_Setting('AnswerGraceSeconds'), @Deadline)
                               THROW 50023, N'OEMS:409|Time is up; this attempt can no longer be changed.', 1;
        IF NOT EXISTS (SELECT 1 FROM dbo.ExamQuestion WHERE ExamID = @Exam AND QuestionID = @QuestionID)
                               THROW 50024, N'OEMS:400|That question is not part of this exam.', 1;
        IF @OptionID IS NOT NULL
           AND NOT EXISTS (SELECT 1 FROM dbo.AnswerOption WHERE OptionID = @OptionID AND QuestionID = @QuestionID)
                               THROW 50025, N'OEMS:400|The selected option does not belong to that question.', 1;

        UPDATE dbo.StudentAnswer SET OptionID = @OptionID, IsCorrect = NULL
        WHERE AttemptID = @AttemptID AND QuestionID = @QuestionID;
        IF @@ROWCOUNT = 0
            INSERT dbo.StudentAnswer (AttemptID, QuestionID, OptionID) VALUES (@AttemptID, @QuestionID, @OptionID);
    COMMIT;
    END TRY
    BEGIN CATCH
        IF @@TRANCOUNT > 0 ROLLBACK;
        THROW;
    END CATCH
END;
GO

/* ------------------------------------------------------------------
   Student submits (FR-X7, FR-X8, FR-R1..R5)
   ------------------------------------------------------------------ */
CREATE OR ALTER PROCEDURE dbo.sp_SubmitAttempt
    @AttemptID INT,
    @StudentID INT
AS
BEGIN
    SET NOCOUNT ON; SET XACT_ABORT ON;
    DECLARE @Owner INT, @Status VARCHAR(10), @Deadline DATETIME2(0), @Final VARCHAR(10);

    SELECT @Owner = StudentID, @Status = Status, @Deadline = DeadlineAt
    FROM dbo.ExamAttempt WHERE AttemptID = @AttemptID;

    IF @Owner IS NULL       THROW 50030, N'OEMS:404|Attempt not found.', 1;
    IF @Owner <> @StudentID THROW 50031, N'OEMS:403|This attempt belongs to another student.', 1;
    IF @Status <> 'InProgress' THROW 50032, N'OEMS:409|This attempt has already been submitted.', 1;

    SET @Final = CASE WHEN SYSUTCDATETIME() > DATEADD(SECOND, dbo.fn_Setting('AnswerGraceSeconds'), @Deadline) THEN 'TimedOut' ELSE 'Submitted' END;
    EXEC dbo.sp_FinalizeAttempt @AttemptID, @Final;

    SELECT AttemptID, Status, Score, TotalMarks, Percentage, Grade
    FROM dbo.vw_AttemptResult WHERE AttemptID = @AttemptID;
END;
GO

