from ..core.errors import AppError, not_found
from ..domain.accounts import CurrentUser
from ..repositories.attempts import AttemptRepository


class AttemptService:
    """Student exam-taking use-cases (FR-X1..X9, FR-R5..R7). The student id always comes from the session."""

    def __init__(self, attempts: AttemptRepository):
        self.attempts = attempts

    def catalogue(self, user: CurrentUser) -> list[dict]:
        self.attempts.finalize_expired(user.id)
        return self.attempts.catalogue(user.id)

    def history(self, user: CurrentUser) -> dict:
        self.attempts.finalize_expired(user.id)
        return {"summary": self.attempts.summary(user.id), "attempts": self.attempts.history(user.id)}

    def start(self, user: CurrentUser, exam_id: int) -> dict:
        row = self.attempts.start(user.id, exam_id)
        payload = self.payload(user, row["attempt_id"])
        payload["resumed"] = bool(row["resumed"])
        return payload

    def payload(self, user: CurrentUser, attempt_id: int) -> dict:
        self.attempts.finalize_expired(user.id)
        a = self.attempts.owned(attempt_id, user.id)
        if not a:                                    # also hides other students' attempts (FR-A5)
            raise not_found("Attempt")
        if a["status"] != "InProgress":
            return {"attempt_id": attempt_id, "status": a["status"], "finished": True}
        questions = self.attempts.questions(a["exam_id"])
        by_q: dict[int, list] = {}
        for o in self.attempts.options(a["exam_id"]):
            by_q.setdefault(o["question_id"], []).append({"option_id": o["option_id"], "text": o["option_text"]})
        for q in questions:
            q["options"] = by_q.get(q["question_id"], [])
        saved = self.attempts.saved_answers(attempt_id)
        return {"attempt_id": attempt_id, "exam_id": a["exam_id"], "title": a["title"], "status": a["status"],
                "total_marks": a["total_marks"], "started_at": a["started_at"], "deadline_at": a["deadline_at"],
                "server_time": a["server_time"], "remaining_seconds": max(a["remaining_seconds"], 0),
                "questions": questions, "finished": False,
                "answers": {str(s["question_id"]): s["option_id"] for s in saved if s["option_id"] is not None}}

    def save_answer(self, user: CurrentUser, attempt_id: int, question_id: int, option_id: int | None) -> None:
        self.attempts.save_answer(attempt_id, user.id, question_id, option_id)

    def submit(self, user: CurrentUser, attempt_id: int) -> dict:
        return self.attempts.submit(attempt_id, user.id)

    def result(self, user: CurrentUser, attempt_id: int) -> dict:
        self.attempts.finalize_expired(user.id)
        r = self.attempts.result(attempt_id, user.id)
        if not r:
            owned = self.attempts.owned(attempt_id, user.id)
            if owned and owned["status"] == "InProgress":
                raise AppError(409, "This attempt is still in progress.")
            raise not_found("Result")
        info = self.attempts.release_info(r["exam_id"])
        policy = info["result_release"]
        allowed = policy == "Immediate" or (policy == "AfterClose" and info["now"] >= info["end_time"])
        out = {**r, "result_release": policy, "review_available": allowed, "review": None,
               "rank": self.attempts.rank(r["exam_id"], user.id),
               "review_message": None if allowed else (
                   "Answer review opens after the exam window closes." if policy == "AfterClose"
                   else "Your teacher has chosen to release scores only for this exam.")}
        if allowed:
            out["review"] = self._review(attempt_id, r["exam_id"])
        return out

    def _review(self, attempt_id: int, exam_id: int) -> list[dict]:
        rows = self.attempts.review(attempt_id, exam_id)
        by_q: dict[int, list] = {}
        for o in self.attempts.options(exam_id):
            by_q.setdefault(o["question_id"], []).append({"option_id": o["option_id"], "text": o["option_text"]})
        for q in rows:
            q["options"] = by_q.get(q["question_id"], [])
            q["marks_awarded"] = q["marks"] if q["is_correct"] else 0
        return rows
