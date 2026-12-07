from .base import Repository


class AttemptRepository(Repository):
    """Everything a student does: catalogue, attempts, answers, results. Writes use stored procedures."""

    def finalize_expired(self, student_id: int | None = None) -> None:
        self.db.run("EXEC dbo.sp_FinalizeExpired @StudentID = ?", student_id)

    def catalogue(self, student_id: int) -> list[dict]:
        return self.db.all(
            "SELECT e.ExamID, e.Title, sub.SubjectName, e.StartTime, e.EndTime, e.DurationMinutes, e.TotalMarks, "
            "       e.MaxAttempts, e.ResultRelease, qc.QuestionCount, u.AttemptsUsed, u.OpenAttemptID, u.BestScore, "
            "       CASE WHEN u.OpenAttemptID IS NOT NULL THEN 'in_progress' "
            "            WHEN SYSUTCDATETIME() < e.StartTime THEN 'upcoming' "
            "            WHEN SYSUTCDATETIME() >= e.EndTime THEN CASE WHEN u.AttemptsUsed > 0 THEN 'completed' ELSE 'missed' END "
            "            WHEN u.AttemptsUsed >= e.MaxAttempts THEN 'completed' ELSE 'open' END AS State "
            "FROM dbo.Exam e JOIN dbo.Subject sub ON sub.SubjectID = e.SubjectID "
            "CROSS APPLY (SELECT COUNT(*) AS QuestionCount FROM dbo.ExamQuestion x WHERE x.ExamID = e.ExamID) qc "
            "CROSS APPLY (SELECT COUNT(*) AS AttemptsUsed, "
            "             MAX(CASE WHEN a.Status = 'InProgress' THEN a.AttemptID END) AS OpenAttemptID, "
            "             MAX(CASE WHEN a.Status <> 'InProgress' THEN a.Score END) AS BestScore "
            "             FROM dbo.ExamAttempt a WHERE a.StudentID = ? AND a.ExamID = e.ExamID) u "
            "WHERE e.Status = 'Published' "
            "ORDER BY CASE WHEN e.EndTime > SYSUTCDATETIME() THEN 0 ELSE 1 END, e.StartTime", student_id)

    def history(self, student_id: int) -> list[dict]:
        return self.db.all(
            "SELECT a.AttemptID, a.ExamID, e.Title AS ExamTitle, sub.SubjectName, a.AttemptNo, a.Status, a.StartedAt, "
            "       a.SubmittedAt, a.Score, e.TotalMarks, "
            "       CASE WHEN a.Score IS NULL THEN NULL ELSE CAST(a.Score * 100.0 / e.TotalMarks AS DECIMAL(5,2)) END AS Percentage, "
            "       CASE WHEN a.Score IS NULL THEN NULL ELSE dbo.fn_Grade(CAST(a.Score * 100.0 / e.TotalMarks AS DECIMAL(5,2))) END AS Grade "
            "FROM dbo.ExamAttempt a JOIN dbo.Exam e ON e.ExamID = a.ExamID JOIN dbo.Subject sub ON sub.SubjectID = e.SubjectID "
            "WHERE a.StudentID = ? ORDER BY a.StartedAt DESC", student_id)

    def summary(self, student_id: int) -> dict:
        return self.db.one(
            "SELECT COUNT(*) AS Completed, CAST(AVG(Percentage) AS DECIMAL(5,2)) AS AvgPercentage, MAX(Percentage) AS BestPercentage "
            "FROM dbo.vw_AttemptResult WHERE StudentID = ?", student_id)

    # ---- taking an exam
    def start(self, student_id: int, exam_id: int) -> dict:
        return self.db.one("EXEC dbo.sp_StartAttempt @StudentID = ?, @ExamID = ?", student_id, exam_id)

    def owned(self, attempt_id: int, student_id: int) -> dict | None:
        return self.db.one(
            "SELECT a.AttemptID, a.ExamID, a.Status, a.StartedAt, a.DeadlineAt, e.Title, e.TotalMarks, e.DurationMinutes, "
            "       SYSUTCDATETIME() AS ServerTime, DATEDIFF(SECOND, SYSUTCDATETIME(), a.DeadlineAt) AS RemainingSeconds "
            "FROM dbo.ExamAttempt a JOIN dbo.Exam e ON e.ExamID = a.ExamID "
            "WHERE a.AttemptID = ? AND a.StudentID = ?", attempt_id, student_id)

    def questions(self, exam_id: int) -> list[dict]:
        return self.db.all("SELECT q.QuestionID, q.QuestionText, eq.Marks FROM dbo.ExamQuestion eq "
                           "JOIN dbo.Question q ON q.QuestionID = eq.QuestionID WHERE eq.ExamID = ? ORDER BY eq.SortOrder", exam_id)

    def options(self, exam_id: int) -> list[dict]:
        # IsCorrect is deliberately NOT selected: the answer key never reaches the browser
        return self.db.all("SELECT o.OptionID, o.QuestionID, o.OptionText FROM dbo.AnswerOption o "
                           "JOIN dbo.ExamQuestion eq ON eq.QuestionID = o.QuestionID WHERE eq.ExamID = ? ORDER BY o.OptionID", exam_id)

    def saved_answers(self, attempt_id: int) -> list[dict]:
        return self.db.all("SELECT QuestionID, OptionID FROM dbo.StudentAnswer WHERE AttemptID = ?", attempt_id)

    def save_answer(self, attempt_id: int, student_id: int, question_id: int, option_id: int | None) -> None:
        self.db.all("EXEC dbo.sp_SaveAnswer @AttemptID = ?, @StudentID = ?, @QuestionID = ?, @OptionID = ?",
                    attempt_id, student_id, question_id, option_id)

    def submit(self, attempt_id: int, student_id: int) -> dict:
        return self.db.one("EXEC dbo.sp_SubmitAttempt @AttemptID = ?, @StudentID = ?", attempt_id, student_id)

    # ---- results
    def result(self, attempt_id: int, student_id: int) -> dict | None:
        return self.db.one("SELECT * FROM dbo.vw_AttemptResult WHERE AttemptID = ? AND StudentID = ?", attempt_id, student_id)

    def release_info(self, exam_id: int) -> dict:
        return self.db.one("SELECT ResultRelease, EndTime, SYSUTCDATETIME() AS Now FROM dbo.Exam WHERE ExamID = ?", exam_id)

    def rank(self, exam_id: int, student_id: int) -> dict | None:
        return self.db.one("SELECT [Rank] AS Rank, (SELECT COUNT(*) FROM dbo.vw_Leaderboard WHERE ExamID = ?) AS Participants "
                           "FROM dbo.vw_Leaderboard WHERE ExamID = ? AND StudentID = ?", exam_id, exam_id, student_id)

    def review(self, attempt_id: int, exam_id: int) -> list[dict]:
        return self.db.all(
            "SELECT q.QuestionID, q.QuestionText, eq.Marks, sa.OptionID AS SelectedOptionID, ISNULL(sa.IsCorrect, 0) AS IsCorrect, "
            "       (SELECT OptionID FROM dbo.AnswerOption c WHERE c.QuestionID = q.QuestionID AND c.IsCorrect = 1) AS CorrectOptionID "
            "FROM dbo.ExamQuestion eq JOIN dbo.Question q ON q.QuestionID = eq.QuestionID "
            "LEFT JOIN dbo.StudentAnswer sa ON sa.AttemptID = ? AND sa.QuestionID = eq.QuestionID "
            "WHERE eq.ExamID = ? ORDER BY eq.SortOrder", attempt_id, exam_id)
