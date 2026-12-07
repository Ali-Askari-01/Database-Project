# OEMS - Technical Requirements Document (TRD)

## 1. Architecture
```
 Browser (HTML/CSS/JS)                FastAPI (Python 3.13)                 SQL Server 2022
 ┌────────────────────┐   JSON/HTTPS  ┌──────────────────────────┐  ODBC 18  ┌───────────────────────┐
 │ frontend/*.html    │ ───────────►  │ routers: auth, admin,    │ ────────► │ OEMS_DB               │
 │ js/app.js (fetch,  │  Bearer JWT   │ teacher, student,        │ pyodbc    │  tables + constraints │
 │ session, shell)    │ ◄───────────  │ leaderboard              │ param SQL │  triggers, views,     │
 └────────────────────┘               │ deps.py  → RBAC          │           │  stored procedures    │
        ▲   served by                 │ db.py    → connection,   │           │  role oems_app_role   │
        └─────────────────────────────│          error mapping   │           └───────────────────────┘
          StaticFiles (same origin)   └──────────────────────────┘
```
**Principle: the database is the source of truth and the last line of defence.** The API validates for friendly messages, but every rule that protects data is also enforced in SQL Server, so a bug in the API or a direct SQL session cannot corrupt exam data.

| Layer | Responsibility | Does NOT do |
|---|---|---|
| Frontend | Rendering, input checks for fast feedback, timer display, autosave calls | Grading, access decisions, trusting its own clock |
| FastAPI | Authentication, authorisation (role + ownership + subject), request validation, translating DB errors to HTTP | Business arithmetic such as scoring or ranking |
| SQL Server | Integrity (keys, constraints, triggers), transactions, grading, ranking, aggregation | Session handling, password hashing |

## 2. Technology choices
| Concern | Choice | Reason |
|---|---|---|
| Frontend | Plain HTML, CSS, JavaScript (no build, no CDN) | Course requirement; works offline in the lab |
| Backend | FastAPI + Uvicorn | Typed validation (Pydantic), automatic OpenAPI at `/docs` |
| DB driver | `pyodbc` with ODBC Driver 18 | Official Microsoft driver; parameterised queries, stored-procedure calls |
| Database | SQL Server 2022 Express | Required by the course; supports filtered indexes, window functions, `OPENJSON`, `THROW` |
| Password hashing | `bcrypt`, cost 12 | Slow salted hash (FR-A3) |
| Tokens | JWT HS256 (`PyJWT`), 120 min | Stateless sessions carrying the role |
| Tests | `pytest` + `TestClient`, SQL test script | Runs against the real database |
| Access style | Hand-written parameterised T-SQL, no ORM | Keeps the SQL visible for the database course |

## 3. Request lifecycle (example: student submits)
1. Browser `POST /api/student/attempts/9/submit` with `Authorization: Bearer <jwt>`.
2. `deps.current_user` decodes the token, then re-reads the account from the database (so disabled users are rejected immediately).
3. `require_role("Student")` allows the call.
4. Router runs `EXEC dbo.sp_SubmitAttempt @AttemptID, @StudentID` where `@StudentID` is the authenticated id, **never a value from the body**.
5. Procedure checks ownership and status, decides `Submitted` or `TimedOut`, then calls `sp_FinalizeAttempt` which, inside one transaction, inserts rows for unanswered questions, marks each answer, sums marks, and sets `Score`, `Status`, `SubmittedAt`.
6. Any `THROW 5xxxx, 'OEMS:409|message'` becomes `HTTP 409 {"detail": "message"}` in `db.translate_db_error`.

## 4. Security design
| Threat | Control |
|---|---|
| Stolen database dump | Only bcrypt hashes stored |
| SQL injection | Every statement uses `?` parameters; the only interpolated text is a list of `?` placeholders |
| Privilege escalation | Role checked on every router; teacher subject is read from the database for each request, never from the token or body |
| Reading other students' attempts | Queries always include `StudentID = @authenticated`; foreign ids return 404 |
| Answer-key leakage | The attempt payload query never selects `IsCorrect`; review is only built after the attempt is final and the release policy allows it |
| Tampering with scores | `oems_app_role` is `DENY`ed INSERT/UPDATE/DELETE on `ExamAttempt`, `StudentAnswer`, `Question`, `AnswerOption`, `ExamQuestion`; the procedures write through ownership chaining |
| Brute force | 5 failed sign-ins per e-mail per 5 minutes returns 429; dummy bcrypt run for unknown e-mails equalises timing |
| Account enumeration | Same message for unknown e-mail and wrong password |
| Stale sessions | Token expiry plus account re-check on each request |
| Secrets in source | `.env` (git-ignored) holds `JWT_SECRET`; `.env.example` documents it. The prototype's committed `sa` password is not reused (**change that password**) |
| XSS | All dynamic text goes through `OEMS.esc()` before `innerHTML` |

## 5. Concurrency and transactions
| Scenario | Handling |
|---|---|
| Double-click submit | First call finalises; second sees status final and gets 409 |
| Two tabs start the same exam | Filtered unique index `UX_Attempt_OneOpen` allows one open attempt per student+exam; second call resumes it |
| Answer saved during grading | `sp_SaveAnswer` takes `UPDLOCK` on the attempt row; `sp_FinalizeAttempt` takes `UPDLOCK, HOLDLOCK` |
| Failure during grading | `BEGIN TRY ... CATCH ROLLBACK; THROW` so no partial score exists |
| Time expiry | `DeadlineAt` fixed at start = min(start + duration, exam end). Saves are refused 5 s after it. `sp_FinalizeExpired` grades the attempt as `TimedOut`. It runs (a) before reading a student's data, (b) before leaderboard and dashboard reads, (c) every 30 s from a background task, because SQL Server Express has no SQL Agent |
| Isolation level | Default READ COMMITTED; critical paths add explicit lock hints as above |

## 6. Time handling
All timestamps are UTC (`SYSUTCDATETIME()`), serialised as ISO-8601 with `Z`. The browser converts to local time for display and converts `datetime-local` inputs to UTC before sending. The exam countdown uses `remaining_seconds` computed by SQL Server and `performance.now()` deltas, so the student's system clock does not matter.

## 7. Error model
`{"detail": "<human readable message>"}` with status:
| Status | Meaning |
|---|---|
| 400 | Invalid input or rule violation (e.g. no correct option) |
| 401 | Missing/expired token or wrong credentials |
| 403 | Authenticated but not allowed (wrong role or other subject) |
| 404 | Not found, or not visible to you |
| 409 | Conflict with current state (already submitted, window closed, duplicate, still referenced) |
| 422 | Request body failed schema validation (FastAPI) |
| 429 | Too many sign-in failures |
| 503 | Database unavailable |

## 8. Configuration
`backend/.env` (see `.env.example`): `DB_SERVER`, `DB_NAME`, `DB_DRIVER`, `DB_USER`/`DB_PASSWORD` (empty = Windows authentication), `JWT_SECRET`, `JWT_EXPIRE_MINUTES`.
The prototype logged in as `sa`; this build defaults to Windows authentication because the instance is in Windows-only mode. For a shared server, create a dedicated login and add its user to `oems_app_role` (see `05_security.sql`).

## 9. Deployment / run
```
powershell -ExecutionPolicy Bypass -File database\run_all.ps1      # build + seed + self-test the database
backend\.venv\Scripts\python -m uvicorn app.main:app --app-dir backend --port 8000
# open http://localhost:8000   (API docs: http://localhost:8000/docs)
```
FastAPI mounts `frontend/` at `/`, so the whole system is one process and one origin (no CORS configuration needed).

## 10. Non-functional mapping
| NFR | Evidence |
|---|---|
| Security | Section 4, tests `test_role_matrix`, `test_teacher_subject_scoping`, `test_passwords_are_hashed_in_db`, DB test A13 |
| Integrity | DB tests A1-A12 |
| Reliability | `sp_FinalizeAttempt` transaction, test A14 and `test_timeout_auto_submit` |
| Performance | Index plan in `03-database-design.md` section 6 |
| Maintainability | Re-runnable numbered SQL scripts, one router per role |

## 11. Known limitations
- Login throttle and sessions are per process (single Uvicorn worker is assumed).
- Options are shown in a fixed order (no shuffling).
- Tokens are kept in `sessionStorage`; use HTTPS and a reverse proxy before any public deployment.


## 12. Update (round 2): code structure and patterns
The backend is layered; every file is under 300 lines (`tools/check_size.ps1`).
```
backend/app/
  core/          config.py  database.py (Database, Db)  security.py (PasswordHasher, TokenService, LoginThrottle)
                 errors.py (AppError + SQL error translation)  container.py (AppContext, Container = DI factory)
  domain/        accounts.py   AccountKind Strategy: StudentKind / TeacherKind / AdminKind
  repositories/  users, directory (subjects/teachers/students), questions, exams, attempts, reports  <- the only SQL
  services/      auth, admin, teaching (QuestionService, ExamService), attempts, reporting  <- rules and use-cases
  api/           deps.py (current_user, require_role)  schemas.py  auth/admin/teacher/student/shared routers  <- thin
  middleware.py  security headers, CSP
frontend/js/
  core/          config, session (Session), api (ApiClient), format (Fmt), ui (Toast/Modal/Dialog/Tabs), shell, live (LiveSync), page (Page)
  pages/         one class per screen, each extends Page (Template Method)
```
Patterns: Repository, Service layer, Strategy (account kinds), Factory + Dependency Injection (`Container`), Template Method (`Page`), Observer (`LiveSync`), Decorator-style guards (`require_role`).
Security additions: password-change invalidates older tokens, registration throttle, password policy, strict CSP (no inline scripts), generic 500 handler, docs disabled outside dev. Full list: `11-security-and-audit-report.md`.
Live sync: triggers bump `ChangeCounter`; `GET /api/live/version`; pages subscribe via `liveScopes`.
