import json

from .base import Repository


class ExamRepository(Repository):
    """Exam definitions (teacher/admin side)."""

    def stats(self, subject_id: int | None = None) -> list[dict]:
        if subject_id is None:
            return self.db.all("SELECT * FROM dbo.vw_ExamStats ORDER BY StartTime DESC")
        return self.db.all("SELECT * FROM dbo.vw_ExamStats WHERE SubjectID = ? ORDER BY StartTime DESC", subject_id)

    def stats_one(self, exam_id: int) -> dict | None:
        return self.db.one("SELECT * FROM dbo.vw_ExamStats WHERE ExamID = ?", exam_id)

    def get(self, exam_id: int, subject_id: int) -> dict | None:
        return self.db.one("SELECT * FROM dbo.Exam WHERE ExamID = ? AND SubjectID = ?", exam_id, subject_id)

    def questions(self, exam_id: int) -> list[dict]:
        return self.db.all(
            "SELECT q.QuestionID, q.QuestionText, q.Difficulty, eq.Marks, eq.SortOrder "
            "FROM dbo.ExamQuestion eq JOIN dbo.Question q ON q.QuestionID = eq.QuestionID "
            "WHERE eq.ExamID = ? ORDER BY eq.SortOrder", exam_id)

    def has_attempts(self, exam_id: int) -> bool:
        return self.db.one("SELECT TOP 1 1 AS x FROM dbo.ExamAttempt WHERE ExamID = ?", exam_id) is not None

    def create(self, teacher_id: int, subject_id: int, e) -> int:
        row = self.db.one(
            "DECLARE @o TABLE (ExamID INT); "
            "INSERT dbo.Exam (Title, SubjectID, TeacherID, StartTime, EndTime, DurationMinutes, TotalMarks, MaxAttempts, ResultRelease) "
            "OUTPUT INSERTED.ExamID INTO @o VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?); SELECT * FROM @o",
            e.title.strip(), subject_id, teacher_id, e.start_time, e.end_time, e.duration_minutes,
            e.total_marks, e.max_attempts, e.result_release)
        return row["exam_id"]

    def update(self, exam_id: int, e) -> None:
        self.db.run("UPDATE dbo.Exam SET Title = ?, StartTime = ?, EndTime = ?, DurationMinutes = ?, TotalMarks = ?, "
                    "MaxAttempts = ?, ResultRelease = ? WHERE ExamID = ?", e.title.strip(), e.start_time, e.end_time,
                    e.duration_minutes, e.total_marks, e.max_attempts, e.result_release, exam_id)

    def delete(self, exam_id: int) -> None:
        self.db.run("DELETE dbo.Exam WHERE ExamID = ?", exam_id)        # FK blocks it once attempts exist

    def set_questions(self, exam_id: int, teacher_id: int, items: list[dict]) -> dict:
        return self.db.one("EXEC dbo.sp_SetExamQuestions @ExamID = ?, @TeacherID = ?, @QuestionsJson = ?",
                           exam_id, teacher_id, json.dumps(items))

    def set_published(self, exam_id: int, teacher_id: int, publish: bool) -> None:
        self.db.run("EXEC dbo.sp_SetExamPublished @ExamID = ?, @TeacherID = ?, @Publish = ?", exam_id, teacher_id, int(publish))

    def attempts_of(self, exam_id: int) -> list[dict]:
        return self.db.all(
            "SELECT AttemptID, AttemptNo, StudentName, RegistrationNumber, Status, Score, TotalMarks, Percentage, Grade, SubmittedAt "
            "FROM dbo.vw_AttemptResult WHERE ExamID = ? ORDER BY Score DESC, SubmittedAt", exam_id)

    def question_analysis(self, exam_id: int) -> list[dict]:
        return self.db.all(
            "SELECT q.QuestionID, q.QuestionText, eq.Marks, COUNT(a.AttemptID) AS Answered, "
            "SUM(CASE WHEN sa.IsCorrect = 1 THEN 1 ELSE 0 END) AS Correct "
            "FROM dbo.ExamQuestion eq JOIN dbo.Question q ON q.QuestionID = eq.QuestionID "
            "LEFT JOIN dbo.ExamAttempt a ON a.ExamID = eq.ExamID AND a.Status <> 'InProgress' "
            "LEFT JOIN dbo.StudentAnswer sa ON sa.AttemptID = a.AttemptID AND sa.QuestionID = eq.QuestionID "
            "WHERE eq.ExamID = ? GROUP BY q.QuestionID, q.QuestionText, eq.Marks, eq.SortOrder ORDER BY eq.SortOrder", exam_id)

