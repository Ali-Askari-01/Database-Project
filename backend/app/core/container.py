"""Composition root (Factory + Dependency Injection).
`AppContext` holds process-wide singletons; `Container` builds repositories and services for one request."""
from functools import cached_property, lru_cache

from ..repositories.attempts import AttemptRepository
from ..repositories.directory import StudentRepository, SubjectRepository, TeacherRepository
from ..repositories.exams import ExamRepository
from ..repositories.questions import QuestionRepository
from ..repositories.reports import ReportRepository
from ..repositories.users import UserRepository
from ..services.admin import AdminService
from ..services.attempts import AttemptService
from ..services.auth import AuthService
from ..services.reporting import ReportService
from ..services.teaching import ExamService, QuestionService
from .config import Settings, get_settings
from .database import Db, Database
from .security import LoginThrottle, PasswordHasher, TokenService


class AppContext:
    def __init__(self, settings: Settings):
        self.settings = settings
        self.database = Database(settings)
        self.hasher = PasswordHasher()
        self.tokens = TokenService(settings)
        self.throttle = LoginThrottle(settings.login_max_failures, settings.login_window_seconds)
        self.register_throttle = LoginThrottle(settings.register_max_per_hour, 3600)


@lru_cache
def app_context() -> AppContext:
    return AppContext(get_settings())


class Container:
    def __init__(self, ctx: AppContext, db: Db):
        self.ctx, self.db = ctx, db

    # repositories
    @cached_property
    def users(self): return UserRepository(self.db)
    @cached_property
    def subjects(self): return SubjectRepository(self.db)
    @cached_property
    def teachers(self): return TeacherRepository(self.db)
    @cached_property
    def students(self): return StudentRepository(self.db)
    @cached_property
    def questions_repo(self): return QuestionRepository(self.db)
    @cached_property
    def exams_repo(self): return ExamRepository(self.db)
    @cached_property
    def attempts_repo(self): return AttemptRepository(self.db)
    @cached_property
    def reports_repo(self): return ReportRepository(self.db)

    # services
    @cached_property
    def auth(self) -> AuthService:
        c = self.ctx
        return AuthService(self.users, c.hasher, c.tokens, c.throttle, c.register_throttle, c.settings)

    @cached_property
    def admin(self) -> AdminService:
        return AdminService(self.subjects, self.teachers, self.students, self.exams_repo, self.reports_repo, self.ctx.hasher)

    @cached_property
    def question_service(self) -> QuestionService: return QuestionService(self.questions_repo)
    @cached_property
    def exam_service(self) -> ExamService: return ExamService(self.exams_repo, self.questions_repo, self.reports_repo)
    @cached_property
    def attempt_service(self) -> AttemptService: return AttemptService(self.attempts_repo)
    @cached_property
    def report_service(self) -> ReportService: return ReportService(self.reports_repo, self.attempts_repo)

