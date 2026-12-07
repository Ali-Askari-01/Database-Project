"""SQL Server access. `Database` is the factory; `Db` is one request's connection.
Only parameterised T-SQL is ever executed."""
import datetime as dt
import decimal
import re

import pyodbc

from .config import Settings


def _snake(name: str) -> str:
    return re.sub(r"(?<=[a-z0-9])(?=[A-Z])", "_", name).lower()


def _value(v):
    if isinstance(v, dt.datetime):
        return v.isoformat() + "Z"           # all stored times are UTC
    if isinstance(v, decimal.Decimal):
        return float(v)
    return v


class Db:
    """Thin wrapper over one autocommit connection (stored procedures own their transactions)."""

    def __init__(self, conn: pyodbc.Connection):
        self._conn = conn

    def _execute(self, sql: str, params: tuple):
        cur = self._conn.cursor()
        cur.execute(sql, params)
        return cur

    def all(self, sql: str, *params) -> list[dict]:
        cur = self._execute(sql, params)
        try:
            while cur.description is None:       # skip row-count results
                if not cur.nextset():
                    return []
            cols = [_snake(c[0]) for c in cur.description]
            return [{c: _value(v) for c, v in zip(cols, row)} for row in cur.fetchall()]
        finally:
            cur.close()

    def one(self, sql: str, *params) -> dict | None:
        rows = self.all(sql, *params)
        return rows[0] if rows else None

    def run(self, sql: str, *params) -> int:
        cur = self._execute(sql, params)
        try:
            return cur.rowcount
        finally:
            cur.close()

    def close(self) -> None:
        self._conn.close()


class Database:
    """Connection factory (one connection per request, ODBC pooling underneath)."""

    def __init__(self, settings: Settings):
        s = settings
        parts = [f"DRIVER={{{s.db_driver}}}", f"SERVER={s.db_server}", f"DATABASE={s.db_name}",
                 "TrustServerCertificate=yes", "Encrypt=no"]
        parts += [f"UID={s.db_user}", f"PWD={s.db_password}"] if s.db_user else ["Trusted_Connection=yes"]
        self._dsn = ";".join(parts)

    def open(self) -> Db:
        return Db(pyodbc.connect(self._dsn, autocommit=True, timeout=10))


def to_utc_naive(d: dt.datetime) -> dt.datetime:
    if d.tzinfo is not None:
        d = d.astimezone(dt.timezone.utc).replace(tzinfo=None)
    return d.replace(microsecond=0)
