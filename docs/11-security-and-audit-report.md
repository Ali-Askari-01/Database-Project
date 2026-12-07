# OEMS - Security Review and Audit Report (round 2)

Method: threat-model walk-through, live probes against the running server (scripted), code review of every router/service/repository, grep for secrets and hard-coded values, database permission review. Scope: browser, API, SQL Server. Severity: **H** high, **M** medium, **L** low.

## 1. Controls verified as working (by probe or test)
| Area | Evidence |
|---|---|
| Authentication required | 6 sample endpoints return 401 without a token |
| Role separation | 5 role-crossing calls return 403 (student->admin/teacher, teacher->admin/student, admin->teacher) |
| Token forgery | `alg=none` token and bad signature return 401 |
| SQL injection | login with `' OR 1=1 --` returns 401; search/filter parameters with quotes return normal 200; every query is parameterised |
| Path traversal / secret files | `/.env`, `/..%2fbackend%2f.env`, `/app/main.py` return 404 (only `frontend/` is served) |
| Brute force | 6th wrong sign-in returns 429 (key = e-mail + client address) |
| IDOR on attempts | other student's attempt/result/submit returns 404/403 (`test_other_students_data_is_private`) |
| Teacher subject scoping | other subject's exam, results, question edit, leaderboard refused |
| Answer-key leak | attempt payload never contains `is_correct` (test asserts) |
| Clickjacking / sniffing / referrer | `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, `Referrer-Policy: no-referrer`; strict CSP (`script-src 'self'`, no inline scripts) |
| CSRF | tokens are sent in an `Authorization` header (not cookies) and there is no CORS allowance, so a foreign page cannot act as the user |
| XSS | all dynamic text goes through `Fmt.esc`; CSP blocks injected inline script |
| Cache leakage | `Cache-Control: no-store` on every `/api` response |
| Error leakage | unhandled errors return a generic message; DB errors are translated; stack traces only in server log |
| Tampering with scores | direct `UPDATE ExamAttempt` by the app role is denied by SQL Server (test A13) |
| Secrets | no password/key in source; `.env` git-ignored; random JWT secret generated if none configured |

## 2. Loopholes found and fixed in this round
| # | Finding | Sev | Fix |
|---|---|---|---|
| 1 | A stolen token stayed valid after the user changed their password | H | `PasswordChangedAt` column; tokens issued earlier are rejected (`test_old_token_dies_after_password_change`) |
| 2 | Unlimited self-registration from one address (account flooding) | M | per-address limit (`REGISTER_MAX_PER_HOUR`, default 20) |
| 3 | Weak passwords accepted (`12345678`) | M | policy: 8-72 chars, letters and digits, not a common password; applied to register, change, admin-set |
| 4 | Demo accounts and password hard-coded in `index.html` | M | removed; `/api/auth/demo-accounts` returns them only when `APP_ENV=dev` |
| 5 | Default JWT secret in source code | H | no default; random secret per start if `.env` lacks one (warning logged) |
| 6 | Inline scripts forced a weak CSP | M | all JS moved to ES modules; CSP now `script-src 'self'` |
| 7 | Server banner revealed `uvicorn` | L | `--no-server-header` in `tools/start_server.ps1` |
| 8 | Login throttle keyed by e-mail only (an attacker could lock a victim out from anywhere) | M | key is e-mail + client address |
| 9 | Business constants (pass mark 50, grace 5 s, grade bands) buried in code/SQL | L | moved to `Setting` and `GradeBand` tables |
| 10 | Unhandled exceptions could expose internals | M | global handler returns a generic message |
| 11 | API docs exposed in production mode | L | `/docs`, `/openapi.json` disabled unless `APP_ENV=dev` |
| 12 | `INSERT ... OUTPUT` incompatible with trigger tables caused 500s after adding live-sync triggers (found by tests) | - | `OUTPUT ... INTO` table variable |

## 3. Open risks (not fixed; decision or infrastructure needed)
| # | Risk | Sev | Recommendation |
|---|---|---|---|
| O1 | **Plain HTTP on the LAN**: passwords and tokens can be read by anyone on the same network | H | Put the app behind HTTPS (Caddy/nginx/IIS with a certificate) before using outside a trusted lab; at minimum use a private network |
| O2 | Dev connection to SQL Server uses a Windows administrator, so the DENY rules protect against bugs but not against that account | M | In production run the API under a service account mapped to `oems_app_role` only |
| O3 | Login/registration throttles live in process memory (reset on restart, not shared across workers) | M | Move to a table or Redis if running several workers |
| O4 | Open student self-registration: anyone who can reach the site can create a student | M | Add admin approval or an invitation/registration code |
| O5 | JWT in `sessionStorage` is readable by any XSS that gets past the CSP | M | Move to an `HttpOnly; Secure; SameSite=Strict` cookie plus CSRF token |
| O6 | No audit trail of who changed what (grades, publishing, account changes) | M | Add `AuditLog` table written by the procedures (see plan, phase 2) |
| O7 | No e-mail verification or password reset | L | Phase 3 |
| O8 | No automated dependency vulnerability scan | L | Run `pip-audit` in CI |
| O9 | Students can see other students' names and scores on the leaderboard | L | Policy choice; add per-exam "hide names" option if required |
| O10 | Time-limited answers accepted up to the grace window (5 s) after the deadline | L | Intentional for network latency; tune in `Setting` |
| O11 | SQL Server database backups not configured | M | Nightly `BACKUP DATABASE` job (Task Scheduler, since Express has no Agent) |

## 4. Audit of my own earlier work (round 1) - what was weak
- **Docs after code.** The documents were written after implementation, so they described the system instead of steering it. In this round the plan (`09`) and checklist (`10`) were written first and the code was then built and checked against them.
- **One big procedures file (341 lines)** and inline page scripts; both are split now (largest file: 208 lines, enforced by `tools/check_size.ps1`).
- **Routers contained SQL** and role-dictionaries: replaced by repositories, services and an account-kind Strategy.
- **Hard-coded values** (grades, pass mark, grace, demo credentials, JWT default): moved to tables/config.
- **Claims not proved**: "works on other devices" was untested; the live-sync mechanism and its test were added and demonstrated.
- **Test gaps found while hardening**: no test for session invalidation, headers, weak passwords, live counters: added (19 API tests now).

## 5. Residual assurance
38/38 database checks, 14/14 database behaviour tests, 19/19 API tests, 0 files over 300 lines. Not performed: penetration test by a third party, load test, accessibility audit with assistive technology.
