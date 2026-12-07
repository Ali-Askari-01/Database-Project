/* =====================================================================
   09_verify.sql : automated DATABASE VERIFICATION CHECKLIST
   Read-only. Prints PASS/FAIL per check and a summary. See docs/10-database-verification-checklist.md
   Run any time:  sqlcmd -S "localhost\SQLEXPRESS" -E -C -I -b -d OEMS_DB -i database\09_verify.sql
   ===================================================================== */
USE OEMS_DB;
GO
SET NOCOUNT ON;
CREATE TABLE #r (Id VARCHAR(6), Area VARCHAR(12), Item NVARCHAR(120), Ok BIT, Detail NVARCHAR(200));
GO
DECLARE @n INT;

/* ---------------- S: structure ---------------- */
SELECT @n = COUNT(*) FROM sys.tables WHERE name IN ('Admin','Subject','Teacher','Student','Question','AnswerOption','Exam','ExamQuestion','ExamAttempt','StudentAnswer','Setting','GradeBand','ChangeCounter');
INSERT #r VALUES ('S01','Structure','All 13 expected tables exist', IIF(@n = 13,1,0), CONCAT(@n,' found'));
SELECT @n = COUNT(*) FROM sys.tables WHERE name IN ('Result','Leaderboard');
INSERT #r VALUES ('S02','Structure','No stored Result or Leaderboard table (derived data stays derived)', IIF(@n = 0,1,0), CONCAT(@n,' found'));
SELECT @n = COUNT(*) FROM sys.tables t WHERE NOT EXISTS (SELECT 1 FROM sys.indexes i WHERE i.object_id = t.object_id AND i.is_primary_key = 1);
INSERT #r VALUES ('S03','Structure','Every table has a primary key', IIF(@n = 0,1,0), CONCAT(@n,' without'));
SELECT @n = COUNT(*) FROM sys.foreign_keys WHERE is_disabled = 1 OR is_not_trusted = 1;
INSERT #r VALUES ('S04','Structure','All foreign keys enabled and trusted', IIF(@n = 0,1,0), CONCAT(@n,' bad'));
SELECT @n = COUNT(*) FROM sys.check_constraints WHERE is_disabled = 1 OR is_not_trusted = 1;
INSERT #r VALUES ('S05','Structure','All CHECK constraints enabled and trusted', IIF(@n = 0,1,0), CONCAT(@n,' bad'));
SELECT @n = COUNT(*) FROM sys.foreign_keys WHERE name IN ('FK_Question_Teacher','FK_Exam_Teacher','FK_SA_QuestionOption','FK_Attempt_Student','FK_Attempt_Exam','FK_SA_Attempt','FK_EQ_Exam','FK_EQ_Question','FK_Option_Question','FK_Teacher_Subject');
INSERT #r VALUES ('S06','Structure','Key relationship FKs present (composite subject/option FKs included)', IIF(@n = 10,1,0), CONCAT(@n,' of 10'));
SELECT @n = COUNT(*) FROM sys.indexes WHERE name IN ('UX_AnswerOption_OneCorrect','UX_Attempt_OneOpen','IX_Attempt_Leaderboard','IX_Attempt_Student','IX_Question_Subject','IX_Exam_Subject_Start') AND has_filter IN (0,1);
INSERT #r VALUES ('S07','Structure','Integrity and performance indexes present', IIF(@n = 6,1,0), CONCAT(@n,' of 6'));
SELECT @n = COUNT(*) FROM sys.views WHERE name IN ('vw_AttemptResult','vw_Leaderboard','vw_ExamStats','vw_AdminSummary');
INSERT #r VALUES ('S08','Structure','4 derived views exist', IIF(@n = 4,1,0), CONCAT(@n,' of 4'));
SELECT @n = COUNT(*) FROM sys.procedures WHERE name IN ('sp_StartAttempt','sp_SaveAnswer','sp_SubmitAttempt','sp_FinalizeAttempt','sp_FinalizeExpired','sp_SaveQuestion','sp_DeleteQuestion','sp_SetExamQuestions','sp_SetExamPublished');
INSERT #r VALUES ('S09','Structure','9 stored procedures exist', IIF(@n = 9,1,0), CONCAT(@n,' of 9'));
SELECT @n = COUNT(*) FROM sys.triggers WHERE parent_class = 1 AND name LIKE 'trg[_]%';
INSERT #r VALUES ('S10','Structure','Integrity triggers (4) + live-sync triggers (8) present', IIF(@n = 12,1,0), CONCAT(@n,' of 12'));
SELECT @n = COUNT(*) FROM sys.columns c JOIN sys.tables t ON t.object_id = c.object_id WHERE c.name IN ('Rank','Percentage','Grade','TotalScore') AND t.name <> 'GradeBand';   -- GradeBand is the lookup the grade is derived from
INSERT #r VALUES ('S11','Structure','No derived column (rank, percentage, grade) stored in a table', IIF(@n = 0,1,0), CONCAT(@n,' found'));

/* ---------------- D: data integrity ---------------- */
SELECT @n = COUNT(*) FROM dbo.AnswerOption o WHERE NOT EXISTS (SELECT 1 FROM dbo.Question q WHERE q.QuestionID = o.QuestionID);
INSERT #r VALUES ('D01','Data','No orphan options', IIF(@n = 0,1,0), CONCAT(@n,' orphans'));
SELECT @n = COUNT(*) FROM dbo.Question q WHERE (SELECT COUNT(*) FROM dbo.AnswerOption o WHERE o.QuestionID = q.QuestionID AND o.IsCorrect = 1) <> 1 OR (SELECT COUNT(*) FROM dbo.AnswerOption o WHERE o.QuestionID = q.QuestionID) < 2;
INSERT #r VALUES ('D02','Data','Every question has >= 2 options and exactly 1 correct', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.ExamQuestion eq JOIN dbo.Exam e ON e.ExamID = eq.ExamID JOIN dbo.Question q ON q.QuestionID = eq.QuestionID WHERE e.SubjectID <> q.SubjectID;
INSERT #r VALUES ('D03','Data','Exam questions all belong to the exam subject', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.StudentAnswer sa JOIN dbo.AnswerOption o ON o.OptionID = sa.OptionID WHERE o.QuestionID <> sa.QuestionID;
INSERT #r VALUES ('D04','Data','Every selected option belongs to the answered question', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.StudentAnswer sa JOIN dbo.ExamAttempt a ON a.AttemptID = sa.AttemptID WHERE NOT EXISTS (SELECT 1 FROM dbo.ExamQuestion eq WHERE eq.ExamID = a.ExamID AND eq.QuestionID = sa.QuestionID);
INSERT #r VALUES ('D05','Data','Every answer is for a question that is in the attempted exam', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt a WHERE a.Status <> 'InProgress' AND a.Score <> ISNULL((SELECT SUM(eq.Marks) FROM dbo.StudentAnswer sa JOIN dbo.ExamQuestion eq ON eq.ExamID = a.ExamID AND eq.QuestionID = sa.QuestionID WHERE sa.AttemptID = a.AttemptID AND sa.IsCorrect = 1), 0);
INSERT #r VALUES ('D06','Data','Stored score equals marks of correct answers (recomputed)', IIF(@n = 0,1,0), CONCAT(@n,' mismatches'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt a JOIN dbo.Exam e ON e.ExamID = a.ExamID WHERE a.Score > e.TotalMarks;
INSERT #r VALUES ('D07','Data','No score above the exam total', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.Exam e WHERE e.Status = 'Published' AND e.TotalMarks <> ISNULL((SELECT SUM(Marks) FROM dbo.ExamQuestion WHERE ExamID = e.ExamID), -1);
INSERT #r VALUES ('D08','Data','Published exams: question marks add up to TotalMarks', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM (SELECT StudentID, ExamID FROM dbo.ExamAttempt WHERE Status = 'InProgress' GROUP BY StudentID, ExamID HAVING COUNT(*) > 1) x;
INSERT #r VALUES ('D09','Data','At most one open attempt per student per exam', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt a JOIN dbo.Exam e ON e.ExamID = a.ExamID WHERE a.AttemptNo > e.MaxAttempts;
INSERT #r VALUES ('D10','Data','No student exceeded the attempt limit', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt WHERE Status = 'InProgress' AND DeadlineAt < DATEADD(SECOND, -dbo.fn_Setting('AnswerGraceSeconds') - 60, SYSUTCDATETIME());
INSERT #r VALUES ('D11','Data','No attempt stuck in progress long past its deadline (sweeper works)', IIF(@n = 0,1,0), CONCAT(@n,' stuck'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt a WHERE a.Status <> 'InProgress' AND EXISTS (SELECT 1 FROM dbo.StudentAnswer sa WHERE sa.AttemptID = a.AttemptID AND sa.IsCorrect IS NULL);
INSERT #r VALUES ('D12','Data','Finished attempts have every answer graded', IIF(@n = 0,1,0), CONCAT(@n,' ungraded'));
SELECT @n = COUNT(*) FROM dbo.ExamAttempt a WHERE a.Status <> 'InProgress' AND (SELECT COUNT(*) FROM dbo.StudentAnswer WHERE AttemptID = a.AttemptID) <> (SELECT COUNT(*) FROM dbo.ExamQuestion WHERE ExamID = a.ExamID);
INSERT #r VALUES ('D13','Data','Finished attempts have one answer row per exam question', IIF(@n = 0,1,0), CONCAT(@n,' incomplete'));
SELECT @n = COUNT(*) FROM dbo.vw_Leaderboard l WHERE l.[Rank] <> 1 + (SELECT COUNT(*) FROM dbo.vw_Leaderboard x WHERE x.ExamID = l.ExamID AND x.Score > l.Score);
INSERT #r VALUES ('D14','Data','Leaderboard ranks follow RANK() semantics (ties share a rank)', IIF(@n = 0,1,0), CONCAT(@n,' wrong'));
SELECT @n = COUNT(*) FROM (SELECT StudentID, ExamID FROM dbo.vw_Leaderboard GROUP BY StudentID, ExamID HAVING COUNT(*) > 1) x;
INSERT #r VALUES ('D15','Data','Leaderboard has one row per student per exam', IIF(@n = 0,1,0), CONCAT(@n,' duplicates'));
SELECT @n = COUNT(*) FROM dbo.Question q JOIN dbo.Teacher t ON t.TeacherID = q.TeacherID WHERE t.SubjectID <> q.SubjectID;
INSERT #r VALUES ('D16','Data','Question authors teach the question subject', IIF(@n = 0,1,0), CONCAT(@n,' violations'));
SELECT @n = COUNT(*) FROM dbo.Exam e JOIN dbo.Teacher t ON t.TeacherID = e.TeacherID WHERE t.SubjectID <> e.SubjectID;
INSERT #r VALUES ('D17','Data','Exam teachers teach the exam subject', IIF(@n = 0,1,0), CONCAT(@n,' violations'));

/* ---------------- C: configuration ---------------- */
SELECT @n = COUNT(*) FROM dbo.GradeBand WHERE MinPercentage = 0;
INSERT #r VALUES ('C01','Config','Grade bands cover 0% (every score gets a grade)', IIF(@n = 1,1,0), CONCAT(@n,' band(s) at 0'));
SELECT @n = COUNT(*) FROM dbo.Setting WHERE SettingKey IN ('PassPercentage','AnswerGraceSeconds');
INSERT #r VALUES ('C02','Config','Business constants live in dbo.Setting', IIF(@n = 2,1,0), CONCAT(@n,' of 2'));
SELECT @n = COUNT(*) FROM dbo.ChangeCounter WHERE Scope IN ('catalog','exams','attempts');
INSERT #r VALUES ('C03','Config','Live-sync counters exist for 3 scopes', IIF(@n = 3,1,0), CONCAT(@n,' of 3'));
SELECT @n = dbo.fn_Setting('PassPercentage');
INSERT #r VALUES ('C04','Config','fn_Setting reads the pass mark from the table', IIF(@n IS NOT NULL,1,0), CONCAT('PassPercentage=',@n));

/* ---------------- P: security ---------------- */
SELECT @n = COUNT(*) FROM (SELECT PasswordHash FROM dbo.Admin UNION ALL SELECT PasswordHash FROM dbo.Teacher UNION ALL SELECT PasswordHash FROM dbo.Student) x WHERE PasswordHash NOT LIKE '$2_$%' OR LEN(PasswordHash) <> 60;
INSERT #r VALUES ('P01','Security','All stored passwords are bcrypt hashes', IIF(@n = 0,1,0), CONCAT(@n,' not hashed'));
SELECT @n = COUNT(*) FROM sys.database_principals WHERE name = 'oems_app_role' AND type = 'R';
INSERT #r VALUES ('P02','Security','Least-privilege application role exists', IIF(@n = 1,1,0), CONCAT(@n,' found'));
SELECT @n = COUNT(*) FROM sys.database_permissions p WHERE p.state = 'D' AND USER_NAME(p.grantee_principal_id) = 'oems_app_role' AND p.class = 1 AND OBJECT_NAME(p.major_id) IN ('ExamAttempt','StudentAnswer','Question','AnswerOption','ExamQuestion');
INSERT #r VALUES ('P03','Security','App role denied direct writes to the 5 protected tables (3 verbs each)', IIF(@n = 15,1,0), CONCAT(@n,' of 15 denies'));
SELECT @n = CAST(SERVERPROPERTY('IsIntegratedSecurityOnly') AS INT);
INSERT #r VALUES ('P04','Security','Server accepts Windows authentication only (no SQL logins)', IIF(@n = 1,1,0), IIF(@n = 1,'Windows only','mixed mode'));
SELECT @n = is_disabled FROM sys.server_principals WHERE name = 'sa';
INSERT #r VALUES ('P05','Security','The sa login is disabled', IIF(@n = 1,1,0), IIF(@n = 1,'disabled','ENABLED - disable it'));
SELECT @n = COUNT(*) FROM dbo.Student WHERE Email NOT LIKE '%_@_%._%';
INSERT #r VALUES ('P06','Security','All e-mail addresses well-formed', IIF(@n = 0,1,0), CONCAT(@n,' bad'));
GO
SELECT Id, Area, Item, CASE Ok WHEN 1 THEN 'PASS' ELSE 'FAIL' END AS Result, Detail FROM #r ORDER BY Id;
SELECT SUM(CAST(Ok AS INT)) AS Passed, COUNT(*) AS Total, COUNT(*) - SUM(CAST(Ok AS INT)) AS Failed FROM #r;
DROP TABLE #r;
GO
