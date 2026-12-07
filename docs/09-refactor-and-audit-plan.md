# OEMS - Refactor, Security Audit and Live-Sync Plan

*Written before the work, as the driver for it (lesson from round 1: the docs were written after the code; they are now updated first and the work is checked against them).*

## 1. Rules for this round
1. **No code file over 300 lines.** Checked by `tools/check_size.ps1` (fails the build otherwise).
2. **Layered OOP backend**, one responsibility per class:
   `api/` (thin FastAPI routers) -> `services/` (use-cases and rules) -> `repositories/` (all SQL, one class per aggregate) -> `core/` (Database, Settings, Security, Errors).
3. **Patterns used and where**
   | Pattern | Use |
   |---|---|
   | Repository | `UserRepo`, `SubjectRepo`, `QuestionRepo`, `ExamRepo`, `AttemptRepo`, `LeaderboardRepo`: only place that contains SQL |
   | Service layer | `AuthService`, `QuestionService`, `ExamService`, `AttemptService`, `AdminService`, `ReportService` |
   | Strategy | `AccountKind` strategies (Student/Teacher/Admin) replace the table/key dictionaries and `if role ==` chains |
   | Factory | `Container` builds repositories and services per request |
   | Dependency Injection | FastAPI `Depends` supplies the container, current user and role guard |
   | Template/Decorator | `require_role` guard; `DbError` translator |
   | Observer (frontend) | `LiveSync` polls a change counter and notifies each page's `refresh()` |
   | Module / Component (frontend) | `core/` (api, session, ui, shell, live) and one `pages/<page>.js` class per screen |
4. **No hard-coded business data**: grade bands, pass mark, grace seconds and similar values move to database tables (`GradeBand`, `Setting`); demo credentials leave the UI and are offered by the API only when `APP_ENV=dev`.
5. **Docs first**: this plan, then the checklist (`10-database-verification-checklist.md`), then the code, then the audit results (`11-security-and-audit-report.md`).

## 2. Hard-coded items found in round 1 (to remove)
| Item | Where | Fix |
|---|---|---|
| Grade thresholds and pass mark 50 | `fn_Grade`, `vw_ExamStats`, UI label | `GradeBand` + `Setting.PassPercentage` |
| 5 s answer grace, 30 s sweep, throttle 5/300 s | procs / config / security | `Setting` rows and `Settings` class |
| Demo accounts and password in `index.html` | frontend | `/api/auth/demo-accounts`, dev only |
| Default JWT secret in source | `config.py` | random secret generated at start if not provided; warning logged |
| Tie-policy text | router | built from view definition constant in `ReportService` |
| DB server name default | `config.py` | env-driven; default only in `.env.example` |
| Poll/timer values in pages | JS | `core/config.js` |

## 3. Security audit scope
Authentication, session/token handling, authorisation (role, ownership, subject), input validation, SQL injection, XSS, CSRF, clickjacking and headers, brute force and enumeration, information leakage in errors and docs, answer-key exposure, replay/double submit, timing manipulation, privilege escalation through the database role, LAN exposure (HTTP), dependency risks, secrets. Results and fixes go into `11-security-and-audit-report.md`.

## 4. Live multi-device updates
- Source of truth stays the database; every device talks to the same FastAPI server on the LAN (`--host 0.0.0.0`, firewall rule for port 8000). SQL Server itself is never exposed.
- `ChangeCounter(Scope, Version)` updated by AFTER triggers on write tables (scopes `catalog`, `exams`, `attempts`).
- `GET /api/live/version` returns the three counters. `LiveSync` (browser) polls it every few seconds while the tab is visible and tells the page to refresh when a counter it cares about moves. The exam-taking page is excluded (no surprise reloads mid-exam); it only re-syncs the timer.
- Result: add a subject or publish an exam on laptop A and it appears on phone B within seconds without a manual reload.

## 5. Order of work
1. SQL: split procedures into files, add `Setting`, `GradeBand`, `ChangeCounter` and triggers; rerun the 14+ DB tests.
2. Backend restructure into layers; keep API contract unchanged so tests stay valid; add tests for new endpoints.
3. Frontend split into `core/` and `pages/`.
4. Run size check, DB checklist, API tests, UI walk-through on two "devices" (desktop + mobile viewport/LAN URL).
5. Audit report, docs update, final plan for "end-to-end production ready".
