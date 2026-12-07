# OEMS - Setup and Demo Guide

## 1. Requirements
- Windows with **SQL Server 2022** (Express is fine) running as `localhost\SQLEXPRESS`, and `sqlcmd` on the PATH
- **ODBC Driver 18 (or 17) for SQL Server**
- **Python 3.11+**
- A Windows account that can create databases on the instance (the default administrator works)

## 2. One-time setup
```powershell
cd "C:\Users\Computer House\Desktop\Database"

# 1. backend environment
python -m venv backend\.venv
backend\.venv\Scripts\python -m pip install -r backend\requirements.txt

# 2. configuration (defaults already match localhost\SQLEXPRESS + Windows authentication)
copy backend\.env.example backend\.env   # then set JWT_SECRET and DEMO_PASSWORD (dev only)

# 3. build the database (drops and recreates OEMS_DB, loads demo data, runs the 14 integrity tests)
powershell -ExecutionPolicy Bypass -File database\run_all.ps1
```
If your instance has another name pass it: `database\run_all.ps1 -Server "localhost"`, and set `DB_SERVER` in `backend\.env`.
If you only use a SQL login, set `DB_USER` and `DB_PASSWORD` in `.env` (and grant the user the role `oems_app_role`, or `db_owner` for a classroom demo).

## 3. Run
```powershell
powershell -ExecutionPolicy Bypass -File tools\start_server.ps1
```
The script prints the local link and the LAN link for other devices. Open **http://localhost:8000** (the UI) and **http://localhost:8000/docs** (API, dev only). To let phones/other laptops connect, allow the port once as Administrator: `New-NetFirewallRule -DisplayName "OEMS 8000" -Direction Inbound -Protocol TCP -LocalPort 8000 -Profile Private -Action Allow`.

## 4. Demo accounts (password `Password@123`)
| Role | E-mail | Notes |
|---|---|---|
| Admin | `admin@oems.edu` | |
| Teacher | `codd@oems.edu` | Database Systems |
| Teacher | `ada@oems.edu` | Programming Fundamentals |
| Student | `abbas@student.oems.edu` (and `askari@`, `zaidi@`, `sara@`, `hamza@` ...) | `10862` etc. |
The sign-in page has one-click demo links.

## 5. Showing the database and the app are in sync
Keep SSMS / Azure Data Studio or this command open next to the browser:
```powershell
sqlcmd -S "localhost\SQLEXPRESS" -E -C -d OEMS_DB -W -Q "SELECT AttemptID, StudentID, ExamID, Status, Score FROM ExamAttempt ORDER BY AttemptID DESC"
sqlcmd -S "localhost\SQLEXPRESS" -E -C -d OEMS_DB -W -Q "SELECT [Rank], StudentName, Score FROM vw_Leaderboard WHERE ExamID = 1 ORDER BY [Rank]"
```
Do an action in the browser (answer a question, submit, publish an exam, add a subject) and re-run the query to show the change.

## 6. Tests
```powershell
backend\.venv\Scripts\python -m pytest backend/tests -q        # 14 API tests
powershell -ExecutionPolicy Bypass -File database\run_all.ps1  # 14 database tests + demo queries
```
To restore clean demo data after testing: `database\run_all.ps1 -SkipDemo`.

## 7. Suggested 10-minute demo order
1. Slide: problem and architecture (`00`, `02` section 1).
2. SQL: run `run_all.ps1`, point at the PASS lines (constraints, triggers, least privilege).
3. UI as **Student**: open exam, answer, reload (resume), submit, result and rank.
4. SQL: show the new `ExamAttempt`/`StudentAnswer` rows and the leaderboard view.
5. UI as **Teacher**: question bank, exam builder with marks mismatch error then publish; results with question analysis.
6. UI as **Admin**: dashboard counters, create subject/teacher, the "still referenced" error.
7. Security: `/docs` unauthorised call returns 401; student token on admin route returns 403.

## 8. Troubleshooting
| Symptom | Fix |
|---|---|
| `503 The database is unavailable` | Start the `SQL Server (SQLEXPRESS)` service; check `DB_SERVER` |
| `Data source name not found` | Install ODBC Driver 18 or set `DB_DRIVER=ODBC Driver 17 for SQL Server` |
| `CREATE INDEX failed ... QUOTED_IDENTIFIER` | Run SQL scripts with `sqlcmd -I` (the runner already does) |
| Login says session expired immediately | Clear `JWT_SECRET` changes between restarts: keep it constant in `.env` |
| Port in use | Use `--port 8001` |
| Everything redirects to sign-in | Sessions live in the browser tab (`sessionStorage`); sign in again after opening a new tab |

## 9. Folder guide
```
docs/       all planning documents + erd.mmd
database/   numbered SQL scripts + run_all.ps1
backend/    FastAPI app (app/), tests (tests/), requirements, .env.example
frontend/   static UI served by FastAPI
legacy/     original prototype pages (reference only, not used)
```

## 10. Extra checks
```powershell
powershell -ExecutionPolicy Bypass -File tools\check_size.ps1                       # no file over 300 lines
sqlcmd -S "localhost\SQLEXPRESS" -E -C -I -b -d OEMS_DB -i database\09_verify.sql   # 38 database checks
```
Demo accounts are shown on the sign-in page only when `APP_ENV=dev`; the password is `DEMO_PASSWORD` in `backend\.env` (seed data uses `Password@123`).
