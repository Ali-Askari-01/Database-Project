from fastapi import APIRouter, Depends

from ..core.container import Container
from ..domain.accounts import CurrentUser
from .deps import get_container, require_role
from .schemas import StudentAdminIn, StudentCreateIn, SubjectIn, TeacherIn

router = APIRouter(prefix="/api/admin", tags=["admin"])
admin_only = require_role("Admin")


@router.get("/summary")
def summary(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    c.attempts_repo.finalize_expired()
    return c.admin.summary()


@router.get("/subjects")
def list_subjects(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.subjects.list()


@router.post("/subjects", status_code=201)
def create_subject(body: SubjectIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.subjects.create(body.code.strip().upper(), body.name.strip(), user.id)


@router.put("/subjects/{subject_id}")
def update_subject(subject_id: int, body: SubjectIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    c.subjects.update(subject_id, body.code.strip().upper(), body.name.strip())
    return {"ok": True}


@router.delete("/subjects/{subject_id}")
def delete_subject(subject_id: int, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    c.subjects.delete(subject_id)
    return {"ok": True}


@router.get("/teachers")
def list_teachers(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.teachers.list()


@router.post("/teachers", status_code=201)
def create_teacher(body: TeacherIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.admin.create_teacher(body, user.id)


@router.put("/teachers/{teacher_id}")
def update_teacher(teacher_id: int, body: TeacherIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    c.admin.update_teacher(teacher_id, body)
    return {"ok": True}


@router.delete("/teachers/{teacher_id}")
def delete_teacher(teacher_id: int, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return {"result": c.teachers.remove(teacher_id)}


@router.get("/students")
def list_students(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.students.list()


@router.post("/students", status_code=201)
def create_student(body: StudentCreateIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.admin.create_student(body)


@router.put("/students/{student_id}")
def update_student(student_id: int, body: StudentAdminIn, user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    c.admin.update_student(student_id, body)
    return {"ok": True}


@router.get("/exams")
def all_exams(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.exams_repo.stats()


@router.get("/attempts")
def recent_attempts(user: CurrentUser = Depends(admin_only), c: Container = Depends(get_container)):
    return c.report_service.latest_attempts()
