"""Security building blocks as small classes (injected into services)."""
import datetime as dt
import time
from collections import defaultdict, deque

import bcrypt
import jwt

from .config import Settings


class PasswordHasher:
    """bcrypt, cost 12. A dummy check equalises timing for unknown accounts."""

    def __init__(self, rounds: int = 12):
        self._rounds = rounds
        self._dummy = self.hash("not-a-real-password")

    def hash(self, plain: str) -> str:
        return bcrypt.hashpw(plain.encode("utf-8"), bcrypt.gensalt(self._rounds)).decode("ascii")

    def verify(self, plain: str, hashed: str) -> bool:
        try:
            return bcrypt.checkpw(plain.encode("utf-8"), hashed.encode("ascii"))
        except ValueError:
            return False

    def burn_time(self) -> None:
        self.verify("x", self._dummy)


class TokenService:
    """Issues and validates JWTs (HS256)."""
    ALGORITHM = "HS256"

    def __init__(self, settings: Settings):
        self._secret, self._minutes = settings.jwt_secret, settings.jwt_expire_minutes

    def issue(self, user_id: int, role: str) -> str:
        now = dt.datetime.now(dt.timezone.utc)
        return jwt.encode({"sub": str(user_id), "role": role, "iat": now,
                           "exp": now + dt.timedelta(minutes=self._minutes)}, self._secret, algorithm=self.ALGORITHM)

    def read(self, token: str) -> tuple[int, str, int]:
        """Return (user_id, role, issued_at_epoch) or raise jwt.PyJWTError / ValueError / KeyError."""
        p = jwt.decode(token, self._secret, algorithms=[self.ALGORITHM])
        return int(p["sub"]), p["role"], int(p["iat"])


class LoginThrottle:
    """Sliding-window failure counter keyed by e-mail + client address (in memory, single process)."""

    def __init__(self, max_failures: int, window_seconds: int):
        self._max, self._window = max_failures, window_seconds
        self._fails: dict[str, deque] = defaultdict(deque)

    def blocked(self, key: str) -> bool:
        q, now = self._fails[key], time.time()
        while q and now - q[0] > self._window:
            q.popleft()
        return len(q) >= self._max

    def failure(self, key: str) -> None:
        self._fails[key].append(time.time())

    def success(self, key: str) -> None:
        self._fails.pop(key, None)

