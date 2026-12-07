# OEMS - Implementation Roadmap

## 1. Status
| Phase | Deliverable | State |
|---|---|---|
| 0 | Analysis of proposal vs prototype; decisions in PRD section 5 | done |
| 1 | Documentation set (`docs/`) | done |
| 2 | Database: schema, constraints, triggers, views, procedures, security, seed, integrity tests | done, 14/14 tests pass |
| 3 | FastAPI backend: auth, four routers, error mapping, background sweeper | done, 14/14 tests pass |
| 4 | Frontend: 13 pages on one shared shell | done, walked through manually |
| 5 | Report polish, screenshots, viva rehearsal | **remaining (team)** |

## 2. Build order and why
1. **Schema first**: every other layer is a thin view of it.
2. **Procedures and triggers before the API**: business rules live in the database, so the API cannot bypass them.
3. **API role by role** (auth, then student flow, teacher authoring, admin): the student flow is the riskiest (timing, grading) so it was tested earliest.
4. **UI last**: pages call only documented endpoints.

## 3. Suggested split for the three members
| Member | Owns | Prepare for viva |
|---|---|---|
| A | Database design: ERD, normalisation, constraints, triggers (`01`, `02`) | Why composite FKs, filtered unique index, 3NF argument, trigger vs CHECK |
| B | Programmability and API: procedures, views, transactions, routers (`03`, `04`, `backend/`) | Walk through `sp_FinalizeAttempt`, isolation/locking, leaderboard RANK vs DENSE_RANK |
| C | Frontend, security, testing, demo (`frontend/`, `06`, `08`) | Auth flow, RBAC, timer design, test evidence |
Everyone should be able to run the demo and explain the data flow in section 4 of the TRD.

## 4. Remaining work for submission
| Task | Effort |
|---|---|
| Take screenshots of the 9 proposal screens from the running app and replace the mock-ups in the LaTeX report | 1 h |
| Replace Section 5.10/5.11 of the report with `docs/erd.mmd` rendering and the schema in `03-database-design.md` (the proposal's relational schema figure omitted `Result`; there is no `Result` table any more) | 1 h |
| Update report text where the design changed (section 2 of the database design doc lists every change) | 1 h |
| Rehearse the 12-step demo (`06-test-plan.md` section 4) | 1 h |
| Change the `sa` password that was committed in the prototype (`Change_pass.sql`, `db.js`) and delete those files from any shared repository | 10 min |

## 5. Stretch ideas (only if time remains)
CSV import of questions, random question order per student, question tags, e-mail notification, password reset flow, SQL Agent job instead of the background sweeper on full SQL Server editions, export of results to CSV, audit table populated by triggers.

## 6. Definition of done (checked)
- [x] Every proposal requirement ID mapped to a table/procedure, endpoint and screen (`01-PRD.md`)
- [x] `run_all.ps1` rebuilds the database from nothing and prints 14 PASS lines
- [x] `pytest` passes against the live database
- [x] Passwords hashed; no secrets in source
- [x] No stored leaderboard or rank; no hard-coded ids in the UI
- [x] UI action visible in SQL Server immediately
