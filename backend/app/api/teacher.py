from fastapi import APIRouter, Depends

from ..core.container import Container
from ..domain.accounts import CurrentUser
from .deps import get_container, require_role
from .schemas import ExamIn, ExamQuestionsIn, QuestionIn

router = APIRouter(prefix="/api/teacher", tags=["teacher"])
teacher_only = require_role("Teacher")


@router.get("/dashboard")
def dashboard(user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.attempts_repo.finalize_expired()
    return c.exam_service.dashboard(user)


# ---- question bank (FR-C3..C7)
@router.get("/questions")
def list_questions(search: str = "", difficulty: str = "", include_retired: bool = False,
                   user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return c.question_service.list(user, search, difficulty, include_retired)


@router.post("/questions", status_code=201)
def create_question(body: QuestionIn, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return {"question_id": c.question_service.save(user, None, body)}


@router.get("/questions/{question_id}")
def get_question(question_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return c.question_service.get(user, question_id)


@router.put("/questions/{question_id}")
def update_question(question_id: int, body: QuestionIn, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return {"question_id": c.question_service.save(user, question_id, body)}


@router.delete("/questions/{question_id}")
def delete_question(question_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return {"result": c.question_service.delete(user, question_id)}


# ---- exams (FR-E1..E6)
@router.get("/exams")
def list_exams(user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return c.exams_repo.stats(user.subject_id)


@router.post("/exams", status_code=201)
def create_exam(body: ExamIn, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return {"exam_id": c.exam_service.create(user, body)}


@router.get("/exams/{exam_id}")
def get_exam(exam_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return c.exam_service.detail(user, exam_id)


@router.put("/exams/{exam_id}")
def update_exam(exam_id: int, body: ExamIn, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.exam_service.update(user, exam_id, body)
    return {"ok": True}


@router.delete("/exams/{exam_id}")
def delete_exam(exam_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.exam_service.delete(user, exam_id)
    return {"ok": True}


@router.put("/exams/{exam_id}/questions")
def set_exam_questions(exam_id: int, body: ExamQuestionsIn, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    return c.exam_service.set_questions(user, exam_id, body.items)


@router.post("/exams/{exam_id}/publish")
def publish(exam_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.exam_service.set_published(user, exam_id, True)
    return {"status": "Published"}


@router.post("/exams/{exam_id}/unpublish")
def unpublish(exam_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.exam_service.set_published(user, exam_id, False)
    return {"status": "Draft"}


@router.get("/exams/{exam_id}/results")
def exam_results(exam_id: int, user: CurrentUser = Depends(teacher_only), c: Container = Depends(get_container)):
    c.attempts_repo.finalize_expired()
    return c.exam_service.results(user, exam_id)
