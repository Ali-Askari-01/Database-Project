/* =====================================================================
   07_live_sync.sql : change counters so every connected device can tell
   when shared data changed (polled via GET /api/live/version).
   catalog  = subjects, teachers, students, questions, options
   exams    = exams, exam questions
   attempts = attempts (start, submit, timeout)
   ===================================================================== */
USE OEMS_DB;
GO
DECLARE @map TABLE (Tbl SYSNAME, Scope VARCHAR(20));
INSERT @map VALUES ('Subject','catalog'),('Teacher','catalog'),('Student','catalog'),('Question','catalog'),
                   ('AnswerOption','catalog'),('Exam','exams'),('ExamQuestion','exams'),('ExamAttempt','attempts');
DECLARE @t SYSNAME, @s VARCHAR(20), @sql NVARCHAR(MAX);
DECLARE c CURSOR LOCAL FAST_FORWARD FOR SELECT Tbl, Scope FROM @map;
OPEN c; FETCH NEXT FROM c INTO @t, @s;
WHILE @@FETCH_STATUS = 0
BEGIN
    SET @sql = N'CREATE OR ALTER TRIGGER dbo.trg_Live_' + @t + N' ON dbo.' + QUOTENAME(@t) +
               N' AFTER INSERT, UPDATE, DELETE AS BEGIN SET NOCOUNT ON; ' +
               N'UPDATE dbo.ChangeCounter SET Version = Version + 1 WHERE Scope = ''' + @s + N'''; END';
    EXEC sys.sp_executesql @sql;
    FETCH NEXT FROM c INTO @t, @s;
END
CLOSE c; DEALLOCATE c;
GO
