from ..core.database import Db


class Repository:
    """Base class: repositories are the only code that contains SQL."""

    def __init__(self, db: Db):
        self.db = db
