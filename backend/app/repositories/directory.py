from __future__ import annotations
"""Admin-managed master data: subjects, teachers, students."""
import pyodbc

from ..core.errors import is_reference_conflict, not_found
from .base import Repository


class SubjectRepository(Repository):
    def list(self) -> list[dict]:
        return self.db.all("SELECT SubjectID, SubjectCode, SubjectName, CreatedAt FROM dbo.Subject ORDER BY SubjectName")

    def create(self, code: str, name: str, admin_id: int) -> dict:
        return self.db.one("DECLARE @o TABLE (SubjectID INT, SubjectCode VARCHAR(20), SubjectName NVARCHAR(100)); "
                           "INSERT dbo.Subject (SubjectCode, SubjectName, CreatedByAdminID) "
                           "OUTPUT INSERTED.SubjectID, INSERTED.SubjectCode, INSERTED.SubjectName INTO @o VALUES (?, ?, ?); "
                           "SELECT * FROM @o", code, name, admin_id)

    def update(self, subject_id: int, code: str, name: str) -> None:
        if not self.db.run("UPDATE dbo.Subject SET SubjectCode = ?, SubjectName = ? WHERE SubjectID = ?", code, name, subject_id):
            raise not_found("Subject")

    def delete(self, subject_id: int) -> None:
        if not self.db.run("DELETE dbo.Subject WHERE SubjectID = ?", subject_id):   # FK violation -> 409
            raise not_found("Subject")

    def overview(self) -> list[dict]:
        return self.db.all(
            "SELECT s.SubjectID, s.SubjectCode, s.SubjectName, "
            "(SELECT COUNT(*) FROM dbo.Teacher t WHERE t.SubjectID = s.SubjectID AND t.IsActive = 1) AS Teachers, "
            "(SELECT COUNT(*) FROM dbo.Question q WHERE q.SubjectID = s.SubjectID AND q.IsActive = 1) AS Questions, "
            "(SELECT COUNT(*) FROM dbo.Exam e WHERE e.SubjectID = s.SubjectID) AS Exams "
            "FROM dbo.Subject s ORDER BY s.SubjectName")


class TeacherRepository(Repository):
    def list(self) -> list[dict]:
        return self.db.all(
            "SELECT t.TeacherID, t.Name, t.Email, t.SubjectID, s.SubjectName, t.IsActive, t.CreatedAt, "
            "(SELECT COUNT(*) FROM dbo.Exam e WHERE e.TeacherID = t.TeacherID) AS Exams "
            "FROM dbo.Teacher t JOIN dbo.Subject s ON s.SubjectID = t.SubjectID ORDER BY t.Name")

    def create(self, name, email, pw_hash, subject_id, active, admin_id) -> dict:
        return self.db.one(
            "DECLARE @o TABLE (TeacherID INT, Name NVARCHAR(100), Email NVARCHAR(150), SubjectID INT); "
            "INSERT dbo.Teacher (Name, Email, PasswordHash, SubjectID, IsActive, CreatedByAdminID) "
            "OUTPUT INSERTED.TeacherID, INSERTED.Name, INSERTED.Email, INSERTED.SubjectID INTO @o VALUES (?, ?, ?, ?, ?, ?); "
            "SELECT * FROM @o",
            name, email, pw_hash, subject_id, int(active), admin_id)

    def update(self, teacher_id, name, email, subject_id, active, pw_hash=None) -> None:
        if not self.db.run("UPDATE dbo.Teacher SET Name = ?, Email = ?, SubjectID = ?, IsActive = ? WHERE TeacherID = ?",
                           name, email, subject_id, int(active), teacher_id):
            raise not_found("Teacher")
        if pw_hash:
            self.db.run("UPDATE dbo.Teacher SET PasswordHash = ?, PasswordChangedAt = SYSUTCDATETIME() WHERE TeacherID = ?", pw_hash, teacher_id)

    def remove(self, teacher_id: int) -> str:
        """Delete when nothing references the teacher, otherwise deactivate (history stays valid)."""
        try:
            n = self.db.run("DELETE dbo.Teacher WHERE TeacherID = ?", teacher_id)
        except pyodbc.Error as exc:
            if not is_reference_conflict(exc):
                raise
            self.db.run("UPDATE dbo.Teacher SET IsActive = 0 WHERE TeacherID = ?", teacher_id)
            return "deactivated"
        if not n:
            raise not_found("Teacher")
        return "deleted"


class StudentRepository(Repository):
    def list(self) -> list[dict]:
        return self.db.all(
            "SELECT s.StudentID, s.Name, s.Email, s.RegistrationNumber, s.IsActive, s.CreatedAt, "
            "(SELECT COUNT(*) FROM dbo.ExamAttempt a WHERE a.StudentID = s.StudentID AND a.Status <> 'InProgress') AS Attempts, "
            "(SELECT CAST(AVG(r.Percentage) AS DECIMAL(5,2)) FROM dbo.vw_AttemptResult r WHERE r.StudentID = s.StudentID) AS AvgPercentage "
            "FROM dbo.Student s ORDER BY s.Name")

    def update(self, student_id: int, active: bool, pw_hash: str | None) -> None:
        if not self.db.run("UPDATE dbo.Student SET IsActive = ? WHERE StudentID = ?", int(active), student_id):
            raise not_found("Student")
        if pw_hash:
            self.db.run("UPDATE dbo.Student SET PasswordHash = ?, PasswordChangedAt = SYSUTCDATETIME() WHERE StudentID = ?", pw_hash, student_id)



