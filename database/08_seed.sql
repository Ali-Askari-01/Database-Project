/* =====================================================================
   06_seed.sql : demo data. Every account password = Password@123
   (bcrypt hash below). Data is created through the real stored
   procedures so that all integrity rules are exercised by the seed itself.
   ===================================================================== */
USE OEMS_DB;
GO
SET NOCOUNT ON;
DECLARE @pw VARCHAR(255) = '$2b$12$9vhSPFcR7zzcoPP5/w.Yku8ukxKZAoP6CB3PAiFJ9e5h91R4rGjb2';

INSERT dbo.Admin (Name, Email, PasswordHash) VALUES (N'System Admin', 'admin@oems.edu', @pw);

INSERT dbo.Subject (SubjectCode, SubjectName, CreatedByAdminID) VALUES
 ('CS-355', N'Database Systems', 1),
 ('CS-101', N'Programming Fundamentals', 1),
 ('CS-201', N'Data Structures', 1);

INSERT dbo.Teacher (Name, Email, PasswordHash, SubjectID, CreatedByAdminID) VALUES
 (N'Dr. Edgar Codd',   'codd@oems.edu',   @pw, 1, 1),
 (N'Prof. Ada Lovelace','ada@oems.edu',   @pw, 2, 1);

INSERT dbo.Student (Name, Email, PasswordHash, RegistrationNumber) VALUES
 (N'Muhammad Abbas Ali',        'abbas@student.oems.edu', @pw, '10862'),
 (N'Syed Ali Askari Jafri',     'askari@student.oems.edu', @pw, '11269'),
 (N'Syed Muhammad Ali Abbas Zaidi','zaidi@student.oems.edu', @pw, '11233'),
 (N'Sara Khan',                 'sara@student.oems.edu',  @pw, '10901'),
 (N'Hamza Raza',                'hamza@student.oems.edu', @pw, '10944');

/* ---- Question bank (teacher 1 = Database Systems, teacher 2 = Programming) ---- */
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy',   @QuestionText=N'Which of the following SQL statements is a DML statement?',
  @OptionsJson=N'[{"text":"CREATE TABLE","isCorrect":false},{"text":"UPDATE","isCorrect":true},{"text":"DROP","isCorrect":false},{"text":"GRANT","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy',   @QuestionText=N'Which key uniquely identifies every row of a table?',
  @OptionsJson=N'[{"text":"Foreign key","isCorrect":false},{"text":"Primary key","isCorrect":true},{"text":"Candidate attribute","isCorrect":false},{"text":"Composite index","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy',   @QuestionText=N'Which constraint forces a value to match an existing row in a parent table?',
  @OptionsJson=N'[{"text":"UNIQUE","isCorrect":false},{"text":"CHECK","isCorrect":false},{"text":"FOREIGN KEY","isCorrect":true},{"text":"DEFAULT","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Medium', @QuestionText=N'Which normal form removes partial dependencies on a composite key?',
  @OptionsJson=N'[{"text":"1NF","isCorrect":false},{"text":"2NF","isCorrect":true},{"text":"3NF","isCorrect":false},{"text":"BCNF","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Medium', @QuestionText=N'Which join returns every row of the left table plus matching rows of the right table?',
  @OptionsJson=N'[{"text":"INNER JOIN","isCorrect":false},{"text":"RIGHT JOIN","isCorrect":false},{"text":"LEFT JOIN","isCorrect":true},{"text":"CROSS JOIN","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Medium', @QuestionText=N'In ACID, what does the letter "I" stand for?',
  @OptionsJson=N'[{"text":"Integrity","isCorrect":false},{"text":"Isolation","isCorrect":true},{"text":"Indexing","isCorrect":false},{"text":"Inheritance","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Hard',   @QuestionText=N'Which clause filters groups AFTER aggregation has been applied?',
  @OptionsJson=N'[{"text":"WHERE","isCorrect":false},{"text":"GROUP BY","isCorrect":false},{"text":"ORDER BY","isCorrect":false},{"text":"HAVING","isCorrect":true}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Medium', @QuestionText=N'Which statement removes all rows of a table quickly with minimal logging and keeps the table definition?',
  @OptionsJson=N'[{"text":"DELETE","isCorrect":false},{"text":"DROP TABLE","isCorrect":false},{"text":"TRUNCATE TABLE","isCorrect":true},{"text":"REMOVE","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Hard',   @QuestionText=N'Which window function gives tied rows the same rank and then skips the following rank numbers?',
  @OptionsJson=N'[{"text":"ROW_NUMBER()","isCorrect":false},{"text":"DENSE_RANK()","isCorrect":false},{"text":"NTILE()","isCorrect":false},{"text":"RANK()","isCorrect":true}]';
EXEC dbo.sp_SaveQuestion @TeacherID=1, @Difficulty='Easy',   @QuestionText=N'What is the main purpose of a database index?',
  @OptionsJson=N'[{"text":"Speed up data retrieval","isCorrect":true},{"text":"Encrypt data","isCorrect":false},{"text":"Reduce disk usage","isCorrect":false},{"text":"Enforce passwords","isCorrect":false}]';

EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Easy',   @QuestionText=N'Which loop construct always executes its body at least once?',
  @OptionsJson=N'[{"text":"for","isCorrect":false},{"text":"while","isCorrect":false},{"text":"do-while","isCorrect":true},{"text":"foreach","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Easy',   @QuestionText=N'What is the value of 7 // 2 in Python?',
  @OptionsJson=N'[{"text":"3.5","isCorrect":false},{"text":"4","isCorrect":false},{"text":"3","isCorrect":true},{"text":"2","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Medium', @QuestionText=N'What is the time complexity of binary search on a sorted array?',
  @OptionsJson=N'[{"text":"O(n)","isCorrect":false},{"text":"O(log n)","isCorrect":true},{"text":"O(n log n)","isCorrect":false},{"text":"O(1)","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Medium', @QuestionText=N'Which data structure follows the LIFO principle?',
  @OptionsJson=N'[{"text":"Queue","isCorrect":false},{"text":"Stack","isCorrect":true},{"text":"Heap","isCorrect":false},{"text":"Graph","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Easy',   @QuestionText=N'Which keyword defines a function in Python?',
  @OptionsJson=N'[{"text":"func","isCorrect":false},{"text":"function","isCorrect":false},{"text":"def","isCorrect":true},{"text":"lambda only","isCorrect":false}]';
EXEC dbo.sp_SaveQuestion @TeacherID=2, @Difficulty='Hard',   @QuestionText=N'What must every recursive function have so that it terminates?',
  @OptionsJson=N'[{"text":"A loop","isCorrect":false},{"text":"A global variable","isCorrect":false},{"text":"A base case","isCorrect":true},{"text":"A return type","isCorrect":false}]';

/* ---- Exams. Past exam is created open, attempted, then shifted into the past ---- */
INSERT dbo.Exam (Title, SubjectID, TeacherID, StartTime, EndTime, DurationMinutes, TotalMarks, MaxAttempts, ResultRelease) VALUES
 (N'DBMS Midterm Quiz',          1, 1, DATEADD(HOUR,-1,SYSUTCDATETIME()), DATEADD(DAY,2,SYSUTCDATETIME()),  20, 10, 1, 'Immediate'),
 (N'SQL & Normalization Quiz',   1, 1, DATEADD(HOUR,-1,SYSUTCDATETIME()), DATEADD(DAY,30,SYSUTCDATETIME()), 15, 10, 2, 'Immediate'),
 (N'Advanced SQL (Upcoming)',    1, 1, DATEADD(DAY,3,SYSUTCDATETIME()),   DATEADD(DAY,5,SYSUTCDATETIME()),  20, 10, 1, 'AfterClose'),
 (N'Programming Quiz 1',         2, 2, DATEADD(HOUR,-1,SYSUTCDATETIME()), DATEADD(DAY,30,SYSUTCDATETIME()), 20, 10, 1, 'Immediate'),
 (N'Final Exam (Draft)',         1, 1, DATEADD(DAY,20,SYSUTCDATETIME()),  DATEADD(DAY,21,SYSUTCDATETIME()), 60, 40, 1, 'Immediate');

EXEC dbo.sp_SetExamQuestions @ExamID=1, @TeacherID=1, @QuestionsJson=N'[{"questionId":1,"marks":2},{"questionId":2,"marks":2},{"questionId":3,"marks":2},{"questionId":4,"marks":2},{"questionId":5,"marks":2}]';
EXEC dbo.sp_SetExamQuestions @ExamID=2, @TeacherID=1, @QuestionsJson=N'[{"questionId":6,"marks":2},{"questionId":7,"marks":2},{"questionId":8,"marks":2},{"questionId":9,"marks":2},{"questionId":10,"marks":2}]';
EXEC dbo.sp_SetExamQuestions @ExamID=3, @TeacherID=1, @QuestionsJson=N'[{"questionId":7,"marks":3},{"questionId":8,"marks":3},{"questionId":9,"marks":4}]';
EXEC dbo.sp_SetExamQuestions @ExamID=4, @TeacherID=2, @QuestionsJson=N'[{"questionId":11,"marks":2},{"questionId":12,"marks":2},{"questionId":13,"marks":2},{"questionId":14,"marks":2},{"questionId":15,"marks":1},{"questionId":16,"marks":1}]';
EXEC dbo.sp_SetExamPublished @ExamID=1, @TeacherID=1, @Publish=1;
EXEC dbo.sp_SetExamPublished @ExamID=2, @TeacherID=1, @Publish=1;
EXEC dbo.sp_SetExamPublished @ExamID=3, @TeacherID=1, @Publish=1;
EXEC dbo.sp_SetExamPublished @ExamID=4, @TeacherID=2, @Publish=1;
GO

/* ---- Simulated attempts: (student, exam, how many leading questions answered correctly) ---- */
DECLARE @plan TABLE (StudentID INT, ExamID INT, NumCorrect INT);
INSERT @plan VALUES (1,1,5),(2,1,4),(3,1,4),(4,1,2),     -- DBMS Midterm: tie between students 2 and 3
                    (1,2,4),(2,2,5),                     -- SQL & Normalization
                    (2,4,4),(3,4,6);                     -- Programming Quiz
CREATE TABLE #s (AttemptID INT, DeadlineAt DATETIME2(0), Resumed BIT);
CREATE TABLE #r (AttemptID INT, Status VARCHAR(10), Score INT, TotalMarks INT, Percentage DECIMAL(5,2), Grade VARCHAR(2));
DECLARE @st INT, @ex INT, @n INT, @att INT, @q INT, @o INT, @i INT;
DECLARE pc CURSOR LOCAL FAST_FORWARD FOR SELECT StudentID, ExamID, NumCorrect FROM @plan;
OPEN pc; FETCH NEXT FROM pc INTO @st, @ex, @n;
WHILE @@FETCH_STATUS = 0
BEGIN
    DELETE #s; INSERT #s EXEC dbo.sp_StartAttempt @StudentID=@st, @ExamID=@ex;
    SELECT @att = AttemptID FROM #s;
    SET @i = 0;
    DECLARE qc CURSOR LOCAL FAST_FORWARD FOR SELECT QuestionID FROM dbo.ExamQuestion WHERE ExamID=@ex ORDER BY SortOrder;
    OPEN qc; FETCH NEXT FROM qc INTO @q;
    WHILE @@FETCH_STATUS = 0
    BEGIN
        SET @i += 1;
        IF @i <= @n SELECT @o = OptionID FROM dbo.AnswerOption WHERE QuestionID=@q AND IsCorrect=1;
        ELSE        SELECT @o = MIN(OptionID) FROM dbo.AnswerOption WHERE QuestionID=@q AND IsCorrect=0;
        EXEC dbo.sp_SaveAnswer @AttemptID=@att, @StudentID=@st, @QuestionID=@q, @OptionID=@o;
        FETCH NEXT FROM qc INTO @q;
    END
    CLOSE qc; DEALLOCATE qc;
    DELETE #r; INSERT #r EXEC dbo.sp_SubmitAttempt @AttemptID=@att, @StudentID=@st;
    FETCH NEXT FROM pc INTO @st, @ex, @n;
END
CLOSE pc; DEALLOCATE pc;
DROP TABLE #s; DROP TABLE #r;

-- make exam 1 a finished exam from 4 days ago; spread attempt times a little
UPDATE dbo.Exam SET StartTime = DATEADD(DAY,-4,StartTime), EndTime = DATEADD(HOUR,5,DATEADD(DAY,-4,StartTime)) WHERE ExamID = 1;
UPDATE dbo.ExamAttempt SET StartedAt = DATEADD(MINUTE, -(4*1440) + AttemptID*7, StartedAt),
       DeadlineAt = DATEADD(MINUTE, -(4*1440) + AttemptID*7, DeadlineAt),
       SubmittedAt = DATEADD(MINUTE, -(4*1440) + AttemptID*7 , SubmittedAt)
WHERE ExamID = 1;
GO
PRINT 'Seed complete.';
SELECT 'Subjects' AS [Table], COUNT(*) AS Rows FROM dbo.Subject UNION ALL
SELECT 'Questions', COUNT(*) FROM dbo.Question UNION ALL SELECT 'Options', COUNT(*) FROM dbo.AnswerOption UNION ALL
SELECT 'Exams', COUNT(*) FROM dbo.Exam UNION ALL SELECT 'Attempts', COUNT(*) FROM dbo.ExamAttempt UNION ALL
SELECT 'Answers', COUNT(*) FROM dbo.StudentAnswer;
GO

