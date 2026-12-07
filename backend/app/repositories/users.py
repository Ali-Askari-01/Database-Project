from ..domain.accounts import AccountKind
from .base import Repository


class UserRepository(Repository):
    """Accounts of any kind (Student / Teacher / Admin)."""

    def find_by_email(self, kind: AccountKind, email: str) -> dict | None:
        return self.db.one(kind.lookup_sql("t.Email = ?"), email)

    def find_active(self, kind: AccountKind, user_id: int) -> dict | None:
        cond = f"t.{kind.key} = ?" + (" AND t.IsActive = 1" if kind.has_active else "")
        return self.db.one(kind.lookup_sql(cond), user_id)

    def create_student(self, name: str, email: str, pw_hash: str, reg: str) -> dict:
        return self.db.one(
            "DECLARE @o TABLE (id INT, Name NVARCHAR(100), Email NVARCHAR(150), RegistrationNumber VARCHAR(50)); "
            "INSERT dbo.Student (Name, Email, PasswordHash, RegistrationNumber) "
            "OUTPUT INSERTED.StudentID, INSERTED.Name, INSERTED.Email, INSERTED.RegistrationNumber INTO @o "
            "VALUES (?, ?, ?, ?); SELECT * FROM @o", name, email, pw_hash, reg)

    def update_profile(self, kind: AccountKind, user_id: int, name: str, email: str) -> None:
        self.db.run(f"UPDATE dbo.{kind.table} SET Name = ?, Email = ? WHERE {kind.key} = ?", name, email, user_id)

    def password_hash(self, kind: AccountKind, user_id: int) -> str | None:
        row = self.db.one(f"SELECT PasswordHash FROM dbo.{kind.table} WHERE {kind.key} = ?", user_id)
        return row["password_hash"] if row else None

    def set_password(self, kind: AccountKind, user_id: int, pw_hash: str) -> None:
        self.db.run(f"UPDATE dbo.{kind.table} SET PasswordHash = ?, PasswordChangedAt = SYSUTCDATETIME() WHERE {kind.key} = ?", pw_hash, user_id)

    def demo_accounts(self) -> list[dict]:
        return self.db.all(
            "SELECT 'Admin' AS Role, Email FROM (SELECT TOP 1 Email FROM dbo.Admin ORDER BY AdminID) a "
            "UNION ALL SELECT 'Teacher', Email FROM (SELECT TOP 2 Email FROM dbo.Teacher WHERE IsActive = 1 ORDER BY TeacherID) t "
            "UNION ALL SELECT 'Student', Email FROM (SELECT TOP 2 Email FROM dbo.Student WHERE IsActive = 1 ORDER BY StudentID) s")


