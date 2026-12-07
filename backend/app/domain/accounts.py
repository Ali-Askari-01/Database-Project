"""Strategy pattern: each account type knows its table, key and how it is shown to the client.
Adding a role means adding one class here, not editing if/else chains."""
from abc import ABC, abstractmethod
from dataclasses import dataclass


@dataclass
class CurrentUser:
    id: int
    role: str
    name: str
    email: str
    subject_id: int | None = None      # teachers only, always read from the database


class AccountKind(ABC):
    role: str
    table: str
    key: str
    extra_select = ""                  # extra columns for login/profile lookups
    extra_join = ""

    def lookup_sql(self, where: str) -> str:
        """SQL returning id, Name, Email, PasswordHash, IsActive (+ extras) for one account."""
        active = "t.IsActive" if self.has_active else "CAST(1 AS BIT) AS IsActive"
        return (f"SELECT t.{self.key} AS id, t.Name, t.Email, t.PasswordHash, t.PasswordChangedAt, {active}{self.extra_select} "
                f"FROM dbo.{self.table} t {self.extra_join} WHERE {where}")

    has_active = True

    def public(self, row: dict) -> dict:
        return {"id": row["id"], "name": row["name"], "email": row["email"], "role": self.role}


class StudentKind(AccountKind):
    role, table, key = "Student", "Student", "StudentID"
    extra_select = ", t.RegistrationNumber"

    def public(self, row: dict) -> dict:
        return {**super().public(row), "registration_number": row["registration_number"]}


class TeacherKind(AccountKind):
    role, table, key = "Teacher", "Teacher", "TeacherID"
    extra_select = ", t.SubjectID, s.SubjectName"
    extra_join = "JOIN dbo.Subject s ON s.SubjectID = t.SubjectID"

    def public(self, row: dict) -> dict:
        return {**super().public(row), "subject_id": row["subject_id"], "subject_name": row["subject_name"]}


class AdminKind(AccountKind):
    role, table, key = "Admin", "Admin", "AdminID"
    has_active = False


KINDS: dict[str, AccountKind] = {k.role: k for k in (StudentKind(), TeacherKind(), AdminKind())}
LOGIN_ORDER = ("Student", "Teacher", "Admin")

