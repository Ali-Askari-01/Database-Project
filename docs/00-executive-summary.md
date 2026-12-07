# OEMS - Executive Summary

**Project:** Online Examination Management System (CS/CE 355/373 Database Systems)
**Group 10:** Syed Muhammad Ali Abbas Zaidi (11233), Syed Ali Askari Jafri (11269), Muhammad Abbas Ali (10862)
**Stack:** HTML/CSS/JavaScript, FastAPI (Python), Microsoft SQL Server 2022

## 1. The problem
Departments run quizzes on paper or generic form tools. Marking is manual, questions cannot be reused, and a student's results, the subject, the teacher and the exam are not connected anywhere. Nobody can answer "who scored what, in which exam, under which teacher" without searching several files.

## 2. The solution
OEMS keeps the whole examination process in one relational database and puts a web application on top of it:

1. The **Admin** creates subjects and teacher accounts.
2. A **Teacher** builds a question bank for their one subject and assembles exams from it, allocating marks per question.
3. A **Student** registers, starts an open exam, answers (saved automatically), and submits, or the server submits for them when the time limit ends.
4. The **database grades the attempt in a single transaction** and stores the score.
5. Students see their own results and history. Teachers see results for their subject. Admins see everything. A **leaderboard** is computed live from graded attempts and is never stored.

## 3. Why this is a *database* project
| Idea from the course | Where it shows up |
|---|---|
| ER design, 3NF | 10 base tables, no derived data stored (Result and Leaderboard tables from the prototype were removed) |
| Keys and referential integrity | PK/FK on every table; composite FKs enforce "teacher belongs to subject" and "selected option belongs to the question" |
| Constraints | CHECKs for marks, durations, e-mail, status and a state machine for attempts; filtered unique indexes |
| Triggers | Subject match for exam questions, locking of graded history |
| Stored procedures and transactions | `sp_StartAttempt`, `sp_SaveAnswer`, `sp_SubmitAttempt` (all-or-nothing grading), `sp_SaveQuestion`, `sp_SetExamQuestions`, `sp_SetExamPublished` |
| Views and window functions | `vw_Leaderboard` (RANK, ROW_NUMBER), `vw_AttemptResult`, `vw_ExamStats`, `vw_AdminSummary` |
| Indexing | Foreign-key and leaderboard sort indexes, filtered indexes |
| Security | bcrypt password hashes, role-based access, least-privilege database role that is denied direct writes to scores |

## 4. What was wrong with the starting point
The mid-level prototype stored passwords in plain text, had no token or role checks, tied each question to a single exam (so reuse was impossible), stored results in a separate table that could drift from attempts, hard-coded `examId = 1` in the UI, used `alert()` stubs for several screens, and committed the `sa` password in source files. The proposal (ERD, 11 functional requirement groups) and the code did not match. This rebuild brings all three layers into line with the proposal.

## 5. Scope
**In scope:** accounts and roles, subjects, question bank, exam scheduling, timed attempts with autosave, automatic grading, results and history, admin and teacher dashboards, derived leaderboard.
**Out of scope** (as in the proposal): payments, video proctoring, essay grading, LMS integration.

## 6. Deliverables in this repository
| Item | Location |
|---|---|
| Product requirements | `docs/01-PRD.md` |
| Technical requirements and architecture | `docs/02-TRD.md` |
| Database design with ERD | `docs/03-database-design.md` |
| API specification | `docs/04-api-spec.md` (live: `/docs`) |
| UI/UX design | `docs/05-uiux-design.md` |
| Test plan and results | `docs/06-test-plan.md` |
| Roadmap and team split | `docs/07-implementation-roadmap.md` |
| Setup and demo script | `docs/08-setup-and-demo-guide.md` |
| SQL scripts (DDL, triggers, views, procedures, security, seed, demo queries) | `database/` |
| FastAPI backend with tests | `backend/` |
| Web frontend | `frontend/` |

## 7. Result
Everything runs from two commands (build the database, start the server). 14 database integrity tests and 14 API tests pass against the real SQL Server instance, and every screen reads and writes live data, so a change made in the browser can be seen immediately with a `SELECT` in SQL Server.
