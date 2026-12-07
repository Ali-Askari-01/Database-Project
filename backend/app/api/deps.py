import jwt
from fastapi import Depends
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from ..core.container import Container, app_context
from ..core.errors import AppError, forbidden
from ..domain.accounts import CurrentUser

bearer = HTTPBearer(auto_error=False)


def get_container():
    ctx = app_context()
    db = ctx.database.open()
    try:
        yield Container(ctx, db)
    finally:
        db.close()


def current_user(creds: HTTPAuthorizationCredentials | None = Depends(bearer),
                 c: Container = Depends(get_container)) -> CurrentUser:
    if creds is None:
        raise AppError(401, "Sign in required.")
    try:
        user = c.auth.authenticate(creds.credentials)
    except (jwt.PyJWTError, KeyError, ValueError):
        raise AppError(401, "Your session has expired. Please sign in again.")
    if user is None:
        raise AppError(401, "This account no longer exists or is disabled.")
    return user


def require_role(*roles: str):
    def checker(user: CurrentUser = Depends(current_user)) -> CurrentUser:
        if user.role not in roles:
            raise forbidden()
        return user
    return checker
