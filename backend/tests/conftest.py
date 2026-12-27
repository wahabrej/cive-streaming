import os
from collections.abc import AsyncIterator
from pathlib import Path

import pytest
import pytest_asyncio
from fastapi import FastAPI
from httpx import ASGITransport, AsyncClient
from sqlalchemy.ext.asyncio import (
    AsyncSession,
    async_sessionmaker,
    create_async_engine,
)
from sqlalchemy.pool import NullPool

os.environ.setdefault("JWT_SECRET_KEY", "test-secret-key-with-at-least-32-chars")
os.environ.setdefault("LIVEKIT_API_KEY", "devkey")
os.environ.setdefault(
    "LIVEKIT_API_SECRET", "live-connect-local-dev-secret-change-before-deploy"
)


@pytest_asyncio.fixture
async def session_factory(
    tmp_path: Path,
) -> AsyncIterator[async_sessionmaker[AsyncSession]]:
    engine = create_async_engine(
        f"sqlite+aiosqlite:///{tmp_path / 'test.db'}",
        poolclass=NullPool,
    )
    async with engine.begin() as connection:
        await connection.run_sync(_metadata().create_all)
    yield async_sessionmaker(engine, expire_on_commit=False)
    await engine.dispose()


def _metadata():
    from app.db.models import Base

    return Base.metadata


@pytest.fixture
def app(
    session_factory: async_sessionmaker[AsyncSession],
    monkeypatch: pytest.MonkeyPatch,
) -> FastAPI:
    from app.api.v1 import chat as chat_api
    from app.api.v1.auth import get_session, router as auth_router
    from app.api.v1.chat import router as chat_router
    from app.api.v1.chat import websocket_router as chat_websocket_router
    from app.api.v1.livekit import router as livekit_router
    from app.api.v1.rooms import router as rooms_router

    app = FastAPI()

    async def override_get_session() -> AsyncIterator[AsyncSession]:
        async with session_factory() as session:
            yield session

    app.dependency_overrides[get_session] = override_get_session
    monkeypatch.setattr(chat_api, "SessionFactory", session_factory)
    app.include_router(auth_router, prefix="/api/v1")
    app.include_router(rooms_router, prefix="/api/v1")
    app.include_router(livekit_router, prefix="/api/v1")
    app.include_router(chat_router, prefix="/api/v1")
    app.include_router(chat_websocket_router)
    return app


@pytest_asyncio.fixture
async def client(app: FastAPI) -> AsyncIterator[AsyncClient]:
    async with AsyncClient(
        transport=ASGITransport(app=app), base_url="http://test"
    ) as test_client:
        yield test_client
