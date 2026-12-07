/* =====================================================================
   03_views.sql : grade function + derived views
   The leaderboard is a VIEW, never a table; rank is never stored (FR-D3..D8)
   ===================================================================== */
USE OEMS_DB;
GO

CREATE OR ALTER FUNCTION dbo.fn_Grade (@Pct DECIMAL(5,2))
RETURNS VARCHAR(2)
AS
BEGIN
    -- highest band whose minimum is reached; bands live in dbo.GradeBand
    RETURN (SELECT TOP 1 Grade FROM dbo.GradeBand WHERE @Pct >= MinPercentage ORDER BY MinPercentage DESC);
END;
GO
/* Every finished attempt with percentage and grade. Base for the views below. */
CREATE OR ALTER VIEW dbo.vw_AttemptResult
AS
SELECT  a.AttemptID, a.AttemptNo, a.StudentID, s.Name AS StudentName, s.RegistrationNumber,
        a.ExamID, e.Title AS ExamTitle, e.SubjectID, sub.SubjectName, e.TeacherID,
        a.Status, a.StartedAt, a.SubmittedAt, a.Score, e.TotalMarks,
        CAST(a.Score * 100.0 / e.TotalMarks AS DECIMAL(5,2)) AS Percentage,
        dbo.fn_Grade(CAST(a.Score * 100.0 / e.TotalMarks AS DECIMAL(5,2))) AS Grade
FROM    dbo.ExamAttempt a
JOIN    dbo.Student s   ON s.StudentID = a.StudentID
JOIN    dbo.Exam e      ON e.ExamID = a.ExamID
JOIN    dbo.Subject sub ON sub.SubjectID = e.SubjectID
WHERE   a.Status IN ('Submitted','TimedOut');      -- FR-D7: incomplete attempts are excluded
GO

/* Derived leaderboard.
   Eligibility : final attempts only (Submitted or auto-submitted TimedOut).
   One row per student per exam = that student's BEST attempt (ties -> earliest submission).
   Tie policy  : RANK() = equal scores share a rank, next rank is skipped (1,2,2,4).
                 Display order within a tie: earlier SubmittedAt first.
   Rank is per exam; filter by SubjectID to list several exams of a subject.   */
CREATE OR ALTER VIEW dbo.vw_Leaderboard
AS
WITH best AS (
    SELECT r.*, ROW_NUMBER() OVER (PARTITION BY r.StudentID, r.ExamID
                                   ORDER BY r.Score DESC, r.SubmittedAt ASC) AS rn
    FROM dbo.vw_AttemptResult r
)
SELECT  b.StudentID, b.StudentName, b.RegistrationNumber,
        b.ExamID, b.ExamTitle, b.SubjectID, b.SubjectName,
        b.Score, b.TotalMarks, b.Percentage, b.Grade, b.SubmittedAt,
        RANK() OVER (PARTITION BY b.ExamID ORDER BY b.Score DESC) AS [Rank]
FROM    best b
WHERE   b.rn = 1;
GO

/* Per-exam statistics for teacher / admin dashboards. */
CREATE OR ALTER VIEW dbo.vw_ExamStats
AS
SELECT  e.ExamID, e.Title, e.SubjectID, sub.SubjectName, e.TeacherID, e.Status,
        e.StartTime, e.EndTime, e.DurationMinutes, e.TotalMarks,
        (SELECT COUNT(*) FROM dbo.ExamQuestion eq WHERE eq.ExamID = e.ExamID) AS QuestionCount,
        COUNT(r.AttemptID)                                    AS FinishedAttempts,
        COUNT(DISTINCT r.StudentID)                           AS Participants,
        CAST(AVG(r.Percentage) AS DECIMAL(5,2))               AS AvgPercentage,
        MAX(r.Score) AS HighScore, MIN(r.Score) AS LowScore,
        SUM(CASE WHEN r.Percentage >= dbo.fn_Setting('PassPercentage') THEN 1 ELSE 0 END)   AS PassedAttempts
FROM    dbo.Exam e
JOIN    dbo.Subject sub ON sub.SubjectID = e.SubjectID
LEFT JOIN dbo.vw_AttemptResult r ON r.ExamID = e.ExamID
GROUP BY e.ExamID, e.Title, e.SubjectID, sub.SubjectName, e.TeacherID, e.Status,
         e.StartTime, e.EndTime, e.DurationMinutes, e.TotalMarks;
GO

/* System-wide counters for the admin dashboard (FR-D1). Single row, always live. */
CREATE OR ALTER VIEW dbo.vw_AdminSummary
AS
SELECT
    (SELECT COUNT(*) FROM dbo.Subject)                                         AS Subjects,
    (SELECT COUNT(*) FROM dbo.Teacher WHERE IsActive = 1)                      AS Teachers,
    (SELECT COUNT(*) FROM dbo.Student WHERE IsActive = 1)                      AS Students,
    (SELECT COUNT(*) FROM dbo.Question WHERE IsActive = 1)                     AS Questions,
    (SELECT COUNT(*) FROM dbo.Exam)                                            AS Exams,
    (SELECT COUNT(*) FROM dbo.Exam WHERE Status = 'Published' AND EndTime > SYSUTCDATETIME()) AS OpenOrUpcomingExams,
    (SELECT COUNT(*) FROM dbo.ExamAttempt WHERE Status IN ('Submitted','TimedOut')) AS CompletedAttempts,
    (SELECT COUNT(*) FROM dbo.ExamAttempt WHERE Status = 'InProgress')         AS AttemptsInProgress,
    (SELECT CAST(AVG(Percentage) AS DECIMAL(5,2)) FROM dbo.vw_AttemptResult)   AS AvgPercentage;
GO

