import asyncio
import logging
from contextlib import asynccontextmanager
from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from .api import admin, auth, shared, student, teacher
from .core.container import app_context
from .core.errors import install_handlers
from .middleware import SecurityHeaders

log = logging.getLogger("oems")
FRONTEND = Path(__file__).resolve().parents[2] / "frontend"


def _sweep() -> None:
    db = app_context().database.open()
    try:
        db.run("EXEC dbo.sp_FinalizeExpired")
    finally:
        db.close()


@asynccontextmanager
async def lifespan(app: FastAPI):
    """SQL Server Express has no SQL Agent, so a small loop auto-submits timed-out attempts (FR-X9)."""
    interval = app_context().settings.finalize_interval_seconds

    async def loop():
        while True:
            await asyncio.sleep(interval)
            try:
                await asyncio.to_thread(_sweep)
            except Exception as exc:                      # the sweeper must never die
                log.warning("expiry sweep failed: %s", exc)
    task = asyncio.create_task(loop())
    yield
    task.cancel()


def create_app() -> FastAPI:
    settings = app_context().settings
    app = FastAPI(title="OEMS - Online Examination Management System", version="2.0.0", lifespan=lifespan,
                  docs_url="/docs" if settings.is_dev else None, redoc_url=None,
                  openapi_url="/openapi.json" if settings.is_dev else None,
                  description="Role-based exam platform backed by SQL Server. See docs/04-api-spec.md.")
    app.add_middleware(SecurityHeaders)
    install_handlers(app)

    @app.get("/api/health", tags=["system"])
    def health():
        db = app_context().database.open()
        try:
            row = db.one("SELECT DB_NAME() AS DatabaseName, SYSUTCDATETIME() AS ServerTime")
            return {"status": "ok", "database": row["database_name"], "server_time": row["server_time"]}
        finally:
            db.close()

    for r in (auth.router, admin.router, teacher.router, student.router, shared.leaderboard, shared.live):
        app.include_router(r)
    if FRONTEND.exists():                                  # same origin: no CORS needed
        app.mount("/", StaticFiles(directory=FRONTEND, html=True), name="frontend")
    return app


app = create_app()
