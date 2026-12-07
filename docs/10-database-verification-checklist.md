# OEMS - Database Verification Checklist

Automated by `database/09_verify.sql` (read-only; prints PASS/FAIL per line). Run it at any time:
```powershell
sqlcmd -S "localhost\SQLEXPRESS" -E -C -I -b -d OEMS_DB -i database\09_verify.sql
```
**Last result: 38 / 38 PASS** (on the freshly seeded database and again after the full test run). The 14 behavioural tests in `99_queries_demo.sql` (rejection of bad data) are the second half of the checklist and also pass.

## A. Structure (S)
| ID | Check | Why it matters | Status |
|---|---|---|---|
| S01 | 13 expected tables exist | schema matches design | PASS |
| S02 | No `Result` / `Leaderboard` table | leaderboard is derived (proposal 3.10) | PASS |
| S03 | Every table has a primary key | FR-I1 | PASS |
| S04 | All foreign keys enabled and trusted | FR-I2; an untrusted FK silently allows bad rows | PASS |
| S05 | All CHECK constraints enabled and trusted | domain rules really enforced | PASS |
| S06 | The 10 key relationship FKs exist, including composite subject/option FKs | FR-I3..I6 | PASS |
| S07 | Integrity and performance indexes exist | one-correct-option, one-open-attempt, leaderboard | PASS |
| S08 | 4 views exist | derived data | PASS |
| S09 | 9 stored procedures exist | transactional logic | PASS |
| S10 | 4 integrity triggers + 8 live-sync triggers exist | locking and cross-device sync | PASS |
| S11 | No rank/percentage/grade/total column stored | 3NF, no drifting copies | PASS |

## B. Data integrity (D) - queries that look for violations (all must return 0 rows)
| ID | Check | Status |
|---|---|---|
| D01 | No orphan options | PASS |
| D02 | Every question: >= 2 options and exactly 1 correct (FR-C6) | PASS |
| D03 | Exam questions belong to the exam's subject | PASS |
| D04 | Every selected option belongs to the answered question (FR-I6) | PASS |
| D05 | Every answer is for a question that is in the attempted exam | PASS |
| D06 | Stored score = recomputed sum of marks of correct answers | PASS |
| D07 | No score above exam total | PASS |
| D08 | Published exams: question marks add up to `TotalMarks` (FR-E5) | PASS |
| D09 | At most one open attempt per student per exam | PASS |
| D10 | Nobody exceeded `MaxAttempts` | PASS |
| D11 | No attempt stuck in progress long after its deadline (auto-submit works) | PASS |
| D12 | Finished attempts have every answer graded | PASS |
| D13 | Finished attempts have one answer row per exam question | PASS |
| D14 | Leaderboard ranks follow RANK semantics (ties share a rank) | PASS |
| D15 | Leaderboard has one row per student per exam | PASS |
| D16 | Question authors teach the question's subject | PASS |
| D17 | Exam teachers teach the exam's subject | PASS |

## C. Configuration (C) and Security (P)
| ID | Check | Status |
|---|---|---|
| C01 | Grade bands cover 0 % | PASS |
| C02 | Pass mark and grace seconds are rows in `Setting` | PASS |
| C03 | Live-sync counters exist (catalog, exams, attempts) | PASS |
| C04 | `fn_Setting` reads the pass mark from the table | PASS |
| P01 | All passwords are bcrypt hashes | PASS |
| P02 | Least-privilege role `oems_app_role` exists | PASS |
| P03 | Role denied INSERT/UPDATE/DELETE on 5 protected tables | PASS |
| P04 | Server accepts Windows authentication only | PASS |
| P05 | `sa` login disabled | PASS |
| P06 | All e-mail addresses well-formed | PASS |

## D. Behavioural checks (`99_queries_demo.sql`, A1-A14)
Two correct options rejected - no correct option rejected - foreign option rejected (FK and procedure) - double submit rejected - cross-subject question rejected - marks mismatch blocks publish - used question locked - other subject's teacher refused - attempt limit - exam window - forged attempt state rejected - direct score write denied - overdue attempt auto-submitted. **14 / 14 PASS.**

## E. Frontend/backend/database sync checklist (manual + automated)
| # | Check | How verified | Result |
|---|---|---|---|
| 1 | Answer clicked in browser appears in `StudentAnswer` immediately | `sqlcmd` SELECT right after click | verified (attempt 9, option "do-while") |
| 2 | Submit in browser creates score/status in `ExamAttempt` and result page matches | result page 2/10 = stored score | verified |
| 3 | Leaderboard page equals `vw_Leaderboard` | ranks 1,2,2,4 on UI and in SQL | verified |
| 4 | Data created on one client appears on another without reload | subject added through API from a separate client; open admin page updated 3 -> 4 subjects within the 4 s poll | verified |
| 5 | Teacher dashboard figures equal view output | same numbers in UI and `vw_ExamStats` | verified |
| 6 | Counters move only for the right scope | `test_live_version_counters_move_when_data_changes` | automated |
| 7 | Nothing hard-coded: exam ids, subjects, accounts, pass mark, grade bands | grep of `backend/app` and `frontend/` finds no credentials, hosts or ids; business constants in `Setting`/`GradeBand` | verified |
| 8 | UI error messages equal database rule text | e.g. "Question marks add up to 4 but the exam total is 40." shown unchanged | verified |

## F. How to prove a change on one device is visible on another
1. Start the server with `tools\start_server.ps1` (listens on all interfaces; it prints the LAN address).
2. Open the LAN address on two devices and sign in (e.g. admin on both).
3. On device A add a subject. On device B the Overview/Subjects tab updates by itself within about 4 seconds (the page polls `/api/live/version`, whose counters are bumped by database triggers).
4. Run `SELECT * FROM ChangeCounter` to see the counters that moved.
