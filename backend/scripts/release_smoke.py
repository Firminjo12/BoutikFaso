#!/usr/bin/env python3
"""Parcours de fumée Boutik Faso sur une API réellement démarrée.

Ce script complète ``pytest`` : il valide le chemin HTTP complet contre
PostgreSQL (authentification, boutique, catalogue, ventes, crédit, rapports et
synchronisation hors ligne). Il crée des données de test identifiables par un
suffixe aléatoire et ne touche à aucune autre boutique.

Exemple :

    .venv/bin/python scripts/release_smoke.py --base-url http://127.0.0.1:8000/api/v1
"""

from __future__ import annotations

import argparse
import sys
from datetime import UTC, datetime
from uuid import uuid4

import httpx


class SmokeFailure(Exception):
    pass


class Smoke:
    def __init__(self, base_url: str, timeout: float) -> None:
        self.base = base_url.rstrip("/")
        self.client = httpx.Client(timeout=timeout)
        self.suffix = uuid4().hex[:8]

    def request(self, method: str, path: str, **kwargs):
        response = self.client.request(method, self.base + path, **kwargs)
        if response.status_code >= 400:
            raise SmokeFailure(
                f"{method} {path} -> {response.status_code} : {response.text}"
            )
        return response

    def get(self, path: str, **kwargs):
        return self.request("GET", path, **kwargs)

    def post(self, path: str, **kwargs):
        return self.request("POST", path, **kwargs)

    def expect(self, condition: bool, message: str) -> None:
        if not condition:
            raise SmokeFailure(message)

    def run(self) -> None:
        print(f"== API {self.base} ==")
        self.get("/health/live")
        self.get("/health/ready")
        print("santé : OK")

        self.pilot_flow()
        self.sync_flow()
        print("\nPARCOURS DE FUMÉE RÉUSSI")

    # ------------------------------------------------------------------
    def new_account(self) -> tuple[dict, str]:
        account_suffix = uuid4().hex[:8]
        registration = self.post(
            "/auth/register",
            json={
                "full_name": "Pilote Release",
                "email": f"pilote-{self.suffix}-{account_suffix}@example.bf",
                "password": "MotDePassePilote123!",
            },
        ).json()
        headers = {"Authorization": f"Bearer {registration['access_token']}"}
        merchant = self.post(
            "/merchants",
            headers=headers,
            json={
                "name": f"Boutique pilote {self.suffix}-{account_suffix}",
                "phone": "+22670000000",
            },
        ).json()
        switched = self.post(
            f"/merchants/{merchant['id']}/switch", headers=headers
        ).json()
        headers = {"Authorization": f"Bearer {switched['access_token']}"}
        return merchant, headers

    def pilot_flow(self) -> None:
        merchant, headers = self.new_account()
        mid = merchant["id"]
        base = f"/merchants/{mid}"

        categories = self.get(f"{base}/categories", headers=headers).json()
        self.expect(len(categories) > 0, "Aucune catégorie par défaut à l'inscription.")
        product = self.post(
            f"{base}/products",
            headers=headers,
            json={
                "name": "Savon pilote",
                "sale_price": 500,
                "purchase_price": 300,
                "initial_quantity": 5,
                "category_id": categories[0]["id"],
            },
        ).json()
        self.expect(float(product["quantity"]) == 5, "Stock initial incorrect.")
        customer = self.post(
            f"{base}/clients",
            headers=headers,
            json={"full_name": "Client pilote", "phone": "+22671111111"},
        ).json()

        sale_headers = {**headers, "Idempotency-Key": f"smoke-sale-{self.suffix}"}
        sale_payload = {
            "payment_method": "cash",
            "lines": [{"product_id": product["id"], "quantity": 2}],
        }
        sale = self.post(f"{base}/sales", headers=sale_headers, json=sale_payload).json()
        replay = self.post(f"{base}/sales", headers=sale_headers, json=sale_payload).json()
        self.expect(
            sale["receipt_number"] == replay["receipt_number"]
            and sale["id"] == replay["id"],
            "La reprise idempotente d'une vente a créé un doublon.",
        )
        self.expect(sale["credit_created"] == 0, "Une vente espèces a créé un crédit.")
        self.expect(sale["total_amount"] == 1000, "Total de vente espèces incorrect.")

        credit = self.post(
            f"{base}/sales",
            headers={**headers, "Idempotency-Key": f"smoke-credit-{self.suffix}"},
            json={
                "client_id": customer["id"],
                "payment_method": "credit",
                "lines": [{"product_id": product["id"], "quantity": 1}],
            },
        ).json()
        self.expect(credit["credit_created"] == 500, "Crédit de vente incorrect.")

        repayment = self.post(
            f"{base}/clients/{customer['id']}/repayments",
            headers={
                **headers,
                "Idempotency-Key": f"smoke-repay-{self.suffix}",
                "X-Device-ID": "release-smoke",
            },
            json={"amount": 200, "payment_method": "cash"},
        ).json()
        self.expect(repayment["amount"] == 200, "Remboursement partiel incorrect.")

        credits = self.get(f"{base}/credits?status=open", headers=headers).json()
        self.expect(
            credits[0]["credit_balance"] == 300,
            f"Solde restant attendu 300, obtenu {credits[0]['credit_balance']}.",
        )

        over = self.client.post(
            f"{self.base}{base}/clients/{customer['id']}/repayments",
            headers={
                **headers,
                "Idempotency-Key": f"smoke-over-{self.suffix}",
                "X-Device-ID": "release-smoke",
            },
            json={"amount": 1000, "payment_method": "cash"},
        )
        self.expect(
            over.status_code == 409,
            f"Un remboursement trop élevé a été accepté ({over.status_code}).",
        )

        dashboard = self.get(f"{base}/dashboard?period=today", headers=headers).json()
        self.expect(
            dashboard.get("sales_total") == 1500,
            f"Tableau de bord incohérent : {dashboard.get('sales_total')}.",
        )
        receipt = self.get(f"{base}/sales/{sale['id']}/receipt", headers=headers).json()
        self.expect(
            receipt["receipt_number"] == sale["receipt_number"] and receipt["lines"],
            "Reçu incomplet.",
        )

        # Isolation : un second compte ne doit pas accéder à cette boutique.
        _, other_headers = self.new_account()
        forbidden = self.client.get(
            f"{self.base}{base}/products", headers=other_headers
        )
        self.expect(
            forbidden.status_code in (403, 404),
            f"Isolation entre boutiques violée ({forbidden.status_code}).",
        )
        print("parcours métier : ventes, crédit, remboursement, rapports, isolation OK")

    # ------------------------------------------------------------------
    def sync_flow(self) -> None:
        merchant, headers = self.new_account()
        mid = merchant["id"]
        categories = self.get(f"/merchants/{mid}/categories", headers=headers).json()
        device = f"smoke-device-{self.suffix}"
        product_id = uuid4()
        client_id = uuid4()
        now = datetime.now(UTC).isoformat()
        operations = [
            {
                "operation_id": str(product_id),
                "idempotency_key": f"smoke-sync-product-{self.suffix}",
                "operation_type": "product.create",
                "occurred_at": now,
                "payload": {
                    "name": "Produit hors ligne",
                    "sale_price": 800,
                    "purchase_price": 500,
                    "initial_quantity": 3,
                    "category_id": categories[0]["id"],
                },
            },
            {
                "operation_id": str(client_id),
                "idempotency_key": f"smoke-sync-client-{self.suffix}",
                "operation_type": "client.create",
                "occurred_at": now,
                "payload": {"full_name": "Client hors ligne"},
            },
            {
                "operation_id": str(uuid4()),
                "idempotency_key": f"smoke-sync-sale-{self.suffix}",
                "operation_type": "sale.create",
                "occurred_at": now,
                "payload": {
                    "payment_method": "cash",
                    "lines": [{"product_id": str(product_id), "quantity": 1}],
                },
            },
        ]

        url = f"/merchants/{mid}/sync/push"
        body = {"device_id": device, "operations": operations}
        pushed = self.post(url, headers=headers, json=body).json()
        self.expect(
            pushed["applied_count"] == 3,
            f"Synchronisation initiale : {pushed['applied_count']}/3 appliquées.",
        )
        replay = self.post(url, headers=headers, json=body).json()
        self.expect(
            replay["duplicate_count"] == 3 and replay["applied_count"] == 0,
            "La reprise d'une synchronisation n'est pas idempotente.",
        )

        pulled = self.get(f"/merchants/{mid}/sync/pull", headers=headers).json()
        names = {item["name"] for item in pulled["products"]}
        self.expect("Produit hors ligne" in names, "Produit synchronisé absent du pull.")
        print("synchronisation hors ligne : application et idempotence OK")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--base-url",
        default="http://127.0.0.1:8000/api/v1",
        help="URL de base de l'API (défaut : %(default)s).",
    )
    parser.add_argument("--timeout", type=float, default=30.0)
    args = parser.parse_args()
    try:
        Smoke(args.base_url, args.timeout).run()
    except (SmokeFailure, httpx.HTTPError) as error:
        print(f"\nÉCHEC : {error}", file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
