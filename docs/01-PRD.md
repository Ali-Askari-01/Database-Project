# OEMS - Product Requirements Document (PRD)

Version 1.0 · Source of truth for requirement IDs: *Project Proposal, October 2026* (FR-A1 ... FR-I7)

## 1. Goals and success criteria
| Goal | Measure of success |
|---|---|
| Replace manual quiz marking | Every attempt is graded by the database on submit/timeout, with no human step |
| Reuse questions | One question can be in many exams of its subject |
| Trustworthy results | Score can only be written by the grading procedure; a partially graded result can never be seen |
| Role separation | Each role can call only its own API area; teachers never see other subjects |
| Live rankings | Leaderboard always matches graded attempts, with a documented tie policy |

## 2. Users
| Persona | Needs | Pain today |
|---|---|---|
| **Admin** (department office) | Create subjects and teachers, see system health | No overview, accounts scattered |
| **Teacher** (one subject) | Maintain questions, schedule exams, analyse results | Manual grading, copy-paste questions |
| **Student** | Take exams, see results and history | Waiting for marks, no history |

## 3. Roles and permissions
| Capability | Admin | Teacher | Student |
|---|:-:|:-:|:-:|
| Register / sign in / edit own profile | yes (seeded) | yes (created by Admin) | yes (self-register) |
| Manage subjects | **yes** | - | - |
| Manage teacher accounts | **yes** | - | - |
| Enable/disable students | **yes** | - | - |
| Manage questions and options | - | **own subject** | - |
| Create/schedule/publish exams | - | **own subject** | - |
| See exam results and question analysis | all | **own subject** | - |
| See exams, start/resume, answer, submit | - | - | **yes** |
| See own results, history and answer review | - | - | **own only** |
| System-wide dashboard | **yes** | - | - |
| Leaderboard | all | own subject | names and scores only |

## 4. Functional requirements and traceability
Every requirement from the proposal is mapped to the database object that enforces it, the API that exposes it, and the screen that uses it.

### 4.1 Accounts and access
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-A1 | Student registration with unique e-mail | `Student`, `UQ_Student_Email`, `UQ_Student_Reg` | `POST /api/auth/register` | `index.html` (registration tab) |
| FR-A2 | Authenticate and identify role | three account tables | `POST /api/auth/login` returns JWT with role | `index.html` |
| FR-A3 | Password hashes only | `PasswordHash` (bcrypt, 60 chars) | `security.hash_password` | n/a (test `test_passwords_are_hashed_in_db`) |
| FR-A4 | View/update permitted profile fields | `UPDATE` own row | `PUT /api/auth/me`, `POST /api/auth/change-password` | `student.html` Profile tab |
| FR-A5 | Student cannot see another student's data | attempts filtered by `StudentID` in every query and in `sp_SaveAnswer/sp_SubmitAttempt` | `/api/student/*` returns 404/403 for foreign attempts | n/a |
| FR-A6 | Role-based restriction | `oems_app_role` denies direct writes to protected tables | `require_role()` dependency on every router | nav differs per role |

### 4.2 Academic structure and content
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-C1 | Admin maintains subjects | `Subject`, unique code and name | `/api/admin/subjects` | `admin.html` Subjects |
| FR-C2 | Admin maintains teachers, one subject each | `Teacher.SubjectID NOT NULL` | `/api/admin/teachers` | `admin.html` Teachers |
| FR-C3, C4 | Teacher creates/edits/categorises/removes questions and options | `Question.Difficulty`, `sp_SaveQuestion`, `sp_DeleteQuestion` (delete or retire) | `/api/teacher/questions` | `teacher-questions.html` |
| FR-C5 | Options with a marked correct one | `AnswerOption.IsCorrect` | same | question dialog |
| FR-C6 | Exactly one correct option before exam use | filtered unique index `UX_AnswerOption_OneCorrect` (at most one); `sp_SaveQuestion` and trigger `trg_ExamQuestion_Validate` (at least one) | validation errors returned as 400 | question dialog |
| FR-C7 | Valid subject on every question | composite FK `(TeacherID, SubjectID)` to `Teacher` | subject taken from the logged-in teacher | n/a |
| FR-C8 | A question may be in many exams | `ExamQuestion` (M:N) | `PUT /api/teacher/exams/{id}/questions` | `teacher-exam-edit.html` |

### 4.3 Exam setup
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-E1 | Teacher creates exams only for own subject | composite FK `FK_Exam_Teacher`; API ignores any subject in the request | `POST /api/teacher/exams` | exam editor |
| FR-E2 | Store title, start, duration, marks, subject, teacher | `Exam` columns | same | exam editor |
| FR-E3 | Select subject questions and assign marks | `sp_SetExamQuestions`, trigger subject check | `PUT .../questions` | question picker |
| FR-E4 | Association kept in EXAM_QUESTION | `ExamQuestion(ExamID, QuestionID, Marks)` | same | same |
| FR-E5 | Valid duration, question refs, consistent total | CHECKs (`CK_Exam_*`), `sp_SetExamPublished` compares `SUM(Marks)` with `TotalMarks` | `POST .../publish` returns 409 with the numbers | live "Marks 10 / 10" indicator |
| FR-E6 | View scheduled/upcoming exams | `vw_ExamStats` | `GET /api/teacher/exams`, `GET /api/student/exams` | dashboards |

### 4.4 Exam execution
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-X1 | Start when availability rules allow | `sp_StartAttempt` checks Published, window, max attempts | `POST /api/student/exams/{id}/start` | `student.html` |
| FR-X2, X3 | Create attempt with start time and status | `ExamAttempt` | same | `exam.html` |
| FR-X4 | Show questions and options | server returns options **without** `IsCorrect` | `GET /api/student/attempts/{id}` | `exam.html` |
| FR-X5 | Record selection per attempt and question | `StudentAnswer` PK `(AttemptID, QuestionID)` | `PUT .../answers` | autosave on click |
| FR-X6 | Option must belong to the question | composite FK `FK_SA_QuestionOption`, check in `sp_SaveAnswer` | 400 | n/a |
| FR-X7 | No second submission | `CK_Attempt_State`, status check in `sp_SubmitAttempt`, `UX_Attempt_OneOpen` | `POST .../submit` returns 409 the second time | submit dialog |
| FR-X8 | Record submit time and status | `sp_FinalizeAttempt` | same | n/a |
| FR-X9 | Enforce duration | `DeadlineAt` stored at start; `sp_FinalizeExpired` auto-submits as `TimedOut`; background sweep every 30 s | automatic | server-synchronised countdown |

### 4.5 Grading and results
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-R1 .. R4 | Compare, mark, total, store score and final status | `sp_FinalizeAttempt` (one transaction) writes `StudentAnswer.IsCorrect`, `ExamAttempt.Score/Status` | `POST .../submit` | n/a |
| FR-R5 | Show score after grading | `vw_AttemptResult` | `GET .../result` | `result.html` |
| FR-R6 | Review according to release policy | `Exam.ResultRelease` = Immediate / AfterClose / ScoreOnly | `review_available` flag | `result.html` |
| FR-R7 | Own history | `vw_AttemptResult` + open attempts | `GET /api/student/history` | `student.html` History tab |
| FR-R8 | Teacher sees only own-subject performance | every teacher query filters `SubjectID` | `/api/teacher/exams/{id}/results` returns 404 for other subjects | `teacher-results.html` |

### 4.6 Dashboards and leaderboard
| ID | Requirement | Database | API | Screen |
|---|---|---|---|---|
| FR-D1 | Admin system summary | `vw_AdminSummary` | `GET /api/admin/summary` | `admin.html` |
| FR-D2 | Teacher subject summary | `vw_ExamStats` filtered | `GET /api/teacher/dashboard` | `teacher.html` |
| FR-D3 .. D6 | Dynamic leaderboard, filters, descending, rank at query time | `vw_Leaderboard` with `RANK() OVER (PARTITION BY ExamID ORDER BY Score DESC)` | `GET /api/leaderboard?exam_id=&subject_id=` | `leaderboard.html` |
| FR-D7 | Exclude incomplete attempts | view reads only `Submitted`/`TimedOut` | n/a | n/a |
| FR-D8 | Refresh when results change | no stored rank; expired attempts finalised before ranking | each request | reload/filter |

### 4.7 Data integrity
| ID | Mechanism |
|---|---|
| FR-I1 | Primary key on every table, composite PKs on `ExamQuestion`, `StudentAnswer` |
| FR-I2 | Foreign keys everywhere (see `03-database-design.md`) |
| FR-I3 | `FK_Exam_Teacher`, `FK_Exam_Subject` |
| FR-I4 | `FK_Attempt_Student`, `FK_Attempt_Exam` |
| FR-I5 | `FK_SA_Attempt`, `FK_SA_Question`, `FK_SA_QuestionOption` |
| FR-I6 | Composite FK to `AnswerOption(QuestionID, OptionID)` |
| FR-I7 | `sp_FinalizeAttempt` runs in `BEGIN TRY / BEGIN TRAN ... COMMIT / ROLLBACK` with `XACT_ABORT ON` |

## 5. Business rules decided during design (the proposal left these open)
| Rule | Decision |
|---|---|
| Tie policy for leaderboard | `RANK()`: equal scores share a rank and the next is skipped (1, 2, 2, 4). Display order inside a tie: earlier submission first |
| Several attempts per student | `Exam.MaxAttempts` (default 1). Leaderboard uses each student's **best** attempt |
| Timed-out attempt | Auto-submitted by the server at the deadline, graded with whatever was saved, status `TimedOut`, counted in leaderboard |
| Question edited after use | Options and exam question list are locked once any attempt exists; question can be *retired* instead |
| Deleting a used question | Retired (soft delete) so history stays valid |
| Deleting a teacher who owns data | Disabled instead of deleted |
| Result release | `Immediate`, `AfterClose` (after the exam window ends) or `ScoreOnly` |
| Subject per teacher | Exactly one (as in proposal). Several teachers may share a subject |

## 6. Non-functional requirements
| Area | Requirement | How it is met |
|---|---|---|
| Security | Hashed passwords, RBAC, private results | bcrypt (cost 12), JWT, per-router role check, ownership checks, login throttle (5 failures / 5 min) |
| Integrity | Rules enforced in the database, not only in the UI | Section 4.7 |
| Reliability | No half-graded results | One transaction per grading |
| Usability | Timer, saved state, clear status | Server-synchronised timer, "Saved" indicator, confirmation before submit |
| Performance | Indexed lookups | FK and leaderboard indexes; typical page load issues 1-4 queries |
| Maintainability | Distinct related tables, scripts re-runnable | `database/run_all.ps1` rebuilds everything |
| Accessibility | Keyboard and screen reader basics | Labels, `aria-live`, focus outlines, reduced-motion support, light/dark themes |

## 7. Out of scope / future
Essay questions, proctoring, payment, LMS integration, question shuffling, CSV import/export, e-mail notifications, SQL Agent based job (Express edition has none, a small background loop is used instead).

## 8. Risks
| Risk | Mitigation |
|---|---|
| Student's clock is wrong | Timer is driven by server-reported remaining seconds; deadline stored in the database |
| Two browsers start an attempt together | Filtered unique index allows one open attempt per student per exam |
| Teacher edits a question mid-exam | Trigger and procedure lock questions used by attempted exams |
| Demo laptop has no network | App has no external CDN dependencies |
