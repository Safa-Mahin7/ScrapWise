from datetime import datetime, timezone

import pytest
from fastapi import HTTPException
from pydantic import ValidationError

from backend.app.routers.revenue_rewards import CouponRequest, PaymentRequest
from backend.app.services.revenue_rewards_service import resolve_validated_trader


class FakeUsers:
    def find_one(self, query, **kwargs):
        if query.get("role") == "collector":
            return {
                "user_id": "collector-1",
                "role": "collector",
                "status": "active",
                "phone_verified": True,
                "invited_by_user_id": "trader-1",
            }
        if query.get("role") == "trader":
            return {
                "user_id": "trader-1",
                "role": "trader",
                "status": "active",
                "phone_verified": True,
            }
        return None


class FakeDatabase:
    def __init__(self):
        self.users = FakeUsers()

    def __getitem__(self, name):
        return getattr(self, name)


def test_validated_trader_requires_consistent_assignment_evidence():
    database = FakeDatabase()
    transaction = {
        "transaction_id": "tx-1",
        "collector_id": "collector-1",
        "request_id": "pickup-1",
    }
    pickup = {
        "assigned_trader_id": "trader-1",
        "assigned_collector_id": "collector-1",
        "collection_transaction_id": "tx-1",
    }
    assert resolve_validated_trader(database, transaction, pickup) == "trader-1"

    pickup["assigned_trader_id"] = None
    assert resolve_validated_trader(database, transaction, pickup) is None


def test_platform_payment_requires_genuine_reference_and_positive_amount():
    now = datetime.now(timezone.utc)
    with pytest.raises(ValidationError):
        PaymentRequest(
            trader_id="trader-1",
            amount=0,
            payment_reference="",
            payment_date=now,
        )

    payment = PaymentRequest(
        trader_id="trader-1",
        amount=0.50,
        payment_reference="BANK-REF-001",
        payment_date=now,
    )
    assert payment.payment_reference == "BANK-REF-001"


def test_coupon_validity_dates_must_be_ordered():
    now = datetime.now(timezone.utc)
    coupon = CouponRequest(
        code="SCRAP10",
        name="Scrap service discount",
        discount_type="percentage",
        discount_value=10,
        starts_at=now,
        expires_at=now.replace(year=now.year + 1),
        eligible_services=["pickup"],
    )
    assert coupon.code == "SCRAP10"
