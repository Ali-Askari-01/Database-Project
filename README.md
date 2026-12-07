# OEMS - Online Examination Management System

CS/CE 355/373 Database Systems - Group 10. HTML/CSS/JS frontend, FastAPI backend, SQL Server database.

```powershell
python -m venv backend\.venv
backend\.venv\Scripts\python -m pip install -r backend\requirements.txt
copy backend\.env.example backend\.env
powershell -ExecutionPolicy Bypass -File database\run_all.ps1        # builds OEMS_DB, seeds, runs integrity tests
powershell -ExecutionPolicy Bypass -File tools\start_server.ps1
```
Open http://localhost:8000 (UI) or http://localhost:8000/docs (API). Demo accounts use password `Password@123` (see `docs/08-setup-and-demo-guide.md`).

| Read this | For |
|---|---|
| [docs/00-executive-summary.md](docs/00-executive-summary.md) | One-page overview |
| [docs/01-PRD.md](docs/01-PRD.md) | Requirements and traceability to tables, endpoints and screens |
| [docs/02-TRD.md](docs/02-TRD.md) | Architecture, security, transactions |
| [docs/03-database-design.md](docs/03-database-design.md) | ERD, schema, constraints, procedures |
| [docs/04-api-spec.md](docs/04-api-spec.md) | Every endpoint |
| [docs/05-uiux-design.md](docs/05-uiux-design.md) | Screens and design system |
| [docs/06-test-plan.md](docs/06-test-plan.md) | Tests and results |
| [docs/07-implementation-roadmap.md](docs/07-implementation-roadmap.md) | Status, team split, remaining work |
| [docs/08-setup-and-demo-guide.md](docs/08-setup-and-demo-guide.md) | Setup, demo script, troubleshooting |
| [docs/09-refactor-and-audit-plan.md](docs/09-refactor-and-audit-plan.md) | Round-2 plan written before the refactor |
| [docs/10-database-verification-checklist.md](docs/10-database-verification-checklist.md) | 38-point database checklist and sync proof |
| [docs/11-security-and-audit-report.md](docs/11-security-and-audit-report.md) | Security findings, fixes, open risks |
| [docs/12-production-implementation-plan.md](docs/12-production-implementation-plan.md) | Path to production, multi-device setup |

`legacy/` holds the original prototype pages for reference only.

**Security note:** the original prototype committed the SQL Server `sa` password in its `Change_pass.sql` and `db.js` files. Change that password and do not reuse those files. This project connects with Windows authentication by default and keeps settings in the git-ignored `backend/.env`.

