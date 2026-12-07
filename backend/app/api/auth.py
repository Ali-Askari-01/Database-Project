from fastapi import APIRouter, Depends, Request

from ..core.container import Container
from ..domain.accounts import CurrentUser
from .deps import current_user, get_container
from .schemas import LoginIn, PasswordChangeIn, ProfileIn, RegisterIn

router = APIRouter(prefix="/api/auth", tags=["auth"])


@router.post("/register", status_code=201)
def register(body: RegisterIn, request: Request, c: Container = Depends(get_container)):
    """FR-A1: students self-register. Teachers and admins are created by an Admin."""
    return c.auth.register(body, request.client.host if request.client else "unknown")


@router.post("/login")
def login(body: LoginIn, request: Request, c: Container = Depends(get_container)):
    """FR-A2: authenticate and identify the role (role optional: Student, Teacher, Admin tried in turn)."""
    return c.auth.login(body, request.client.host if request.client else "unknown")


@router.get("/demo-accounts")
def demo_accounts(c: Container = Depends(get_container)):
    """Sign-in hints for development. Returns enabled=false outside APP_ENV=dev."""
    return c.auth.demo_accounts()


@router.get("/me")
def me(user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    return c.auth.profile(user)


@router.put("/me")
def update_me(body: ProfileIn, user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    """FR-A4: users may change their own name and e-mail only."""
    return c.auth.update_profile(user, body.name, body.email)


@router.post("/change-password")
def change_password(body: PasswordChangeIn, user: CurrentUser = Depends(current_user), c: Container = Depends(get_container)):
    c.auth.change_password(user, body.current_password, body.new_password)
    return {"ok": True}

