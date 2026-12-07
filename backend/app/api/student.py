from fastapi import APIRouter, Depends

from ..core.container import Container
from ..domain.accounts import CurrentUser
from .deps import get_container, require_role
from .schemas import AnswerIn

router = APIRouter(prefix="/api/student", tags=["student"])
student_only = require_role("Student")


@router.get("/exams")
def list_exams(user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.catalogue(user)


@router.get("/history")
def history(user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.history(user)


@router.post("/exams/{exam_id}/start")
def start_exam(exam_id: int, user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.start(user, exam_id)


@router.get("/attempts/{attempt_id}")
def get_attempt(attempt_id: int, user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.payload(user, attempt_id)


@router.put("/attempts/{attempt_id}/answers")
def save_answer(attempt_id: int, body: AnswerIn, user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    c.attempt_service.save_answer(user, attempt_id, body.question_id, body.option_id)
    return {"saved": True}


@router.post("/attempts/{attempt_id}/submit")
def submit(attempt_id: int, user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.submit(user, attempt_id)


@router.get("/attempts/{attempt_id}/result")
def result(attempt_id: int, user: CurrentUser = Depends(student_only), c: Container = Depends(get_container)):
    return c.attempt_service.result(user, attempt_id)
