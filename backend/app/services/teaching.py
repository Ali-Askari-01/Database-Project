from __future__ import annotations
"""Teacher use-cases. Every method receives the teacher and scopes to THEIR subject (FR-E1, FR-R8)."""
from ..core.errors import not_found
from ..domain.accounts import CurrentUser
from ..repositories.exams import ExamRepository
from ..repositories.questions import QuestionRepository
from ..repositories.reports import ReportRepository


class QuestionService:
    def __init__(self, questions: QuestionRepository):
        self.questions = questions

    def list(self, user: CurrentUser, search: str, difficulty: str, include_retired: bool) -> list[dict]:
        rows = self.questions.list(user.subject_id, search, difficulty, include_retired)
        opts = self.questions.options_for([r["question_id"] for r in rows])
        for r in rows:
            r["options"] = opts.get(r["question_id"], [])
        return rows

    def get(self, user: CurrentUser, question_id: int) -> dict:
        q = self.questions.get(question_id, user.subject_id)
        if not q:
            raise not_found("Question")
        q["options"] = self.questions.options_for([question_id]).get(question_id, [])
        return q

    def save(self, user: CurrentUser, question_id: int | None, body) -> int:
        options = [{"text": o.text, "isCorrect": o.is_correct} for o in body.options]
        return self.questions.save(question_id, user.id, body.text.strip(), body.difficulty, options)

    def delete(self, user: CurrentUser, question_id: int) -> str:
        return self.questions.delete(question_id, user.id)


class ExamService:
    def __init__(self, exams: ExamRepository, questions: QuestionRepository, reports: ReportRepository):
        self.exams, self.questions, self.reports = exams, questions, reports

    def _own(self, user: CurrentUser, exam_id: int) -> dict:
        exam = self.exams.get(exam_id, user.subject_id)
        if not exam:                       # same answer for "missing" and "someone else's": no information leak
            raise not_found("Exam")
        return exam

    def dashboard(self, user: CurrentUser) -> dict:
        sid = user.subject_id
        return {"subject": self.reports.subject(sid), "totals": self.reports.teacher_totals(sid),
                "exams": self.exams.stats(sid), "recent_results": self.reports.latest_attempts(8, sid),
                "pass_percentage": self.reports.pass_percentage()}

    def detail(self, user: CurrentUser, exam_id: int) -> dict:
        exam = self._own(user, exam_id)
        qs = self.exams.questions(exam_id)
        opts = self.questions.options_for([q["question_id"] for q in qs])
        for q in qs:
            q["options"] = opts.get(q["question_id"], [])
        exam.update(questions=qs, marks_sum=sum(q["marks"] for q in qs), has_attempts=self.exams.has_attempts(exam_id))
        return exam

    def create(self, user: CurrentUser, body) -> int:
        return self.exams.create(user.id, user.subject_id, body)     # subject comes from the teacher, never the client

    def update(self, user: CurrentUser, exam_id: int, body) -> None:
        self._own(user, exam_id)
        self.exams.update(exam_id, body)

    def delete(self, user: CurrentUser, exam_id: int) -> None:
        self._own(user, exam_id)
        self.exams.delete(exam_id)

    def set_questions(self, user: CurrentUser, exam_id: int, items) -> dict:
        self._own(user, exam_id)
        return self.exams.set_questions(exam_id, user.id, [{"questionId": i.question_id, "marks": i.marks} for i in items])

    def set_published(self, user: CurrentUser, exam_id: int, publish: bool) -> None:
        self._own(user, exam_id)
        self.exams.set_published(exam_id, user.id, publish)

    def results(self, user: CurrentUser, exam_id: int) -> dict:
        self._own(user, exam_id)
        return {"stats": self.exams.stats_one(exam_id), "attempts": self.exams.attempts_of(exam_id),
                "questions": self.exams.question_analysis(exam_id), "pass_percentage": self.reports.pass_percentage()}

