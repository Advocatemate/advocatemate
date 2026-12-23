"""The database allows few connections, so each process must have exactly one, fixed-size pool."""

import time
from concurrent.futures import ThreadPoolExecutor

from app.core.config import get_settings
from app.db import session


def test_first_requests_at_once_share_one_connection_pool(monkeypatch):
    made = []
    real = session.create_engine

    def slow_create(*a, **k):
        time.sleep(0.05)
        made.append(k)
        return real("postgresql+psycopg://u:p@localhost/none", **k)

    monkeypatch.setattr(session, "_engine", None)
    monkeypatch.setattr(session, "_SessionLocal", None)
    monkeypatch.setattr(session, "create_engine", slow_create)
    monkeypatch.setattr(get_settings(), "database_url", "postgresql+psycopg://u:p@localhost/none")
    with ThreadPoolExecutor(8) as ex:
        engines = list(ex.map(lambda _: session.get_engine(), range(8)))
    assert len(made) == 1 and len({id(e) for e in engines}) == 1
    assert (made[0]["pool_size"], made[0]["max_overflow"]) == (get_settings().db_pool_size, 0)
