# OEMS - Plan to Make It Efficient and End-to-End Ready

## 1. Where we are
Working system on one PC: SQL Server + FastAPI + static UI, role-based, graded in the database, live refresh across devices on the same network, 38 DB checks and 33 automated tests green.

## 2. How multi-device works today (and what it needs)
```
 phone / laptop B ─┐                       ┌─ SQL Server (only the API talks to it)
 laptop A ─────────┼── http://<PC-IP>:8000 ┤
 any device on LAN ┘      FastAPI           └─ ChangeCounter bumped by triggers
```
1. One shared database and one API server: a change made on any device is stored once, so every other device reads the same truth.
2. Browsers poll `GET /api/live/version` every 4 s while visible; when a counter they care about moved they re-fetch their view (not while a dialog or the exam page is open).
3. To let other devices in, start with `tools\start_server.ps1` and allow the port once (run **as Administrator**; this changes Windows Firewall, so it is left for you to run):
```powershell
New-NetFirewallRule -DisplayName "OEMS 8000" -Direction Inbound -Protocol TCP -LocalPort 8000 -Profile Private -Action Allow
```
Then open `http://<this PC's IPv4>:8000` on the other device (same Wi-Fi). Use the Private profile only.

## 3. Phases
### Phase 1 - Reliable single-site deployment (1-2 days)
| Task | Why |
|---|---|
| Run the API as a Windows service (NSSM or Task Scheduler "at startup") | survives reboots and logoff |
| HTTPS via Caddy or IIS reverse proxy with a certificate (internal CA or Let's Encrypt) | closes risk O1 |
| `APP_ENV=prod`, strong `JWT_SECRET`, remove `DEMO_PASSWORD` | hides demo accounts and docs |
| Dedicated Windows/SQL service account mapped only to `oems_app_role` | closes risk O2 |
| Disable `sa` (already disabled), keep Windows-only authentication | |
| Nightly backup: `BACKUP DATABASE OEMS_DB ... WITH CHECKSUM` via Task Scheduler + restore test | risk O11 |
| Change the old `sa` password that is in the prototype zip | leaked secret |

### Phase 2 - Efficiency and robustness (3-5 days)
| Task | Gain |
|---|---|
| Replace polling with Server-Sent Events (`/api/live/stream`) fed by the same counters | instant updates, less traffic |
| Cache read-heavy aggregates (`vw_AdminSummary`, leaderboard) for 2-5 s per version stamp | fewer queries under class-size load |
| `AuditLog` table written by procedures/triggers (who published, graded, changed accounts) | risk O6, accountability |
| Move throttles to a table, run 2+ workers (`uvicorn --workers`) | scale and O3 |
| Pagination for attempts/questions lists | large data sets |
| Connection pool tuning and slow-query log (`sys.dm_exec_query_stats`) | performance evidence |
| Query Store on for `OEMS_DB` | regression detection |
| Admin-managed settings screen for `Setting` and `GradeBand` | no SQL needed to change pass mark/grades |

### Phase 3 - Product completeness (1-2 weeks)
Registration approval/invite codes (O4), e-mail verification and password reset (O7), HttpOnly cookie sessions with CSRF token (O5), CSV import/export of questions and results, question shuffling and per-student option order, question tags and difficulty-balanced exam generation, exam analytics (discrimination index), accessibility audit, mobile layout polish, multi-language.

### Phase 4 - Quality gates (continuous)
| Gate | Tool |
|---|---|
| Size/structure | `tools\check_size.ps1` (<= 300 lines per file) |
| Database | `database\09_verify.sql` + `99_queries_demo.sql` must be all PASS |
| API | `pytest backend/tests` |
| Static checks | `ruff`, `pip-audit` |
| Browser end-to-end | Playwright script covering the 12-step demo |
| CI | one pipeline: rebuild DB -> verify -> pytest -> size check |

## 4. Efficiency review of the current design
| Topic | Current | Verdict |
|---|---|---|
| Queries per page | 1-4, all indexed (leaderboard covered by `IX_Attempt_Leaderboard`) | good |
| Grading | one transaction, set-based, no row loops | good |
| Expiry handling | lazy finalise on read + 30 s sweeper (Express has no Agent) | good; SQL Agent job on full editions |
| `fn_Grade` scalar UDF in views | reads a 6-row table per row | fine at class scale; make it an inline TVF if rows reach millions |
| Live polling | 1 tiny query per visible tab every 4 s | fine for hundreds of tabs; SSE in phase 2 |
| Counter hot-row | every write bumps one of 3 rows | fine at classroom concurrency; shard by exam if needed |
| Static assets | no bundling, ES modules, ~25 small files | fine on LAN; add caching headers / bundle for internet |

## 5. Definition of "end-to-end ready"
- HTTPS everywhere, service account, backups restoring, audit log.
- Every requirement in `01-PRD.md` traceable and green in CI.
- Admin can run the whole system without touching SQL.
- A new device joins by typing one URL and sees other devices' changes within seconds.
