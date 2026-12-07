# OEMS - Test Plan and Results

Everything runs against the real SQL Server database. Last run: all green.

## 1. Strategy
| Level | Tool | What it proves |
|---|---|---|
| Database integrity | `database/99_queries_demo.sql` (part A) | The database itself rejects invalid data |
| API behaviour | `backend/tests/test_api.py` (pytest, 14 tests) | Auth, RBAC, subject scoping, full exam flow, timeouts, admin integrity |
| UI end to end | Manual script (section 4) | Each screen reads/writes live data |
| Data sync | `sqlcmd` SELECT after UI actions | Browser, API and tables agree |

## 2. Database tests (part A of `99_queries_demo.sql`)
| # | Rule tested | Expected | Result |
|---|---|---|---|
| A1 | Second correct option on a question | rejected by `UX_AnswerOption_OneCorrect` | PASS |
| A2 | Question with no correct option | `OEMS:400 Mark exactly one option as correct.` | PASS |
| A3 | Student answer with an option of another question (direct INSERT) | FK `FK_SA_QuestionOption` | PASS |
| A4 | Same through `sp_SaveAnswer` | `400 The selected option does not belong...` | PASS |
| A5 | Submit an already submitted attempt | `409` | PASS |
| A6 | Programming question added to a Database exam | trigger `400` | PASS |
| A7 | Publish when marks sum 4 but total 40 | `409 Question marks add up to 4 but the exam total is 40.` | PASS |
| A8 | Edit options of a question with graded history | `409 locked` | PASS |
| A9 | Teacher of another subject edits a question | `403` | PASS |
| A10 | Attempt beyond `MaxAttempts` | `409` | PASS |
| A11 | Start an exam before its window | `409` | PASS |
| A12 | Mark an open attempt `Submitted` with no score | `CK_Attempt_State` | PASS |
| A13 | App role updates `ExamAttempt.Score` directly | permission denied | PASS |
| A14 | Expired attempt auto-submitted | status `TimedOut`, score 0, graded | PASS |

Run: `powershell -ExecutionPolicy Bypass -File database\run_all.ps1` (prints PASS/FAIL per line and then the demo queries).

## 3. API tests (`backend/tests/test_api.py`)
| Test | Covers |
|---|---|
| `test_health` | DB connectivity |
| `test_passwords_are_hashed_in_db` | FR-A3 (every stored hash is a 60-char bcrypt string) |
| `test_login_failures_and_missing_token` | FR-A2, 401 handling |
| `test_duplicate_registration_rejected` | FR-A1, unique e-mail (409) |
| `test_role_matrix` | FR-A6: admin/teacher/student endpoints cross-checked (403) |
| `test_teacher_subject_scoping` | FR-R8, FR-E1: other subject's exam/results 404, question edit refused, leaderboard 403 |
| `test_full_attempt_flow` | register, list, start, resume, wrong-option 400, answer all, submit, double submit 409, late save 409, result review, history, leaderboard row, privacy of registration numbers |
| `test_other_students_data_is_private` | FR-A5 |
| `test_result_release_policy_scoreonly` | FR-R6 |
| `test_cannot_start_unavailable_exam` | FR-X1: upcoming, closed, draft |
| `test_timeout_auto_submit` | FR-X9 |
| `test_teacher_builds_and_publishes_exam` | FR-C6, E3, E5: one-correct rule, marks mismatch 409, cross-subject 400, publish/unpublish/delete, question deletion |
| `test_invalid_exam_window_rejected` | `CK_Exam_Window` surfaced as 400 |
| `test_admin_crud_and_referential_integrity` | FR-C1/C2, FK 409 on delete, teacher delete, summary |

Run: `backend\.venv\Scripts\python -m pytest backend/tests -q` (each test creates its own student, so reruns are safe; reset demo data with `run_all.ps1 -SkipDemo`).

## 4. Manual UI script (also the demo script)
| Step | Action | Expected |
|---|---|---|
| 1 | Open `/`, click *Student* demo link, sign in | Student home shows open exams, stats |
| 2 | Open *Programming Quiz 1*, press Begin | Timer 20:00, question 1 of 6 |
| 3 | Pick an option | "Saving..." then "Saved". `SELECT * FROM StudentAnswer WHERE AttemptID = <id>` shows the row |
| 4 | Reload the page | Same attempt, answer still selected, timer continues |
| 5 | Submit with unanswered questions | Dialog states the count; after confirming, result page with score and rank |
| 6 | Programming Quiz 1 is *ScoreOnly* | "Your teacher has chosen to release scores only" |
| 7 | Open *SQL & Normalization Quiz* result | Full answer review (green/red) |
| 8 | Sign in as Teacher (Codd) | Only Database Systems data; opening `/teacher-results.html?exam=4` (Programming) shows "Exam not found" |
| 9 | Question bank: create question with two correct options | blocked in UI; API also returns 400 |
| 10 | Exam editor: tick questions so marks differ from total, press Publish | 409 message with both numbers; fix and publish |
| 11 | Leaderboard for DBMS Midterm Quiz | Ranks 1, 2, 2, 4 |
| 12 | Admin: create a subject, create a teacher on it, try to delete the subject | 409 "still referenced"; delete teacher then subject succeeds |

Verified during development: steps 1-3, 5-6 (autosave row present in `StudentAnswer`, result page shows 2/10, rank #3 of 3, ScoreOnly message), plus teacher and admin pages rendering with live data and no console errors.

## 5. Non-functional checks
| Check | How |
|---|---|
| No answer-key leak | `test_full_attempt_flow` asserts `"is_correct"` absent from the attempt payload |
| SQL injection | All queries parameterised; code review of `routers/*.py` (the only f-string SQL builds a `?` list or a table name chosen from a fixed dictionary) |
| Concurrency | Unique open-attempt index; locking hints in procedures (reasoned, covered by A-tests for the constraint) |
| Responsiveness | Resize browser to 360 px: grids collapse, tables scroll |

## 6. Known gaps (honest list)
- No automated browser tests (UI checked manually).
- Load/performance testing not performed; indexes are designed for classroom scale (hundreds of students).
- The login throttle is per process.
