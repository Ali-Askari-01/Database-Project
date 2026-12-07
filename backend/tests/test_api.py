"""End-to-end API tests against the REAL SQL Server database (run database\\run_all.ps1 first).
Each test creates its own throw-away student so the suite can be re-run without resetting the DB.
Run:  backend\\.venv\\Scripts\\python -m pytest backend/tests -q
"""
import datetime as dt
import uuid

import pytest
from fastapi.testclient import TestClient

from app.core.container import app_context
from app.main import app

client = TestClient(app)
PW = "Password@123"


def login(email, role=None):
    r = client.post("/api/auth/login", json={"email": email, "password": PW, "role": role})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}


@pytest.fixture(scope="module")
def admin(): return login("admin@oems.edu", "Admin")
@pytest.fixture(scope="module")
def teacher(): return login("codd@oems.edu", "Teacher")        # Database Systems
@pytest.fixture(scope="module")
def teacher2(): return login("ada@oems.edu", "Teacher")        # Programming Fundamentals


@pytest.fixture
def student(admin):
    tag = uuid.uuid4().hex[:8]
    email = f"t{tag}@student.oems.edu"
    r = client.post("/api/admin/students", headers=admin, json={"name": "Test " + tag, "email": email,
                                                                "password": PW, "registration_number": "T" + tag})
    assert r.status_code == 201, r.text
    r = client.post("/api/auth/login", json={"email": email, "password": PW, "role": "Student"})
    assert r.status_code == 200, r.text
    return {"Authorization": "Bearer " + r.json()["access_token"]}, r.json()["user"]


# ---------------------------------------------------------------- auth
def test_health():
    assert client.get("/api/health").json()["database"] == "OEMS_DB"


def test_passwords_are_hashed_in_db():
    db = app_context().database.open()
    hashes = [r["password_hash"] for r in db.all("SELECT PasswordHash FROM dbo.Student UNION ALL SELECT PasswordHash FROM dbo.Teacher "
                                                 "UNION ALL SELECT PasswordHash FROM dbo.Admin")]
    db.close()
    assert hashes and all(h.startswith("$2") and len(h) == 60 for h in hashes)      # FR-A3


def test_login_failures_and_missing_token():
    assert client.post("/api/auth/login", json={"email": "codd@oems.edu", "password": "wrong-pass", "role": "Teacher"}).status_code == 401
    assert client.get("/api/auth/me").status_code == 401
    assert client.get("/api/teacher/dashboard", headers={"Authorization": "Bearer garbage"}).status_code == 401


def test_duplicate_student_rejected(student, admin):
    _, user = student
    r = client.post("/api/admin/students", headers=admin, json={"name": "Dup", "email": user["email"], "password": PW, "registration_number": "X" + uuid.uuid4().hex[:6]})
    assert r.status_code == 409


def test_self_registration_is_gone(student, teacher):
    body = {"name": "Self", "email": "self@x.com", "password": PW, "registration_number": "S1"}
    assert client.post("/api/auth/register", json=body).status_code in (404, 405)
    assert client.post("/api/admin/students", json=body).status_code == 401           # anonymous
    assert client.post("/api/admin/students", headers=student[0], json=body).status_code == 403
    assert client.post("/api/admin/students", headers=teacher, json=body).status_code == 403


# ---------------------------------------------------------------- RBAC (FR-A6)
def test_role_matrix(admin, teacher, student):
    s, _ = student
    assert client.get("/api/admin/summary", headers=admin).status_code == 200
    assert client.get("/api/admin/summary", headers=teacher).status_code == 403
    assert client.get("/api/admin/summary", headers=s).status_code == 403
    assert client.get("/api/teacher/dashboard", headers=s).status_code == 403
    assert client.get("/api/teacher/dashboard", headers=admin).status_code == 403
    assert client.get("/api/student/exams", headers=teacher).status_code == 403


def test_teacher_subject_scoping(teacher, teacher2):
    assert client.get("/api/teacher/exams/1", headers=teacher).status_code == 200
    assert client.get("/api/teacher/exams/1", headers=teacher2).status_code == 404           # other subject's exam
    assert client.get("/api/teacher/exams/1/results", headers=teacher2).status_code == 404
    subjects = {q["question_id"] for q in client.get("/api/teacher/questions", headers=teacher2).json()}
    assert subjects and subjects.isdisjoint(range(1, 11))                                     # Q1-10 belong to Database Systems
    r = client.put("/api/teacher/questions/1", headers=teacher2, json={"text": "hijack", "difficulty": "Easy",
        "options": [{"text": "a", "isCorrect": True}, {"text": "b", "isCorrect": False}]})
    assert r.status_code in (403, 409)
    assert client.get("/api/leaderboard", headers=teacher2, params={"subject_id": 1}).status_code == 403


# ---------------------------------------------------------------- full student journey
def test_full_attempt_flow(student, teacher):
    s, user = student
    exams = client.get("/api/student/exams", headers=s).json()
    open_exam = next(e for e in exams if e["exam_id"] == 2)
    assert open_exam["state"] == "open"

    att = client.post("/api/student/exams/2/start", headers=s).json()
    assert att["remaining_seconds"] > 0 and len(att["questions"]) == 5
    assert "is_correct" not in str(att)                                         # answer key never reaches the browser
    # resume returns the same attempt
    assert client.post("/api/student/exams/2/start", headers=s).json()["attempt_id"] == att["attempt_id"]

    # answer with the first option of every question; option of another question must be refused
    foreign = att["questions"][1]["options"][0]["option_id"]
    bad = client.put(f"/api/student/attempts/{att['attempt_id']}/answers", headers=s,
                     json={"question_id": att["questions"][0]["question_id"], "option_id": foreign})
    assert bad.status_code == 400
    for q in att["questions"]:
        ok = client.put(f"/api/student/attempts/{att['attempt_id']}/answers", headers=s,
                        json={"question_id": q["question_id"], "option_id": q["options"][0]["option_id"]})
        assert ok.status_code == 200

    res = client.post(f"/api/student/attempts/{att['attempt_id']}/submit", headers=s)
    assert res.status_code == 200 and res.json()["status"] == "Submitted"
    assert client.post(f"/api/student/attempts/{att['attempt_id']}/submit", headers=s).status_code == 409   # FR-X7
    late = client.put(f"/api/student/attempts/{att['attempt_id']}/answers", headers=s,
                      json={"question_id": att["questions"][0]["question_id"], "option_id": None})
    assert late.status_code == 409

    detail = client.get(f"/api/student/attempts/{att['attempt_id']}/result", headers=s).json()
    assert detail["review_available"] and len(detail["review"]) == 5
    hist = client.get("/api/student/history", headers=s).json()
    assert any(a["attempt_id"] == att["attempt_id"] for a in hist["attempts"])

    lb = client.get("/api/leaderboard", headers=s, params={"exam_id": 2}).json()["rows"]
    mine = [r for r in lb if r["is_me"]]
    assert len(mine) == 1 and mine[0]["score"] == detail["score"] and mine[0]["rank"] >= 1
    assert all(r["registration_number"] is None for r in lb)                    # privacy for students


def test_other_students_data_is_private(student):
    s, _ = student
    # attempt 1 belongs to a seeded student
    assert client.get("/api/student/attempts/1", headers=s).status_code == 404
    assert client.get("/api/student/attempts/1/result", headers=s).status_code == 404
    assert client.post("/api/student/attempts/1/submit", headers=s).status_code in (403, 404)


def test_result_release_policy_scoreonly(student, teacher2):
    s, _ = student
    def set_policy(p):
        e = client.get("/api/teacher/exams/4", headers=teacher2).json()
        body = {k: e[k] for k in ("title", "start_time", "end_time", "duration_minutes", "total_marks", "max_attempts")}
        assert client.put("/api/teacher/exams/4", headers=teacher2, json={**body, "result_release": p}).status_code == 200
    set_policy("ScoreOnly")
    try:
        att = client.post("/api/student/exams/4/start", headers=s).json()
        client.post(f"/api/student/attempts/{att['attempt_id']}/submit", headers=s)
        r = client.get(f"/api/student/attempts/{att['attempt_id']}/result", headers=s).json()
        assert r["review_available"] is False and r["review"] is None and r["score"] == 0
    finally:
        set_policy("Immediate")
    r = client.get(f"/api/student/attempts/{att['attempt_id']}/result", headers=s).json()
    assert r["review_available"] is True and len(r["review"]) == 6

def test_cannot_start_unavailable_exam(student):
    s, _ = student
    assert client.post("/api/student/exams/3/start", headers=s).status_code == 409    # not started yet
    assert client.post("/api/student/exams/1/start", headers=s).status_code == 409    # window closed
    assert client.post("/api/student/exams/5/start", headers=s).status_code == 409    # draft


def test_timeout_auto_submit(student):
    s, _ = student
    att = client.post("/api/student/exams/2/start", headers=s).json()
    q = att["questions"][0]
    client.put(f"/api/student/attempts/{att['attempt_id']}/answers", headers=s,
               json={"question_id": q["question_id"], "option_id": q["options"][0]["option_id"]})
    db = app_context().database.open()
    db.run("UPDATE dbo.ExamAttempt SET StartedAt = DATEADD(MINUTE,-30,SYSUTCDATETIME()), "
           "DeadlineAt = DATEADD(MINUTE,-10,SYSUTCDATETIME()) WHERE AttemptID = ?", att["attempt_id"])
    db.close()
    again = client.get(f"/api/student/attempts/{att['attempt_id']}", headers=s).json()
    assert again["finished"] and again["status"] == "TimedOut"                          # FR-X9
    late = client.put(f"/api/student/attempts/{att['attempt_id']}/answers", headers=s,
                      json={"question_id": q["question_id"], "option_id": None})
    assert late.status_code == 409


# ---------------------------------------------------------------- teacher authoring
def _future(days, hours=0):
    return (dt.datetime.now(dt.timezone.utc) + dt.timedelta(days=days, hours=hours)).isoformat()


def test_teacher_builds_and_publishes_exam(teacher):
    # question needs exactly one correct option
    bad = client.post("/api/teacher/questions", headers=teacher, json={"text": "Two correct?", "difficulty": "Easy",
        "options": [{"text": "a", "isCorrect": True}, {"text": "b", "isCorrect": True}]})
    assert bad.status_code == 400
    ids = []
    for i in range(2):
        r = client.post("/api/teacher/questions", headers=teacher, json={"text": f"Auto test question {uuid.uuid4().hex[:6]}", "difficulty": "Medium",
            "options": [{"text": "yes", "isCorrect": True}, {"text": "no", "isCorrect": False}]})
        assert r.status_code == 201
        ids.append(r.json()["question_id"])
    ex = client.post("/api/teacher/exams", headers=teacher, json={"title": "API test exam " + uuid.uuid4().hex[:5],
        "start_time": _future(1), "end_time": _future(2), "duration_minutes": 30, "total_marks": 10})
    assert ex.status_code == 201, ex.text
    eid = ex.json()["exam_id"]
    r = client.put(f"/api/teacher/exams/{eid}/questions", headers=teacher,
                   json={"items": [{"question_id": ids[0], "marks": 3}, {"question_id": ids[1], "marks": 3}]})
    assert r.status_code == 200
    assert client.post(f"/api/teacher/exams/{eid}/publish", headers=teacher).status_code == 409        # 6 != 10 (FR-E5)
    client.put(f"/api/teacher/exams/{eid}/questions", headers=teacher,
               json={"items": [{"question_id": ids[0], "marks": 5}, {"question_id": ids[1], "marks": 5}]})
    assert client.post(f"/api/teacher/exams/{eid}/publish", headers=teacher).status_code == 200
    # a Programming question cannot be placed in this Database exam
    other = client.put(f"/api/teacher/exams/{eid}/questions", headers=teacher, json={"items": [{"question_id": 11, "marks": 10}]})
    assert other.status_code == 400
    assert client.post(f"/api/teacher/exams/{eid}/unpublish", headers=teacher).status_code == 200
    assert client.delete(f"/api/teacher/exams/{eid}", headers=teacher).status_code == 200
    for q in ids:
        assert client.delete(f"/api/teacher/questions/{q}", headers=teacher).json()["result"] == "deleted"


def test_invalid_exam_window_rejected(teacher):
    r = client.post("/api/teacher/exams", headers=teacher, json={"title": "Bad window", "start_time": _future(2), "end_time": _future(1),
                                                                 "duration_minutes": 30, "total_marks": 10})
    assert r.status_code == 400


# ---------------------------------------------------------------- admin
def test_admin_crud_and_referential_integrity(admin):
    code = "T" + uuid.uuid4().hex[:5].upper()
    sub = client.post("/api/admin/subjects", headers=admin, json={"code": code, "name": "Temp " + code})
    assert sub.status_code == 201
    sid = sub.json()["subject_id"]
    assert client.post("/api/admin/subjects", headers=admin, json={"code": code, "name": "Other " + code}).status_code == 409
    t = client.post("/api/admin/teachers", headers=admin, json={"name": "Temp Teacher", "email": f"{code.lower()}@oems.edu", "subject_id": sid, "password": PW})
    assert t.status_code == 201
    assert client.delete(f"/api/admin/subjects/{sid}", headers=admin).status_code == 409        # FK: teacher still references it
    assert client.delete(f"/api/admin/teachers/{t.json()['teacher_id']}", headers=admin).json()["result"] == "deleted"
    assert client.delete(f"/api/admin/subjects/{sid}", headers=admin).status_code == 200
    s = client.get("/api/admin/summary", headers=admin).json()
    assert s["totals"]["subjects"] >= 3 and s["subjects"]



# ---------------------------------------------------------------- hardening (round 2)
def test_weak_password_rejected(admin):
    r = client.post("/api/admin/students", headers=admin, json={"name": "Weak", "email": f"w{uuid.uuid4().hex[:6]}@x.com",
                                                "password": "12345678", "registration_number": "W" + uuid.uuid4().hex[:6]})
    assert r.status_code == 422


def test_old_token_dies_after_password_change(student):
    import time
    s, user = student
    time.sleep(1.1)                                   # token timestamps have 1 s resolution
    r = client.post("/api/auth/change-password", headers=s, json={"current_password": PW, "new_password": "NewPass-456"})
    assert r.status_code == 200
    assert client.get("/api/auth/me", headers=s).status_code == 401


def test_security_headers_present():
    r = client.get("/")
    assert r.headers["x-frame-options"] == "DENY" and "script-src 'self'" in r.headers["content-security-policy"]
    assert client.get("/api/health").headers["cache-control"] == "no-store"


def test_live_version_counters_move_when_data_changes(admin):
    before = client.get("/api/live/version", headers=admin).json()
    code = "L" + uuid.uuid4().hex[:5].upper()
    sid = client.post("/api/admin/subjects", headers=admin, json={"code": code, "name": "Live " + code}).json()["subject_id"]
    after = client.get("/api/live/version", headers=admin).json()
    assert after["catalog"] > before["catalog"] and after["exams"] == before["exams"]
    client.delete(f"/api/admin/subjects/{sid}", headers=admin)
    assert client.get("/api/live/version").status_code == 401


def test_demo_accounts_only_in_dev():
    d = client.get("/api/auth/demo-accounts").json()
    assert d["enabled"] and d["accounts"] and "password" in d

