from ..core.errors import bad_request
from ..core.security import PasswordHasher
from ..repositories.directory import StudentRepository, SubjectRepository, TeacherRepository
from ..repositories.exams import ExamRepository
from ..repositories.reports import ReportRepository
from ..repositories.users import UserRepository


class AdminService:
    """System administration (FR-C1, FR-C2, FR-D1)."""

    def __init__(self, subjects: SubjectRepository, teachers: TeacherRepository, students: StudentRepository,
                 exams: ExamRepository, reports: ReportRepository, hasher: PasswordHasher, users: UserRepository):
        self.subjects, self.teachers, self.students = subjects, teachers, students
        self.exams, self.reports, self.hasher, self.users = exams, reports, hasher, users

    def summary(self) -> dict:
        return {"totals": self.reports.admin_totals(), "subjects": self.subjects.overview(),
                "recent_exams": self.reports.recent_exams()}

    def create_teacher(self, body, admin_id: int) -> dict:
        if not body.password:
            raise bad_request("A password is required for a new teacher.")
        return self.teachers.create(body.name.strip(), body.email.lower(), self.hasher.hash(body.password),
                                    body.subject_id, body.is_active, admin_id)

    def update_teacher(self, teacher_id: int, body) -> None:
        self.teachers.update(teacher_id, body.name.strip(), body.email.lower(), body.subject_id, body.is_active,
                             self.hasher.hash(body.password) if body.password else None)

    def create_student(self, body) -> dict:
        return self.users.create_student(body.name.strip(), body.email.lower(), self.hasher.hash(body.password),
                                         body.registration_number.strip())

    def update_student(self, student_id: int, body) -> None:
        self.students.update(student_id, body.is_active, self.hasher.hash(body.new_password) if body.new_password else None)
