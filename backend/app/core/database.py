import logging
from typing import Generator
from sqlalchemy import create_engine
from sqlalchemy.orm import sessionmaker, declarative_base
from app.core.config import settings

logger = logging.getLogger(__name__)

Base = declarative_base()
ACTIVE_DATABASE_BACKEND = "unknown"


def init_engine():
    """
    Initialize primary database engine with fast connect timeout and automatic
    fallback to SQLite in local development if PostgreSQL is unreachable.
    """
    global ACTIVE_DATABASE_BACKEND
    db_url = settings.DATABASE_URL
    connect_args = {}
    engine_kwargs = {"pool_pre_ping": True}

    if db_url.startswith("sqlite"):
        connect_args = {"check_same_thread": False}
    elif db_url.startswith("postgresql"):
        connect_args = {"connect_timeout": settings.DB_CONNECT_TIMEOUT_SECONDS}
        engine_kwargs.update({
            "pool_size": 10,
            "max_overflow": 20,
            "pool_recycle": 1800,
        })

    try:
        engine = create_engine(
            db_url,
            connect_args=connect_args,
            **engine_kwargs
        )
        # Lightweight probe
        with engine.connect():
            pass
        ACTIVE_DATABASE_BACKEND = "sqlite" if db_url.startswith("sqlite") else "postgresql"
        return engine
    except Exception as e:
        if settings.is_production:
            logger.critical(f"Primary database unreachable in production ({db_url}): {e}")
            raise
        logger.warning(
            f"Could not connect to configured database ({db_url}). "
            f"Falling back to local SQLite './robolens.db' for development: {e}"
        )
        ACTIVE_DATABASE_BACKEND = "sqlite"
        return create_engine(
            "sqlite:///./robolens.db",
            pool_pre_ping=True,
            connect_args={"check_same_thread": False}
        )


engine = init_engine()
SessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)


def get_db() -> Generator:
    """Dependency for providing database sessions per request."""
    db = SessionLocal()
    try:
        yield db
    finally:
        db.close()
