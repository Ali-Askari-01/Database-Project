import datetime as dt

from ..core.config import Settings
from ..core.errors import AppError, bad_request
from ..core.security import LoginThrottle, PasswordHasher, TokenService
from ..domain.accounts import KINDS, LOGIN_ORDER, CurrentUser
from ..repositories.users import UserRepository


class AuthService:
    """Registration, sign-in, profile (FR-A1..A4)."""

    def __init__(self, users: UserRepository, hasher: PasswordHasher, tokens: TokenService,
                 throttle: LoginThrottle, register_throttle: LoginThrottle, settings: Settings):
        self.users, self.hasher, self.tokens, self.throttle, self.settings = users, hasher, tokens, throttle, settings
        self.register_throttle = register_throttle

    def register(self, body, client_ip: str) -> dict:
        if self.register_throttle.blocked(client_ip):
            raise AppError(429, "Too many registrations from this address. Try again later.")
        self.register_throttle.failure(client_ip)             # every attempt counts, successful or not
        row = self.users.create_student(body.name.strip(), body.email.lower(), self.hasher.hash(body.password),
                                        body.registration_number.strip())
        return self._session(row, "Student")

    def login(self, body, client_ip: str) -> dict:
        email = body.email.strip().lower()
        key = f"{email}|{client_ip}"
        if self.throttle.blocked(key):
            raise AppError(429, "Too many failed attempts. Try again in a few minutes.")
        for role in ([body.role] if body.role else LOGIN_ORDER):
            row = self.users.find_by_email(KINDS[role], email)
            if row is None:
                self.hasher.burn_time()
            elif self.hasher.verify(body.password, row["password_hash"]):
                if not row["is_active"]:
                    raise AppError(403, "This account has been disabled. Contact the administrator.")
                self.throttle.success(key)
                return self._session(row, role)
        self.throttle.failure(key)
        raise AppError(401, "Incorrect email or password.")

    def profile(self, user: CurrentUser) -> dict:
        kind = KINDS[user.role]
        return kind.public(self.users.find_active(kind, user.id))

    def update_profile(self, user: CurrentUser, name: str, email: str) -> dict:
        kind = KINDS[user.role]
        self.users.update_profile(kind, user.id, name.strip(), email.lower())
        return self.profile(user)

    def change_password(self, user: CurrentUser, current: str, new: str) -> None:
        kind = KINDS[user.role]
        stored = self.users.password_hash(kind, user.id)
        if not stored or not self.hasher.verify(current, stored):
            raise bad_request("Current password is incorrect.")
        self.users.set_password(kind, user.id, self.hasher.hash(new))

    def demo_accounts(self) -> dict:
        """Sign-in hints, available in dev only (never in prod)."""
        if not self.settings.is_dev or not self.settings.demo_password:
            return {"enabled": False, "accounts": []}
        return {"enabled": True, "password": self.settings.demo_password, "accounts": self.users.demo_accounts()}

    def authenticate(self, token: str) -> CurrentUser | None:
        """Token -> live account (re-read from the database on every request)."""
        user_id, role, issued_at = self.tokens.read(token)
        kind = KINDS.get(role)
        row = self.users.find_active(kind, user_id) if kind else None
        if not row:
            return None
        changed = row.get("password_changed_at")           # a password change ends every older session
        if changed and issued_at < int(dt.datetime.fromisoformat(changed.rstrip("Z")).replace(tzinfo=dt.timezone.utc).timestamp()):
            return None
        return CurrentUser(id=row["id"], role=role, name=row["name"], email=row["email"], subject_id=row.get("subject_id"))

    def _session(self, row: dict, role: str) -> dict:
        return {"access_token": self.tokens.issue(row["id"], role), "token_type": "bearer",
                "user": KINDS[role].public(row)}

