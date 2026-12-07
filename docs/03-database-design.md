# OEMS - Database Design

Database: `OEMS_DB` on SQL Server 2022. Built by the numbered scripts in `database/`. The ERD source is `docs/erd.mmd` (Mermaid) and is reproduced below.

## 1. Entity-relationship diagram
```mermaid
erDiagram
    ADMIN ||--o{ SUBJECT : creates
    ADMIN ||--o{ TEACHER : creates
    SUBJECT ||--o{ TEACHER : "assigned to"
    SUBJECT ||--o{ QUESTION : classifies
    SUBJECT ||--o{ EXAM : "assessed by"
    TEACHER ||--o{ QUESTION : authors
    TEACHER ||--o{ EXAM : "responsible for"
    QUESTION ||--|{ ANSWER_OPTION : has
    EXAM ||--o{ EXAM_QUESTION : contains
    QUESTION ||--o{ EXAM_QUESTION : "reused in"
    STUDENT ||--o{ EXAM_ATTEMPT : makes
    EXAM ||--o{ EXAM_ATTEMPT : "attempted as"
    EXAM_ATTEMPT ||--o{ STUDENT_ANSWER : records
    QUESTION ||--o{ STUDENT_ANSWER : "answered in"
    ANSWER_OPTION o|--o{ STUDENT_ANSWER : selected
```
The leaderboard is **not** an entity. It is the view `vw_Leaderboard` (section 5).

## 2. Changes from the proposal ERD and the prototype
| Topic | Proposal / prototype | This design | Why |
|---|---|---|---|
| Question key | Composite `(SubID, QID)` | Surrogate `QuestionID` plus `SubjectID` column | The proposal itself allows a globally unique QID; avoids composite FKs in four tables |
| Question to exam | Prototype: `Question.ExamID` (one exam only) | `ExamQuestion(ExamID, QuestionID, Marks)` | Reuse, and per-exam marks (FR-C8) |
| Difficulty | missing in prototype | `Question.Difficulty` | FR-C3 categorisation |
| Teacher to subject | Prototype: M:N `TeacherSubject` | `Teacher.SubjectID` | Proposal: each teacher has one subject; makes scoping a simple FK |
| Result | Prototype: `Result` table | Score on `ExamAttempt`; `vw_AttemptResult` adds percentage and grade | `Percentage` and `Grade` are derivable, storing them risks inconsistency (3NF) |
| Passwords | `Password` plain | `PasswordHash` (bcrypt) | FR-A3 |
| Attempt state | `Status` text only | `Status` + `DeadlineAt` + state-machine CHECK | FR-X7, FR-X9 |
| Times | local `GETDATE()` | UTC `SYSUTCDATETIME()` | no time-zone ambiguity |
| Unanswered | not represented | `StudentAnswer.OptionID NULL` rows written at grading | complete review |

## 3. Tables
Types shown are exact. Every table has a primary key; every relationship is a foreign key.

### Admin
| Column | Type | Constraints |
|---|---|---|
| AdminID | INT IDENTITY | PK |
| Name | NVARCHAR(100) | NOT NULL |
| Email | NVARCHAR(150) | NOT NULL, UNIQUE, CHECK pattern |
| PasswordHash | VARCHAR(255) | NOT NULL |
| CreatedAt | DATETIME2(0) | DEFAULT now (UTC) |

### Subject
| Column | Type | Constraints |
|---|---|---|
| SubjectID | INT IDENTITY | PK |
| SubjectCode | VARCHAR(20) | NOT NULL, UNIQUE |
| SubjectName | NVARCHAR(100) | NOT NULL, UNIQUE |
| CreatedByAdminID | INT NULL | FK Admin, ON DELETE SET NULL |
| CreatedAt | DATETIME2(0) | default |

### Teacher
| Column | Type | Constraints |
|---|---|---|
| TeacherID | INT IDENTITY | PK |
| Name, Email, PasswordHash | as Admin | Email UNIQUE |
| SubjectID | INT | NOT NULL, FK Subject |
| IsActive | BIT | DEFAULT 1 |
| CreatedByAdminID | INT NULL | FK Admin |
| | | `UNIQUE (TeacherID, SubjectID)` is the target of composite FKs from Question and Exam |

### Student
| Column | Type | Constraints |
|---|---|---|
| StudentID | INT IDENTITY | PK |
| Name, Email, PasswordHash | as Admin | Email UNIQUE |
| RegistrationNumber | VARCHAR(50) | NOT NULL, UNIQUE |
| IsActive | BIT | DEFAULT 1 |

### Question
| Column | Type | Constraints |
|---|---|---|
| QuestionID | INT IDENTITY | PK |
| SubjectID | INT | NOT NULL, FK Subject |
| TeacherID | INT | NOT NULL; **FK `(TeacherID, SubjectID)` to Teacher** so the author must belong to the question's subject |
| QuestionText | NVARCHAR(1000) | NOT NULL, not blank |
| Difficulty | VARCHAR(10) | CHECK in (Easy, Medium, Hard), default Medium |
| IsActive | BIT | DEFAULT 1 (0 = retired) |

### AnswerOption
| Column | Type | Constraints |
|---|---|---|
| OptionID | INT IDENTITY | PK |
| QuestionID | INT | FK Question, ON DELETE CASCADE |
| OptionText | NVARCHAR(500) | NOT NULL, not blank |
| IsCorrect | BIT | DEFAULT 0 |
| | | `UNIQUE (QuestionID, OptionID)` target of FK from StudentAnswer; filtered unique index `UX_AnswerOption_OneCorrect (QuestionID) WHERE IsCorrect = 1` |

### Exam
| Column | Type | Constraints |
|---|---|---|
| ExamID | INT IDENTITY | PK |
| Title | NVARCHAR(150) | NOT NULL, not blank |
| SubjectID, TeacherID | INT | **FK `(TeacherID, SubjectID)` to Teacher**, FK Subject |
| StartTime, EndTime | DATETIME2(0) | CHECK `EndTime > StartTime AND window >= DurationMinutes` |
| DurationMinutes | INT | CHECK 1..600 |
| TotalMarks | INT | CHECK > 0 |
| MaxAttempts | INT | CHECK 1..10, default 1 |
| ResultRelease | VARCHAR(12) | CHECK in (Immediate, AfterClose, ScoreOnly) |
| Status | VARCHAR(10) | CHECK in (Draft, Published) |

### ExamQuestion (M:N Exam - Question)
| Column | Type | Constraints |
|---|---|---|
| ExamID | INT | FK Exam ON DELETE CASCADE, part of PK |
| QuestionID | INT | FK Question, part of PK |
| Marks | INT | CHECK > 0 |
| SortOrder | INT | display order |

### ExamAttempt
| Column | Type | Constraints |
|---|---|---|
| AttemptID | INT IDENTITY | PK |
| StudentID, ExamID | INT | FK Student, FK Exam |
| AttemptNo | INT | `UNIQUE (StudentID, ExamID, AttemptNo)` |
| StartedAt | DATETIME2(0) | default now |
| DeadlineAt | DATETIME2(0) | CHECK `> StartedAt` |
| SubmittedAt, Score | NULL | filled at grading |
| Status | VARCHAR(10) | CHECK in (InProgress, Submitted, TimedOut) |
| | | **State machine CHECK:** `InProgress` means no SubmittedAt and no Score; a final status requires both |
| | | Filtered unique index `UX_Attempt_OneOpen (StudentID, ExamID) WHERE Status = 'InProgress'` |

### StudentAnswer
| Column | Type | Constraints |
|---|---|---|
| AttemptID | INT | FK ExamAttempt ON DELETE CASCADE, part of PK |
| QuestionID | INT | FK Question, part of PK |
| OptionID | INT NULL | NULL = unanswered |
| IsCorrect | BIT NULL | set at grading |
| | | **Composite FK `(QuestionID, OptionID)` to AnswerOption(QuestionID, OptionID)** |

## 4. Normalisation
- **1NF:** all columns atomic; the repeating group "options of a question" is its own table.
- **2NF:** in composite-key tables (`ExamQuestion`, `StudentAnswer`) every non-key column depends on the whole key (`Marks` depends on exam *and* question; `OptionID` depends on attempt *and* question).
- **3NF:** no transitive dependencies. Percentage, grade, rank, totals and counters are *not* stored; they are computed in views. The only intentionally stored derived value is `ExamAttempt.Score`, required by the proposal (FR-R4) and written exclusively by the grading procedure inside the same transaction that sets the status.
- `Question.SubjectID` and `Teacher.SubjectID` are not redundant: the composite FK makes the database guarantee they agree.

## 5. Integrity rules and how each is enforced
| Rule | Mechanism |
|---|---|
| Exactly one correct option per question | At most one: filtered unique index. At least one: `sp_SaveQuestion` (only write path) and `trg_ExamQuestion_Validate` (checked again when a question joins an exam) |
| Option belongs to the answered question | Composite FK `FK_SA_QuestionOption` |
| Question belongs to the exam's subject | Trigger `trg_ExamQuestion_Validate` |
| Teacher can author/schedule only for their subject | Composite FKs `FK_Question_Teacher`, `FK_Exam_Teacher` |
| Question has >= 2 options and is active before use in an exam | Same trigger |
| Marks add up to exam total | `sp_SetExamPublished` (publish is the gate students cannot pass without it) |
| Exam window and duration sensible | `CK_Exam_Window`, `CK_Exam_Duration` |
| One open attempt per student per exam | `UX_Attempt_OneOpen` |
| Attempts limited | `sp_StartAttempt` compares count with `MaxAttempts` |
| Cannot answer after the deadline or submission | `sp_SaveAnswer` (5 s grace) |
| Cannot submit twice | `sp_SubmitAttempt` + `CK_Attempt_State` |
| Final attempt always has a score | `CK_Attempt_State` |
| Graded history frozen | `trg_AnswerOption_Lock`, `trg_ExamQuestion_Validate/LockDelete`, `trg_Exam_Lock`, check in `sp_SaveQuestion` |
| Used question cannot vanish | FK from `ExamQuestion`; `sp_DeleteQuestion` retires instead |
| Unique e-mail and registration number | UNIQUE constraints |
| Application cannot write scores directly | `DENY` on tables to `oems_app_role` |

## 6. Indexes
| Index | Purpose |
|---|---|
| `IX_Teacher_Subject`, `IX_Question_Subject (SubjectID, IsActive)`, `IX_Option_Question`, `IX_Exam_Subject_Start`, `IX_EQ_Question`, `IX_SA_Question` | FK columns, teacher dashboard and question bank filters |
| `IX_Attempt_Student (StudentID, ExamID) INCLUDE (Status, Score, SubmittedAt)` | student history |
| `IX_Attempt_Leaderboard (ExamID, Status, Score DESC) INCLUDE (StudentID, SubmittedAt)` | leaderboard sort and filter |
| `IX_Attempt_Expiry (DeadlineAt) WHERE Status='InProgress'` | cheap scan for timed-out attempts |
| `UX_AnswerOption_OneCorrect`, `UX_Attempt_OneOpen` | integrity (filtered unique) |

## 7. Views and function
| Object | Description |
|---|---|
| `fn_Grade(pct)` | A+ >= 90, A >= 80, B >= 70, C >= 60, D >= 50, else F |
| `vw_AttemptResult` | Finished attempts with student, exam, subject, percentage, grade |
| `vw_Leaderboard` | Best attempt per student per exam (`ROW_NUMBER`), ranked with `RANK() OVER (PARTITION BY ExamID ORDER BY Score DESC)`. Filter by `ExamID` or `SubjectID` |
| `vw_ExamStats` | Per exam: question count, participants, average, high/low, passes |
| `vw_AdminSummary` | One row of live system counters |

**Leaderboard query used by the API** (proposal section 6.2 made concrete):
```sql
SELECT [Rank], StudentName, Score, TotalMarks, Percentage, Grade
FROM dbo.vw_Leaderboard
WHERE ExamID = @ExamID            -- or SubjectID = @SubjectID
ORDER BY [Rank], SubmittedAt;
```

## 8. Stored procedures
| Procedure | Role |
|---|---|
| `sp_StartAttempt(@StudentID, @ExamID)` | Validates publish state, window, attempts; creates or resumes attempt; sets `DeadlineAt` |
| `sp_SaveAnswer(@AttemptID, @StudentID, @QuestionID, @OptionID)` | Ownership, state, deadline, question-in-exam, option-in-question; upsert; `NULL` clears |
| `sp_SubmitAttempt(@AttemptID, @StudentID)` | Ownership and state; chooses `Submitted` / `TimedOut`; calls finalise |
| `sp_FinalizeAttempt(@AttemptID, @FinalStatus)` | **Transaction:** fill unanswered, mark correctness, sum marks, write score/status |
| `sp_FinalizeExpired(@StudentID NULL, @FinalizedCount OUTPUT)` | Auto-submit every overdue attempt |
| `sp_SaveQuestion(...,@OptionsJson)` | Create/update question and options atomically with `OPENJSON` |
| `sp_DeleteQuestion` | Delete if unused else retire |
| `sp_SetExamQuestions(@ExamID,@TeacherID,@QuestionsJson)` | Replace an exam's question list atomically |
| `sp_SetExamPublished(@ExamID,@TeacherID,@Publish)` | Publish after validating count and marks sum; unpublish if no attempts |

Errors are raised with `THROW 5xxxx, N'OEMS:<http status>|<message>', 1`, which the API maps to HTTP responses.

## 9. Triggers
| Trigger | Fires on | Purpose |
|---|---|---|
| `trg_ExamQuestion_Validate` | INSERT/UPDATE `ExamQuestion` | subject match, active, >= 2 options, exactly 1 correct, exam not attempted |
| `trg_ExamQuestion_LockDelete` | DELETE `ExamQuestion` | question list locked after first attempt |
| `trg_AnswerOption_Lock` | INSERT/UPDATE/DELETE `AnswerOption` | options frozen once an attempted exam used the question |
| `trg_Exam_Lock` | UPDATE `Exam` | subject, teacher, marks, duration, attempt limit frozen after first attempt |

## 10. Database security
`05_security.sql` creates `oems_app_role`: `SELECT` and `EXECUTE` on the schema, `INSERT/UPDATE/DELETE` on master-data tables (Admin, Subject, Teacher, Student, Exam), and `DENY INSERT/UPDATE/DELETE` on `Question`, `AnswerOption`, `ExamQuestion`, `ExamAttempt`, `StudentAnswer`. The procedures own those writes through ownership chaining (same owner `dbo`). A login-less user `oems_demo_app` in that role is used by `99_queries_demo.sql` (test A13) to prove a direct `UPDATE ExamAttempt SET Score = 10` is refused. In local development the API connects with Windows authentication as an administrator; in a shared deployment connect as a login mapped to this role.

## 11. Sample DDL / DML / DQL
Full scripts: `database/01_schema.sql` (DDL), `04_procedures.sql` (programmability), `06_seed.sql` (DML through the procedures), `99_queries_demo.sql` (DQL: leaderboard, dashboards, multi-table joins, `GROUP BY ... HAVING`, `NOT EXISTS`).

```sql
-- DML through the real workflow: start, answer, submit
EXEC dbo.sp_StartAttempt  @StudentID = 4, @ExamID = 2;
EXEC dbo.sp_SaveAnswer    @AttemptID = 10, @StudentID = 4, @QuestionID = 6, @OptionID = 22;
EXEC dbo.sp_SubmitAttempt @AttemptID = 10, @StudentID = 4;

-- DQL: hardest questions
SELECT q.QuestionID, LEFT(q.QuestionText, 60) AS Q, COUNT(*) AS Answered,
       CAST(100.0 * SUM(CAST(sa.IsCorrect AS INT)) / COUNT(*) AS DECIMAL(5,1)) AS PctCorrect
FROM dbo.StudentAnswer sa JOIN dbo.Question q ON q.QuestionID = sa.QuestionID
GROUP BY q.QuestionID, q.QuestionText HAVING COUNT(*) >= 2 ORDER BY PctCorrect;
```

## 12. Seed data
1 admin, 3 subjects (one without a teacher), 2 teachers, 5 students, 16 questions (64 options), 5 exams (a finished one with a tie on the leaderboard, two open, one upcoming, one draft), 8 graded attempts. All accounts use password `Password@123`.


## 13. Update (round 2)
- New tables: `Setting` (pass mark, answer grace seconds), `GradeBand` (grade thresholds), `ChangeCounter` (live-sync version per scope). `fn_Grade` and the views read these tables, so no business constant is hard-coded.
- New column `PasswordChangedAt` on Admin/Teacher/Student (session invalidation).
- Triggers `trg_Live_<Table>` (8) bump `ChangeCounter` when catalog, exams or attempts change.
- Script layout: `01_schema`, `02_constraints_triggers`, `03_views`, `04_proc_attempts`, `04_proc_questions`, `04_proc_exams`, `05_security`, `07_live_sync`, `08_seed`, `09_verify` (38 automated checks), `99_queries_demo` (14 behaviour tests). See `10-database-verification-checklist.md`.
- Tables with triggers cannot use `INSERT ... OUTPUT` without `INTO`; the repositories use a table variable.
