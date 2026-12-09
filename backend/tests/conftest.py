# ruff: noqa: E402, I001 — les variables d'environnement doivent être posées avant les imports.
import os
from datetime import UTC, datetime, timedelta
from uuid import uuid4

# Les tests utilisent SQLite en mémoire : ils ne doivent dépendre ni de backend/.env
# ni d'une base PostgreSQL disponible pour être exécutables depuis n'importe quel cwd.
os.environ.setdefault("APP_ENV", "testing")
os.environ.setdefault(
    "DATABASE_URL", "postgresql+psycopg://testing:testing@127.0.0.1:5432/testing"
)
os.environ.setdefault(
    "JWT_SECRET_KEY", "testing-only-secret-at-least-32-characters-long"
)

import pytest
from fastapi.testclient import TestClient
from sqlalchemy import create_engine, event
from sqlalchemy.orm import sessionmaker
from sqlalchemy.pool import StaticPool

from app.core.security import create_access_token, hash_password
from app.db.session import get_db
from app.main import app
from app.models.entities import (
    Base,
    MembershipRole,
    Merchant,
    MerchantMembership,
    User,
    UserSession,
)


@pytest.fixture
def db_session():
    engine = create_engine(
        "sqlite:///:memory:",
        connect_args={"check_same_thread": False},
        poolclass=StaticPool,
    )

    @event.listens_for(engine, "connect")
    def _enable_sqlite_foreign_keys(dbapi_connection, _connection_record):
        # SQLite n'applique pas les clés étrangères par défaut, contrairement à
        # PostgreSQL : les tests doivent reproduire ce comportement.
        cursor = dbapi_connection.cursor()
        cursor.execute("PRAGMA foreign_keys=ON")
        cursor.close()

    Base.metadata.create_all(engine)
    TestingSessionLocal = sessionmaker(autocommit=False, autoflush=False, bind=engine)
    session = TestingSessionLocal()
    try:
        yield session
    finally:
        session.close()
        Base.metadata.drop_all(engine)


@pytest.fixture
def client(db_session):
    def override_get_db():
        try:
            yield db_session
        finally:
            pass

    app.dependency_overrides[get_db] = override_get_db
    with TestClient(app) as test_client:
        yield test_client
    app.dependency_overrides.clear()


@pytest.fixture
def auth_fixture(db_session):
    user = User(
        id=uuid4(),
        full_name="Firmin Yameogo",
        phone="+22670000000",
        password_hash=hash_password("SuperSecretPass123!"),
        is_active=True,
    )
    merchant = Merchant(
        id=uuid4(),
        name="Boutik Faso Ouaga",
        phone="+22670000001",
        address="Ouagadougou, Secteur 15",
        timezone="Africa/Ouagadougou",
        is_active=True,
    )
    membership = MerchantMembership(
        id=uuid4(),
        user_id=user.id,
        merchant_id=merchant.id,
        role=MembershipRole.OWNER,
        is_active=True,
    )
    session_record = UserSession(
        id=uuid4(),
        user_id=user.id,
        refresh_token_hash="fake_hash",
        expires_at=datetime.now(UTC) + timedelta(days=7),
    )
    db_session.add_all([user, merchant])
    db_session.flush()
    db_session.add_all([membership, session_record])
    db_session.commit()

    token = create_access_token(
        str(user.id),
        additional_claims={
            "sid": str(session_record.id),
            "mid": str(merchant.id),
        },
    )
    headers = {"Authorization": f"Bearer {token}"}
    return {
        "user": user,
        "merchant": merchant,
        "membership": membership,
        "token": token,
        "headers": headers,
    }
