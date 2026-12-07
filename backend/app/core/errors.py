"""One error vocabulary for the whole backend + translation of SQL Server errors."""
import logging
import re

import pyodbc
from fastapi import FastAPI, Request
from fastapi.responses import JSONResponse

log = logging.getLogger("oems")


class AppError(Exception):
    def __init__(self, status: int, detail: str):
        self.status, self.detail = status, detail


def not_found(what: str = "Record") -> AppError:
    return AppError(404, f"{what} not found.")


def forbidden(msg: str = "You do not have permission to do that.") -> AppError:
    return AppError(403, msg)


def bad_request(msg: str) -> AppError:
    return AppError(400, msg)


def conflict(msg: str) -> AppError:
    return AppError(409, msg)


_FRIENDLY = {
    "UQ_Student_Email": "That email address is already registered.",
    "UQ_Teacher_Email": "That email address is already registered.",
    "UQ_Admin_Email": "That email address is already registered.",
    "UQ_Student_Reg": "That registration number is already registered.",
    "UQ_Subject_Code": "A subject with that code already exists.",
    "UQ_Subject_Name": "A subject with that name already exists.",
    "UX_Attempt_OneOpen": "You already have an attempt in progress for this exam.",
    "CK_Exam_Window": "The end time must be after the start time and leave room for the full duration.",
    "CK_Exam_Duration": "Duration must be between 1 and 600 minutes.",
    "CK_Exam_Marks": "Total marks must be greater than zero.",
    "CK_Exam_Attempts": "Max attempts must be between 1 and 10.",
    "CK_Exam_Title": "Exam title cannot be empty.",
    "CK_Question_Text": "Question text cannot be empty.",
    "FK_Teacher_Subject": "Choose an existing subject.",
}


def translate_db_error(exc: pyodbc.Error) -> tuple[int, str]:
    msg = " ".join(str(a) for a in exc.args)
    m = re.search(r"OEMS:(\d{3})\|(.*?)(?:\s\(\d+\))", msg)       # our own THROW from a procedure/trigger
    if m:
        return int(m.group(1)), m.group(2).strip()
    c = re.search(r"(?:constraint|unique index|index) [\"']([A-Za-z0-9_]+)[\"']", msg)
    name = c.group(1) if c else ""
    if "REFERENCE constraint" in msg:
        return 409, "This record is still referenced by other data and cannot be removed."
    if "duplicate key" in msg.lower() or "UNIQUE KEY" in msg:
        return 409, _FRIENDLY.get(name, "That value already exists.")
    if "FOREIGN KEY constraint" in msg:
        return 400, _FRIENDLY.get(name, "A referenced record does not exist.")
    if "CHECK constraint" in msg:
        return 400, _FRIENDLY.get(name, "The value was rejected by a database rule.")
    if "permission was denied" in msg.lower():
        return 403, "The database denied this operation."
    if any(k in msg for k in ("08001", "08S01", "28000", "HYT00", "Login failed", "Cannot open database")):
        return 503, "The database is unavailable. Check that SQL Server is running."
    return 500, "Unexpected database error."


def is_reference_conflict(exc: pyodbc.Error) -> bool:
    return "REFERENCE constraint" in " ".join(str(a) for a in exc.args)


def install_handlers(app: FastAPI) -> None:
    @app.exception_handler(AppError)
    async def _app_error(_: Request, exc: AppError):
        return JSONResponse(status_code=exc.status, content={"detail": exc.detail})

    @app.exception_handler(pyodbc.Error)
    async def _db_error(request: Request, exc: pyodbc.Error):
        status, message = translate_db_error(exc)
        if status >= 500:
            log.error("database error on %s %s: %s", request.method, request.url.path, exc)
        return JSONResponse(status_code=status, content={"detail": message})

    @app.exception_handler(Exception)
    async def _unexpected(request: Request, exc: Exception):      # never leak internals
        log.exception("unhandled error on %s %s", request.method, request.url.path)
        return JSONResponse(status_code=500, content={"detail": "Something went wrong on the server."})
