/* =====================================================================
   99_queries_demo.sql : proof for the course demo
   Part A - integrity rules REJECT bad data (each line must print PASS)
   Part B - DQL: leaderboard (derived view), dashboards, joins, aggregates
   Safe to re-run: tests run inside transactions that are rolled back.
   ===================================================================== */
USE OEMS_DB;
GO
SET NOCOUNT ON;
PRINT '=== PART A: INTEGRITY TESTS ===';

-- A1. Two correct options on one question (filtered unique index)
BEGIN TRY
    BEGIN TRAN;
    DECLARE @q1 TABLE (QuestionID INT);
    INSERT @q1 EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy', @QuestionText=N'tmp',
         @OptionsJson=N'[{"text":"a","isCorrect":true},{"text":"b","isCorrect":false}]';
    INSERT dbo.AnswerOption (QuestionID, OptionText, IsCorrect) SELECT QuestionID, N'c', 1 FROM @q1;
    ROLLBACK; PRINT 'FAIL A1: second correct option accepted';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A1 (one correct option only): ' + ERROR_MESSAGE();
END CATCH
GO
-- A2. Question saved with no correct option / two correct options
BEGIN TRY
    EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy', @QuestionText=N'tmp',
         @OptionsJson=N'[{"text":"a","isCorrect":false},{"text":"b","isCorrect":false}]';
    PRINT 'FAIL A2: question without a correct option accepted';
END TRY
BEGIN CATCH PRINT 'PASS A2 (exactly one correct): ' + ERROR_MESSAGE(); END CATCH
GO
-- A3. Selected option from a different question (composite FK) - bypassing the procedure
BEGIN TRY
    BEGIN TRAN;
    DECLARE @a TABLE (AttemptID INT, DeadlineAt DATETIME2(0), Resumed BIT);
    INSERT @a EXEC dbo.sp_StartAttempt @StudentID=4, @ExamID=2;
    DECLARE @att INT = (SELECT AttemptID FROM @a);
    DECLARE @foreign INT = (SELECT TOP 1 OptionID FROM dbo.AnswerOption WHERE QuestionID = 7);   -- option of Q7
    INSERT dbo.StudentAnswer (AttemptID, QuestionID, OptionID) VALUES (@att, 6, @foreign);       -- answering Q6
    ROLLBACK; PRINT 'FAIL A3: option of another question accepted';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A3 (option must belong to question): ' + LEFT(ERROR_MESSAGE(), 120);
END CATCH
GO
-- A4. Same through the procedure
BEGIN TRY
    BEGIN TRAN;
    DECLARE @a2 TABLE (AttemptID INT, DeadlineAt DATETIME2(0), Resumed BIT);
    INSERT @a2 EXEC dbo.sp_StartAttempt @StudentID=4, @ExamID=2;
    DECLARE @att2 INT = (SELECT AttemptID FROM @a2);
    DECLARE @f2 INT = (SELECT TOP 1 OptionID FROM dbo.AnswerOption WHERE QuestionID = 7);
    EXEC dbo.sp_SaveAnswer @AttemptID=@att2, @StudentID=4, @QuestionID=6, @OptionID=@f2;
    ROLLBACK; PRINT 'FAIL A4';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A4 (procedure check): ' + ERROR_MESSAGE();
END CATCH
GO
-- A5. Submitting twice
BEGIN TRY
    EXEC dbo.sp_SubmitAttempt @AttemptID=1, @StudentID=1;
    PRINT 'FAIL A5: second submission accepted';
END TRY
BEGIN CATCH PRINT 'PASS A5 (no re-submission): ' + ERROR_MESSAGE(); END CATCH
GO
-- A6. Question from another subject inside an exam
BEGIN TRY
    BEGIN TRAN;
    INSERT dbo.ExamQuestion (ExamID, QuestionID, Marks) VALUES (5, 11, 2);   -- exam 5 = Database, Q11 = Programming
    ROLLBACK; PRINT 'FAIL A6';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A6 (subject must match): ' + ERROR_MESSAGE();
END CATCH
GO
-- A7. Publishing with marks that do not add up to TotalMarks
BEGIN TRY
    BEGIN TRAN;
    EXEC dbo.sp_SetExamQuestions @ExamID=5, @TeacherID=1, @QuestionsJson=N'[{"questionId":1,"marks":2},{"questionId":2,"marks":2}]';
    EXEC dbo.sp_SetExamPublished @ExamID=5, @TeacherID=1, @Publish=1;
    ROLLBACK; PRINT 'FAIL A7';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A7 (marks consistency): ' + ERROR_MESSAGE();
END CATCH
GO
-- A8. Editing the options of a question that already has graded history
BEGIN TRY
    EXEC dbo.sp_SaveQuestion @QuestionID=1, @TeacherID=1, @Difficulty='Easy', @QuestionText=N'changed',
         @OptionsJson=N'[{"text":"x","isCorrect":true},{"text":"y","isCorrect":false}]';
    PRINT 'FAIL A8';
END TRY
BEGIN CATCH PRINT 'PASS A8 (history locked): ' + ERROR_MESSAGE(); END CATCH
GO
-- A9. Teacher of another subject editing a question
BEGIN TRY
    EXEC dbo.sp_SaveQuestion @QuestionID=1, @TeacherID=2, @Difficulty='Easy', @QuestionText=N'hack',
         @OptionsJson=N'[{"text":"x","isCorrect":true},{"text":"y","isCorrect":false}]';
    PRINT 'FAIL A9';
END TRY
BEGIN CATCH PRINT 'PASS A9 (subject scoping): ' + ERROR_MESSAGE(); END CATCH
GO
-- A10. Student runs out of attempts
BEGIN TRY
    EXEC dbo.sp_StartAttempt @StudentID=2, @ExamID=4;     -- student 2 already used the single allowed attempt
    PRINT 'FAIL A10';
END TRY
BEGIN CATCH PRINT 'PASS A10 (max attempts): ' + ERROR_MESSAGE(); END CATCH
GO
-- A11. Exam that has not started
BEGIN TRY
    EXEC dbo.sp_StartAttempt @StudentID=1, @ExamID=3;
    PRINT 'FAIL A11';
END TRY
BEGIN CATCH PRINT 'PASS A11 (availability window): ' + ERROR_MESSAGE(); END CATCH
GO
-- A12. Forged state: mark an open attempt as submitted without a score
BEGIN TRY
    BEGIN TRAN;
    DECLARE @a3 TABLE (AttemptID INT, DeadlineAt DATETIME2(0), Resumed BIT);
    INSERT @a3 EXEC dbo.sp_StartAttempt @StudentID=5, @ExamID=2;
    UPDATE dbo.ExamAttempt SET Status='Submitted' WHERE AttemptID = (SELECT AttemptID FROM @a3);
    ROLLBACK; PRINT 'FAIL A12';
END TRY
BEGIN CATCH
    IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'PASS A12 (attempt state machine): ' + LEFT(ERROR_MESSAGE(), 110);
END CATCH
GO
-- A13. The application role cannot write scores directly, only through procedures
BEGIN TRY
    EXECUTE AS USER = 'oems_demo_app';
    UPDATE dbo.ExamAttempt SET Score = 10 WHERE AttemptID = 1;
    REVERT; PRINT 'FAIL A13';
END TRY
BEGIN CATCH
    IF USER_NAME() <> 'dbo' REVERT; PRINT 'PASS A13 (least privilege): ' + ERROR_MESSAGE();
END CATCH
GO
-- A14. Auto-submit after the deadline (time-limit policy, FR-X9): simulate an expired attempt
BEGIN TRY
    BEGIN TRAN;
    DECLARE @a4 TABLE (AttemptID INT, DeadlineAt DATETIME2(0), Resumed BIT);
    INSERT @a4 EXEC dbo.sp_StartAttempt @StudentID=5, @ExamID=2;
    DECLARE @att4 INT = (SELECT AttemptID FROM @a4);
    UPDATE dbo.ExamAttempt SET StartedAt = DATEADD(MINUTE,-30,SYSUTCDATETIME()), DeadlineAt = DATEADD(MINUTE,-10,SYSUTCDATETIME()) WHERE AttemptID=@att4;
    EXEC dbo.sp_FinalizeExpired;
    IF EXISTS (SELECT 1 FROM dbo.ExamAttempt WHERE AttemptID=@att4 AND Status='TimedOut' AND Score=0)
        PRINT 'PASS A14 (expired attempt auto-submitted and graded as TimedOut)';
    ELSE PRINT 'FAIL A14';
    ROLLBACK;
END TRY
BEGIN CATCH IF @@TRANCOUNT > 0 ROLLBACK; PRINT 'FAIL A14: ' + ERROR_MESSAGE(); END CATCH
GO

PRINT '';
PRINT '=== PART B: QUERIES ===';
PRINT '-- B1. Leaderboard for exam 1 (derived view, RANK with ties)';
SELECT [Rank], StudentName, Score, TotalMarks, Percentage, Grade FROM dbo.vw_Leaderboard WHERE ExamID = 1 ORDER BY [Rank], SubmittedAt;

PRINT '-- B2. Leaderboard filtered by subject (Database Systems), all exams';
SELECT ExamTitle, [Rank], StudentName, Score FROM dbo.vw_Leaderboard WHERE SubjectID = 1 ORDER BY ExamID, [Rank], SubmittedAt;

PRINT '-- B3. Admin dashboard counters';
SELECT * FROM dbo.vw_AdminSummary;

PRINT '-- B4. Teacher 1 dashboard: exam statistics for the teacher''s subject only';
SELECT s.ExamID, s.Title, s.Status, s.QuestionCount, s.Participants, s.AvgPercentage, s.HighScore
FROM dbo.vw_ExamStats s JOIN dbo.Teacher t ON t.SubjectID = s.SubjectID WHERE t.TeacherID = 1;

PRINT '-- B5. A student''s history (student 1)';
SELECT ExamTitle, AttemptNo, Status, Score, TotalMarks, Percentage, Grade, SubmittedAt
FROM dbo.vw_AttemptResult WHERE StudentID = 1 ORDER BY SubmittedAt DESC;

PRINT '-- B6. Question-level review of one attempt (JOIN of 5 tables)';
SELECT q.QuestionText, so.OptionText AS Selected, co.OptionText AS CorrectAnswer, sa.IsCorrect, eq.Marks
FROM dbo.StudentAnswer sa
JOIN dbo.ExamAttempt a  ON a.AttemptID = sa.AttemptID
JOIN dbo.ExamQuestion eq ON eq.ExamID = a.ExamID AND eq.QuestionID = sa.QuestionID
JOIN dbo.Question q     ON q.QuestionID = sa.QuestionID
LEFT JOIN dbo.AnswerOption so ON so.OptionID = sa.OptionID
JOIN dbo.AnswerOption co ON co.QuestionID = q.QuestionID AND co.IsCorrect = 1
WHERE sa.AttemptID = 2 ORDER BY eq.SortOrder;

PRINT '-- B7. Hardest questions (percentage answered correctly), GROUP BY + HAVING';
SELECT q.QuestionID, LEFT(q.QuestionText, 60) AS QuestionText, COUNT(*) AS Answered,
       CAST(100.0 * SUM(CAST(sa.IsCorrect AS INT)) / COUNT(*) AS DECIMAL(5,1)) AS PctCorrect
FROM dbo.StudentAnswer sa JOIN dbo.Question q ON q.QuestionID = sa.QuestionID
GROUP BY q.QuestionID, q.QuestionText HAVING COUNT(*) >= 2 ORDER BY PctCorrect ASC;

PRINT '-- B8. Students who have not attempted any exam of their choice (NOT EXISTS)';
SELECT s.StudentID, s.Name FROM dbo.Student s
WHERE NOT EXISTS (SELECT 1 FROM dbo.ExamAttempt a WHERE a.StudentID = s.StudentID AND a.ExamID = 4);
GO
