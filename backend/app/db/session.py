from __future__ import annotations

import threading
from collections.abc import Iterator
from contextlib import contextmanager

from sqlalchemy import create_engine
from sqlalchemy.engine import Engine
from sqlalchemy.orm import Session, sessionmaker

from app.core.config import get_settings

_engine: Engine | None = None
_SessionLocal: sessionmaker[Session] | None = None
_engine_lock = threading.Lock()


def get_engine() -> Engine:
    global _engine, _SessionLocal
    if _engine is None or _SessionLocal is None:
        # Several first requests can arrive at once; without the lock each would build its own connection pool.
        with _engine_lock:
            if _engine is None or _SessionLocal is None:
                s = get_settings()
                url = s.database_url
                kwargs: dict = {"pool_pre_ping": True, "future": True}
                if url.startswith("sqlite"):
                    kwargs["connect_args"] = {"check_same_thread": False}
                else:
                    # No overflow: connections opened and closed under load still count at the database while closing.
                    kwargs.update(pool_size=s.db_pool_size, max_overflow=0)
                engine = create_engine(url, **kwargs)
                _SessionLocal = sessionmaker(bind=engine, expire_on_commit=False, autoflush=False)
                _engine = engine
    return _engine


def set_engine(engine: Engine) -> None:
    """Used by tests to point the app at a dedicated database."""
    global _engine, _SessionLocal
    _engine = engine
    _SessionLocal = sessionmaker(bind=engine, expire_on_commit=False, autoflush=False)


def session_factory() -> sessionmaker[Session]:
    get_engine()
    assert _SessionLocal is not None
    return _SessionLocal


def get_db() -> Iterator[Session]:
    db = session_factory()()
    try:
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()


def release_connection(db: Session) -> None:
    """Commit and give the connection back before a slow upstream call; the session takes one again when next
    used. Without this, requests waiting on the court's site use up the few connections the database allows."""
    if not db.in_nested_transaction():
        db.commit()


@contextmanager
def db_session() -> Iterator[Session]:
    db = session_factory()()
    try:
        yield db
        db.commit()
    except Exception:
        db.rollback()
        raise
    finally:
        db.close()
