from .base import Repository


class ReportRepository(Repository):
    """Read-only aggregates built on the database views (nothing here is stored)."""

    def admin_totals(self) -> dict:
        return self.db.one("SELECT * FROM dbo.vw_AdminSummary")

    def recent_exams(self, limit: int = 8) -> list[dict]:
        return self.db.all("SELECT TOP (?) ExamID, Title, SubjectName, Status, StartTime, Participants, AvgPercentage "
                           "FROM dbo.vw_ExamStats ORDER BY StartTime DESC", limit)

    def latest_attempts(self, limit: int = 100, subject_id: int | None = None) -> list[dict]:
        cond, params = ("WHERE SubjectID = ?", [subject_id]) if subject_id is not None else ("", [])
        return self.db.all("SELECT TOP (?) AttemptID, StudentName, RegistrationNumber, ExamTitle, SubjectName, Status, Score, "
                           f"TotalMarks, Percentage, Grade, SubmittedAt FROM dbo.vw_AttemptResult {cond} ORDER BY SubmittedAt DESC",
                           limit, *params)

    def teacher_totals(self, subject_id: int) -> dict:
        return self.db.one(
            "SELECT (SELECT COUNT(*) FROM dbo.Question WHERE SubjectID = ? AND IsActive = 1) AS Questions, "
            "(SELECT COUNT(*) FROM dbo.Exam WHERE SubjectID = ?) AS Exams, "
            "(SELECT COUNT(*) FROM dbo.Exam WHERE SubjectID = ? AND Status = 'Published' AND EndTime > SYSUTCDATETIME()) AS ActiveExams, "
            "(SELECT COUNT(DISTINCT StudentID) FROM dbo.vw_AttemptResult WHERE SubjectID = ?) AS Students, "
            "(SELECT CAST(AVG(Percentage) AS DECIMAL(5,2)) FROM dbo.vw_AttemptResult WHERE SubjectID = ?) AS AvgPercentage",
            subject_id, subject_id, subject_id, subject_id, subject_id)

    def subject(self, subject_id: int) -> dict | None:
        return self.db.one("SELECT SubjectID, SubjectCode, SubjectName FROM dbo.Subject WHERE SubjectID = ?", subject_id)

    def leaderboard(self, exam_id: int | None, subject_id: int | None, limit: int) -> list[dict]:
        where, params = [], []
        if exam_id is not None:
            where.append("ExamID = ?"); params.append(exam_id)
        if subject_id is not None:
            where.append("SubjectID = ?"); params.append(subject_id)
        return self.db.all(
            "SELECT TOP (?) StudentID, StudentName, RegistrationNumber, ExamID, ExamTitle, SubjectName, Score, TotalMarks, "
            "Percentage, Grade, SubmittedAt, [Rank] AS Rank FROM dbo.vw_Leaderboard"
            + (" WHERE " + " AND ".join(where) if where else "") + " ORDER BY ExamID, [Rank], SubmittedAt", limit, *params)

    def leaderboard_exams(self, subject_id: int | None) -> list[dict]:
        return self.db.all(
            "SELECT e.ExamID, e.Title, e.SubjectID, s.SubjectName FROM dbo.Exam e JOIN dbo.Subject s ON s.SubjectID = e.SubjectID "
            "WHERE e.Status = 'Published' AND (? IS NULL OR e.SubjectID = ?) "
            "AND EXISTS (SELECT 1 FROM dbo.vw_Leaderboard l WHERE l.ExamID = e.ExamID) ORDER BY e.StartTime DESC",
            subject_id, subject_id)

    def subjects(self, subject_id: int | None) -> list[dict]:
        return self.db.all("SELECT SubjectID, SubjectName FROM dbo.Subject WHERE (? IS NULL OR SubjectID = ?) ORDER BY SubjectName",
                           subject_id, subject_id)

    def live_versions(self) -> dict:
        rows = self.db.all("SELECT Scope, Version FROM dbo.ChangeCounter")
        return {r["scope"]: r["version"] for r in rows}

    def pass_percentage(self) -> int:
        return self.db.one("SELECT dbo.fn_Setting('PassPercentage') AS v")["v"]
