from ..core.errors import forbidden
from ..domain.accounts import CurrentUser
from ..repositories.attempts import AttemptRepository
from ..repositories.reports import ReportRepository


class ReportService:
    """Leaderboard (derived view) and live-change counters."""

    TIE_POLICY = ("Standard competition ranking (RANK): equal scores share a rank and the next rank is skipped "
                  "(1, 2, 2, 4). Only each student's best final attempt per exam counts; within a tie the earlier "
                  "submission is listed first. Ranks are computed at query time and never stored.")

    def __init__(self, reports: ReportRepository, attempts: AttemptRepository):
        self.reports, self.attempts = reports, attempts

    def leaderboard(self, user: CurrentUser, exam_id: int | None, subject_id: int | None, limit: int) -> dict:
        self.attempts.finalize_expired()                       # FR-D8: grade overdue attempts before ranking
        if user.role == "Teacher":                             # subject scoping applies here too (FR-R8)
            if subject_id not in (None, user.subject_id):
                raise forbidden("You can only view the leaderboard of your own subject.")
            subject_id = user.subject_id
        rows = self.reports.leaderboard(exam_id, subject_id, limit)
        for r in rows:
            r["is_me"] = user.role == "Student" and r["student_id"] == user.id
            if user.role == "Student":                         # students see names and scores only (FR-A5)
                r["registration_number"] = None
                if not r["is_me"]:
                    r.pop("student_id", None)
        return {"tie_policy": self.TIE_POLICY, "rows": rows}

    def filters(self, user: CurrentUser) -> dict:
        sub = user.subject_id if user.role == "Teacher" else None
        return {"exams": self.reports.leaderboard_exams(sub), "subjects": self.reports.subjects(sub)}

    def live_versions(self) -> dict:
        return self.reports.live_versions()

    def latest_attempts(self) -> list[dict]:
        self.attempts.finalize_expired()
        return self.reports.latest_attempts(100)
