from datetime import UTC, datetime, timedelta
from decimal import Decimal
import json
import logging
import pytest
from uuid import uuid4

from app.core.security import create_access_token, hash_password
from app.core.observability import JsonLogFormatter
from app.core.config import Settings
from app.models.entities import (
    AuditLog,
    Client,
    CreditEntryType,
    CreditLedgerEntry,
    Expense,
    MembershipRole,
    Merchant,
    MerchantMembership,
    Product,
    RecordStatus,
    Sale,
    StockMovement,
    StockMovementType,
    User,
    UserSession,
)


def _member_headers(db_session, merchant_id, role: MembershipRole) -> dict[str, str]:
    user = User(
        id=uuid4(),
        full_name=f"Membre {role.value}",
        phone=f"+226{uuid4().int % 10**8:08d}",
        password_hash=hash_password("ReleaseTestPassword123!"),
        is_active=True,
    )
    membership = MerchantMembership(
        id=uuid4(),
        user_id=user.id,
        merchant_id=merchant_id,
        role=role,
        is_active=True,
    )
    session = UserSession(
        id=uuid4(),
        user_id=user.id,
        refresh_token_hash=f"release-test-{uuid4().hex}",
        expires_at=datetime.now(UTC) + timedelta(days=1),
    )
    db_session.add(user)
    db_session.flush()
    db_session.add_all((membership, session))
    db_session.commit()
    token = create_access_token(
        str(user.id),
        additional_claims={"sid": str(session.id), "mid": str(merchant_id)},
    )
    return {"Authorization": f"Bearer {token}"}


def test_merchant_cannot_read_another_merchants_products_or_dashboard(
    client, auth_fixture, db_session
):
    other = Merchant(
        id=uuid4(),
        name="Autre boutique",
        timezone="Africa/Ouagadougou",
        is_active=True,
    )
    db_session.add(other)
    db_session.flush()
    db_session.add(
        Product(
            id=uuid4(),
            merchant_id=other.id,
            name="Produit privé",
            purchase_price=100,
            sale_price=200,
            stock_alert_threshold=Decimal("1"),
            status=RecordStatus.ACTIVE,
        )
    )
    db_session.commit()

    response = client.get(
        f"/api/v1/merchants/{other.id}/products",
        headers=auth_fixture["headers"],
    )
    dashboard = client.get(
        f"/api/v1/merchants/{other.id}/dashboard",
        headers=auth_fixture["headers"],
    )

    assert response.status_code == 404
    assert dashboard.status_code == 404
    assert "Produit privé" not in response.text


def test_cashier_can_read_but_cannot_create_expense(client, auth_fixture, db_session):
    merchant = auth_fixture["merchant"]
    cashier_headers = _member_headers(db_session, merchant.id, MembershipRole.CASHIER)

    listed = client.get(
        f"/api/v1/merchants/{merchant.id}/expenses",
        headers=cashier_headers,
    )
    created = client.post(
        f"/api/v1/merchants/{merchant.id}/expenses",
        headers=cashier_headers,
        json={"label": "Transport", "category": "Transport", "amount": 1000},
    )

    assert listed.status_code == 200
    assert created.status_code == 403
    assert db_session.query(Expense).count() == 0


def test_sale_repayment_stock_and_retry_scenarios(client, auth_fixture, db_session):
    merchant = auth_fixture["merchant"]
    user = auth_fixture["user"]
    product = Product(
        id=uuid4(),
        merchant_id=merchant.id,
        name="Savon test",
        sku="RELEASE-SAVON",
        purchase_price=300,
        sale_price=500,
        stock_alert_threshold=Decimal("1"),
        status=RecordStatus.ACTIVE,
    )
    customer = Client(
        id=uuid4(),
        merchant_id=merchant.id,
        full_name="Client de test",
        status=RecordStatus.ACTIVE,
    )
    stock = StockMovement(
        id=uuid4(),
        merchant_id=merchant.id,
        product_id=product.id,
        created_by_user_id=user.id,
        movement_type=StockMovementType.ENTRY,
        quantity=Decimal("5"),
        note="Stock de test",
    )
    db_session.add_all((product, customer))
    db_session.flush()
    db_session.add(stock)
    db_session.commit()
    base = f"/api/v1/merchants/{merchant.id}"
    headers = auth_fixture["headers"]

    too_many = client.post(
        f"{base}/sales",
        headers={**headers, "Idempotency-Key": "release-stock-over-001"},
        json={
            "payment_method": "cash",
            "lines": [{"product_id": str(product.id), "quantity": 6}],
        },
    )
    assert too_many.status_code == 409
    assert db_session.query(Sale).count() == 0

    sale_headers = {**headers, "Idempotency-Key": "release-sale-credit-001"}
    sale_payload = {
        "client_id": str(customer.id),
        "payment_method": "credit",
        "lines": [{"product_id": str(product.id), "quantity": 2}],
    }
    sale = client.post(f"{base}/sales", headers=sale_headers, json=sale_payload)
    retry = client.post(f"{base}/sales", headers=sale_headers, json=sale_payload)
    assert sale.status_code == retry.status_code == 201
    assert sale.json()["id"] == retry.json()["id"]
    assert sale.json()["credit_created"] == 1000
    assert db_session.query(Sale).count() == 1
    assert (
        db_session.query(StockMovement)
        .filter_by(movement_type=StockMovementType.SALE)
        .count()
        == 1
    )

    repayment_headers = {
        **headers,
        "Idempotency-Key": "release-repayment-001",
        "X-Device-ID": "release-check-device",
    }
    repayment_payload = {"amount": 300, "payment_method": "cash"}
    repayment = client.post(
        f"{base}/clients/{customer.id}/repayments",
        headers=repayment_headers,
        json=repayment_payload,
    )
    repayment_retry = client.post(
        f"{base}/clients/{customer.id}/repayments",
        headers=repayment_headers,
        json=repayment_payload,
    )
    assert repayment.status_code == repayment_retry.status_code == 201
    assert repayment.json()["id"] == repayment_retry.json()["id"]
    assert (
        db_session.query(CreditLedgerEntry)
        .filter_by(entry_type=CreditEntryType.REPAYMENT)
        .count()
        == 1
    )

    oversized_repayment = client.post(
        f"{base}/clients/{customer.id}/repayments",
        headers={
            **headers,
            "Idempotency-Key": "release-repayment-over-001",
            "X-Device-ID": "release-check-device",
        },
        json={"amount": 701, "payment_method": "cash"},
    )
    assert oversized_repayment.status_code == 409


def test_operational_logs_do_not_include_query_or_authorization_secrets():
    record = logging.LogRecord(
        "boutik.api", logging.INFO, "", 0, "http_request_completed", (), None
    )
    record.request_id = str(uuid4())
    record.method = "GET"
    record.path = "/api/v1/health/live"
    record.status_code = 200
    record.duration_ms = 1
    record.query = "token=query-secret"
    record.authorization = "Bearer header-secret"

    serialized = JsonLogFormatter().format(record)
    data = json.loads(serialized)

    assert data["path"] == "/api/v1/health/live"
    assert "query-secret" not in serialized
    assert "header-secret" not in serialized
    assert "query" not in data
    assert "authorization" not in data


def test_preproduction_rejects_placeholder_jwt_secret():
    with pytest.raises(ValueError, match="JWT_SECRET_KEY"):
        Settings(
            _env_file=None,
            app_env="preproduction",
            database_url="postgresql+psycopg://user:pass@localhost/db",
            jwt_secret_key="replace-with-a-random-secret-long-enough-123",
        )


def test_registration_writes_audit_log_after_user_exists(client, db_session):
    """Le journal d'audit référence l'utilisateur : il doit être inséré après lui."""
    email = f"nouveau-{uuid4().hex[:8]}@example.bf"
    response = client.post(
        "/api/v1/auth/register",
        json={
            "full_name": "Nouveau Compte",
            "email": email,
            "password": "MotDePasseRelease123!",
        },
    )
    assert response.status_code == 201

    logs = (
        db_session.query(AuditLog)
        .filter(AuditLog.action == "account.registered")
        .all()
    )
    assert len(logs) == 1
    assert logs[0].actor_user_id is not None
