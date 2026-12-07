# OEMS - UI/UX Design

The visual language comes from the approved mock-ups in the proposal (soft off-white page, indigo accent, rounded white cards) and is implemented once in `frontend/css/theme.css`. Plain HTML/CSS/JS, no framework, no external fonts or CDNs, so it works offline.

## 1. Design principles
1. **One obvious next action per screen** (Start exam, Submit, Save).
2. **Never lose an answer**: each click is saved to the server immediately; the exam header shows "Saving..." / "Saved".
3. **The server owns time and truth**: countdown comes from the server; scores come from the database.
4. **Say why**: every rejected action shows the database/API message in plain language (for example "Question marks add up to 6 but the exam total is 10.").
5. **Role-specific navigation** so no one sees links they cannot use.

## 2. Design tokens
| Token | Light | Dark |
|---|---|---|
| `--bg` page | #FAFAF8 | #14141A |
| `--card` | #FFFFFF | #1D1D26 |
| `--text` / `--muted` | #1A1A18 / #6B6B66 | #ECECF1 / #9A9AA8 |
| `--accent` (primary) | #3C3489 | #8E86E6 |
| success / danger / warning / info | #0F6E56 / #993C1D / #854F0B / #1F5FA8 | lighter equivalents |
| radius / spacing | 12 px cards, 8 px controls, 16 px grid gap | same |
| type | Inter, falling back to Segoe UI / system-ui; 14 px body, 22 px page title | same |
Dark mode follows the operating-system setting.

## 3. Navigation map
```
index.html (sign in / student registration)
 ├─ Student  → student.html [Exams | History | Profile] → exam.html → result.html → leaderboard.html
 ├─ Teacher  → teacher.html (dashboard) ─ teacher-questions.html
 │                                       ─ teacher-exams.html → teacher-exam-edit.html (schedule + questions + publish)
 │                                                           → teacher-results.html
 │                                       ─ leaderboard.html
 └─ Admin    → admin.html [Overview | Subjects | Teachers | Students | Exams & activity] ─ leaderboard.html
```
The proposal's nine screens map to: 5.1 `index.html`, 5.2 `student.html`, 5.3 `teacher-questions.html`, 5.4 `teacher-exam-edit.html`, 5.5 `exam.html`, 5.6 `result.html`, 5.7 `admin.html`, 5.8 `teacher.html`, 5.9 `leaderboard.html`. Extra screens needed for a working system: `teacher-exams.html`, `teacher-results.html`.

## 4. Screens

### 4.1 Sign in / register (`index.html`)
```
            OEMS
   Online Examination Management System
 ┌──────────────────────────────────────┐
 │  Sign in │ Student registration      │
 │  Email    [______________________]   │
 │  Password [______________________]   │
 │  Sign in as [Detect automatically v] │
 │  [            Sign in             ]  │
 └──────────────────────────────────────┘
  Demo accounts: Admin · Teacher · Student   (click fills the form)
```
Registration tab adds Name and Registration number and hides the role selector. Redirects to the role's home. Inline error under the button; session-expired message after a 401.

### 4.2 Student home (`student.html`)
Four stat tiles (open now, completed, average, best). Tabs:
- **Exams:** cards with status badge (Open now / In progress / Upcoming / Completed / Closed), subject, questions, marks, duration, window, attempts used and best score. Primary button: *Start exam* or *Resume*.
- **History:** table of every attempt with status, score, percentage, grade and *View result*.
- **Profile:** edit name/e-mail, change password; registration number read-only.

### 4.3 Taking an exam (`exam.html`)
```
┌ Programming Quiz 1                         [ 19:44 ]  [Submit exam] ┐ sticky
│ Question 1 of 6 · 1 answered · Saved                                │
├─────────────────────────────────────────┬───────────────────────────┤
│ (2 marks)                [Clear answer] │  Questions                │
│ Which loop always executes once?        │  [1][2][3][4][5]          │
│  ( ) for   ( ) while   (•) do-while ... │  [6]   green = answered   │
│ [Previous]                     [Next]   │                           │
└─────────────────────────────────────────┴───────────────────────────┘
```
- Instruction page first; the timer starts only when **Begin exam** is pressed.
- Timer turns red and pulses in the last minute; at 00:00 the exam submits itself.
- Submit opens a confirmation that states how many questions are unanswered.
- Leaving the page prompts a warning; resuming returns to the same attempt with saved answers.
- Single column on small screens; the question navigator moves below.

### 4.4 Result and review (`result.html`)
Tiles: score / total, percentage, grade, rank among N. Below: per-question review (green correct option, red wrong choice, "your answer" label) **or** an explanation that the teacher released scores only / answers open after the exam closes. Timed-out attempts show a notice.

### 4.5 Teacher dashboard (`teacher.html`)
Subject title with "limited to your subject" reminder; stats (active questions, exams, open or upcoming, students assessed, average); exam table with Results and Edit/View; latest results.

### 4.6 Question bank (`teacher-questions.html`)
Search + difficulty filter + "show retired". Each question card lists its options with the correct one highlighted, how many exams use it, *Edit* and *Delete/Retire*. The dialog edits text, difficulty and 2-6 options with a radio per option for the correct one; client checks mirror the database rules (exactly one correct).

### 4.7 Exam editor (`teacher-exam-edit.html`)
Schedule card (title, open/close in local time, duration, total marks, attempts, result release policy). Question card lists the subject's questions with checkbox and marks input and a live badge **Marks 10 / 10** (amber until it matches). *Save questions* and *Publish exam / Unpublish*. A banner explains when the exam is locked because students have attempted it.

### 4.8 Exam results (`teacher-results.html`)
Stats, attempts table, and a question analysis table with a success-rate bar to spot weak questions.

### 4.9 Administration (`admin.html`)
Overview tiles plus subject and recent-exam tables; Subjects and Teachers tabs with create/edit dialogs; Students tab with enable/disable; Exams & activity tab.

### 4.10 Leaderboard (`leaderboard.html`)
Subject and exam filters; one table per exam; medals for ranks 1-3; the signed-in student's row highlighted; the tie policy printed beneath. Students see names and scores only; staff also see registration numbers.

## 5. States and feedback
| State | Treatment |
|---|---|
| Loading | Centered spinner |
| Empty | Dashed message with next step ("Create your first exam") |
| Error | Red message in the card; toast for failed actions |
| Success | Green toast (Saved, Published) |
| Destructive | Confirmation dialog stating the consequence (retire vs delete) |
| Session expired | Redirect to sign-in with a message |

## 6. Accessibility
Visible labels on every field; focus ring on all controls; `role="timer"`, `aria-live` on save status, errors and toasts; question navigator buttons carry "Question n, answered"; colour is never the only signal (badges contain text, answered buttons also exposed via aria-label); `prefers-reduced-motion` stops pulsing; contrast verified in both themes; fully keyboard operable (native inputs and buttons).

## 7. Responsive behaviour
Grids use `auto-fit`; tables scroll horizontally inside their card; top bar wraps; exam layout drops to one column below 800 px. Minimum tested width 360 px.
