"""Endpoints open to every signed-in role: leaderboard and live-change counters."""
from fastapi import APIRouter, Depends, Query

from ..core.container import Container
from ..domain.accounts import CurrentUser
from .deps import current_user, get_container

leaderboard = APIRouter(prefix="/api/leaderboard", tags=["leaderboard"])
live = APIRouter(prefix="/api/live", tags=["live"])


@leaderboard.get("")
def get_leaderboard(exam_id: int | None = None, subject_id: int | None = None, limit: int = Query(100, ge=1, le=500),
                    user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    """FR-D3..D8: a query over vw_Leaderboard, filterable by exam and/or subject."""
    return c.report_service.leaderboard(user, exam_id, subject_id, limit)


@leaderboard.get("/filters")
def filters(user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    return c.report_service.filters(user)


@live.get("/version")
def version(user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    """Change counters bumped by database triggers. Browsers poll this to refresh when ANY device changes data."""
    return c.report_service.live_versions()
