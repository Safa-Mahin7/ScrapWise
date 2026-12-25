import os
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from uuid import uuid4

import pytest
from fastapi import FastAPI
from fastapi.testclient import TestClient
from fastapi import HTTPException
from pymongo import MongoClient
from pymongo.errors import PyMongoError

from backend.app.services.collection_service import confirm_transaction
from backend.app.services.revenue_rewards_service import (
    ensure_revenue_reward_indexes,
    ensure_default_fee_and_campaigns,
    create_completion_records,
    credit_reward,
    process_pending_reward_events,
)
from backend.app.routers.revenue_rewards import (
    PaymentRequest,
    ReversalRequest,
    RedemptionRequest,
    FeeUpdate,
    CouponUpdate,
    record_payment,
    reverse_payment,
    redeem_coupon,
    trader_fees,
    create_campaign,
    CampaignRequest,
    household_wallet,
    FeeUpdate,
    update_fee_config,
    CouponUpdate,
    update_coupon,
    update_campaign,
    create_coupon,
    CouponRequest,
)
from backend.app.routers.revenue_rewards import router as revenue_rewards_router
from backend.app.auth.dependencies import get_auth_db
from backend.app.auth.security import token_digest


TEST_URI = "mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true"


@pytest.fixture
def isolated_database():
    uri = os.environ.get("SCRAPWISE_TEST_MONGODB_URI")
    if not uri:
        pytest.skip("Set SCRAPWISE_TEST_MONGODB_URI to run isolated MongoDB integration tests.")
    if uri != TEST_URI:
        pytest.fail("Revenue and Rewards MongoDB tests require the approved direct loopback URI.")

    client = MongoClient(uri, serverSelectionTimeoutMS=2000)
    try:
        hello = client.admin.command("hello")
        if (
            hello.get("setName") != "scrapwiseTestRs"
            or hello.get("me") != "127.0.0.1:27028"
            or hello.get("isWritablePrimary") is not True
        ):
            pytest.fail("The approved MongoDB endpoint is not a writable primary.")

        database = client[f"scrapwise_rr_test_{uuid4().hex}"]
        yield database
    finally:
        try:
            if "database" in locals():
                client.drop_database(database.name)
        finally:
            client.close()


def _admin():
    return {"user_id": "admin-1", "role": "admin", "permissions": [
        "revenue:read_all", "revenue:manage", "rewards:read_all", "rewards:manage",
    ]}


def test_fee_assessment_duplicate_confirmation_and_indexes(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)
    assessment_indexes = db["platform_fee_assessments"].index_information()
    assert "transaction_id_1" in assessment_indexes
    assert assessment_indexes["assessment_id_1"]["unique"] is True

    db["users"].insert_many([
        {"user_id": "household-1", "role": "household", "status": "active", "phone_verified": True},
        {"user_id": "trader-1", "role": "trader", "status": "active", "phone_verified": True},
        {"user_id": "collector-1", "role": "collector", "status": "active", "phone_verified": True,
         "invited_by_user_id": "trader-1"},
    ])
    db["pickup_requests"].insert_one({
        "request_id": "pickup-1",
        "household_id": "household-1",
        "assigned_trader_id": "trader-1",
        "assigned_collector_id": "collector-1",
        "collection_transaction_id": "tx-1",
        "booking_type": "household",
        "accepted_fee_paise": 50,
        "fee_config_version": 1,
        "status": "pending",
    })
    db["collection_transactions"].insert_one({
        "transaction_id": "tx-1",
        "request_id": "pickup-1",
        "household_id": "household-1",
        "collector_id": "collector-1",
        "total_amount": 25.0,
        "booking_type": "household",
        "convenience_fee": 0.50,
        "household_payout": 24.50,
        "transaction_status": "awaiting_household_confirmation",
    })

    def complete(session):
        confirm_transaction(
            db["collection_transactions"], "tx-1", "household-1", session=session
        )
        tx = db["collection_transactions"].find_one({"transaction_id": "tx-1"}, session=session)
        pickup = db["pickup_requests"].find_one({"request_id": "pickup-1"}, session=session)
        create_completion_records(db, tx, pickup, session)

    with db.client.start_session() as session:
        session.with_transaction(complete)
    process_pending_reward_events(db)

    assessment = db["platform_fee_assessments"].find_one({"transaction_id": "tx-1"})
    assert assessment["fee_amount"] == 0.50
    assert assessment["config_version"] == 1
    assert assessment["fee_payer"] == "household"
    summary = trader_fees(database=db, trader={"user_id": "trader-1"})
    assert summary["fee_per_pickup"] == 0
    assert summary["household_fees_withheld"] == summary["settlement_due"] == 0.50
    assert "household_id" not in summary["assessments"][0]

    with pytest.raises(ValueError):
        confirm_transaction(db["collection_transactions"], "tx-1", "household-1")

    assert db["platform_fee_assessments"].count_documents({"transaction_id": "tx-1"}) == 1
    ledger = db["household_reward_ledger"].find_one({
        "household_id": "household-1",
        "entry_type": "credit",
    })
    assert ledger["amount"] == 10.0
    wallet = db["household_reward_wallets"].find_one({"household_id": "household-1"})
    assert wallet["balance"] == 10.0
    assert wallet["total_earned"] == 10.0


def test_manual_payment_partial_overpayment_reversal_and_isolation(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    db["users"].insert_many([
        {"user_id": "trader-1", "role": "trader", "status": "active", "phone_verified": True},
        {"user_id": "trader-2", "role": "trader", "status": "active", "phone_verified": True},
    ])
    now = datetime.now(timezone.utc)
    db["platform_fee_assessments"].insert_many([
        {"assessment_id": "a1", "transaction_id": "tx-1", "trader_id": "trader-1",
         "household_id": "household-1", "fee_amount": 1.0, "assessment_status": "pending",
         "assessed_at": now},
        {"assessment_id": "a2", "transaction_id": "tx-2", "trader_id": "trader-2",
         "household_id": "household-2", "fee_amount": 2.0, "assessment_status": "pending",
         "assessed_at": now},
    ])

    first = record_payment(PaymentRequest(
        trader_id="trader-1", amount=0.25, payment_reference="BANK-001",
        payment_date=now,
    ), database=db, admin=_admin())
    assert first["remaining_balance"] == 0.75

    with pytest.raises(HTTPException) as duplicate:
        record_payment(PaymentRequest(
            trader_id="trader-1", amount=0.25, payment_reference="BANK-001",
            payment_date=now,
        ), database=db, admin=_admin())
    assert duplicate.value.status_code == 409

    with pytest.raises(HTTPException) as overpayment:
        record_payment(PaymentRequest(
            trader_id="trader-1", amount=0.80, payment_reference="BANK-002",
            payment_date=now,
        ), database=db, admin=_admin())
    assert overpayment.value.status_code == 422

    reversed = reverse_payment(
        first["payment"]["payment_id"],
        ReversalRequest(reason="Payment was recorded against the wrong reference."),
        database=db,
        admin=_admin(),
    )
    assert reversed["reversed"] is True
    payment = db["platform_fee_payments"].find_one(
        {"payment_id": first["payment"]["payment_id"]}
    )
    assert payment["reversed"] is True

    trader_one = trader_fees(database=db, trader={"user_id": "trader-1"})
    trader_two = trader_fees(database=db, trader={"user_id": "trader-2"})
    assert all(row["trader_id"] == "trader-1" for row in trader_one["assessments"])
    assert all(row["trader_id"] == "trader-2" for row in trader_two["assessments"])


def test_welcome_green_duplicate_and_coupon_limits(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)

    now = datetime.now(timezone.utc)
    welcome = db["reward_campaigns"].find_one({"campaign_key": "welcome_reward"})
    green = db["reward_campaigns"].find_one({"campaign_key": "green_contributor"})
    assert credit_reward(db, "household-1", welcome, "welcome:household-1") is True
    assert credit_reward(db, "household-1", welcome, "welcome:household-1") is False
    assert credit_reward(db, "household-1", green, "tx-green-1") is True
    assert credit_reward(db, "household-1", green, "tx-green-2") is False
    wallet = db["household_reward_wallets"].find_one({"household_id": "household-1"})
    assert wallet["balance"] == 15.0
    assert db["household_reward_ledger"].count_documents({"household_id": "household-1", "entry_type": "credit"}) == 2

    coupon_id = "coupon-1"
    db["issued_coupons"].insert_one({
        "coupon_id": coupon_id,
        "code": "SCRAP10",
        "name": "Pickup discount",
        "active": True,
        "starts_at": now - timedelta(hours=1),
        "expires_at": now + timedelta(hours=1),
        "discount_type": "percentage",
        "discount_value": 10.0,
        "eligible_services": ["future_pickup"],
        "total_usage_limit": 1,
        "per_user_limit": 1,
        "issued_count": 0,
    })
    db["issued_coupons"].insert_one({
        "coupon_id": "coupon-expired",
        "code": "EXPIRED10",
        "name": "Expired discount",
        "active": True,
        "starts_at": now - timedelta(days=2),
        "expires_at": now - timedelta(hours=1),
        "discount_type": "percentage",
        "discount_value": 10.0,
        "eligible_services": ["future_pickup"],
        "total_usage_limit": 10,
        "per_user_limit": 1,
        "issued_count": 0,
    })

    payload = RedemptionRequest(coupon_code="SCRAP10", target_service="future_pickup")
    first, second = [None, None]
    def redeem(household_id):
        try:
            return redeem_coupon(payload, database=db, household={"user_id": household_id})
        except HTTPException as error:
            return error.status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(redeem, ("household-a", "household-b")))
    assert sorted(results, key=str).count(409) == 1
    assert sum(isinstance(row, dict) for row in results) == 1
    coupon = db["issued_coupons"].find_one({"coupon_id": coupon_id})
    assert coupon["issued_count"] == 1
    assert db["coupon_redemptions"].count_documents({"coupon_id": coupon_id}) == 1

    with pytest.raises(HTTPException) as wrong_service:
        redeem_coupon(
            RedemptionRequest(coupon_code="SCRAP10", target_service="ewaste"),
            database=db,
            household={"user_id": "household-c"},
        )
    assert wrong_service.value.status_code == 409

    with pytest.raises(HTTPException) as expired:
        redeem_coupon(
            RedemptionRequest(coupon_code="EXPIRED10", target_service="future_pickup"),
            database=db,
            household={"user_id": "household-d"},
        )
    assert expired.value.status_code == 409


def test_household_wallet_api_uses_bearer_household_and_returns_history_and_active_admin_coupon(
    isolated_database,
):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)
    now = datetime.now(timezone.utc)
    household_id = 'wallet-api-household'
    token = 'isolated-wallet-api-session-token'
    db['users'].insert_one({
        'user_id': household_id,
        'role': 'household',
        'status': 'active',
        'phone_verified': True,
        'welcome_reward_rollout_eligible': False,
    })
    db['auth_sessions'].insert_one({
        'session_id': 'wallet-api-session',
        'user_id': household_id,
        'auth_version': 0,
        'token_hash': token_digest(token),
        'access_expires_at': now + timedelta(hours=1),
        'expires_at': now + timedelta(days=1),
        'revoked': False,
    })
    green = db['reward_campaigns'].find_one({'campaign_key': 'green_contributor'})
    assert credit_reward(db, household_id, green, 'confirmed-test-pickup') is True
    coupon = create_coupon(CouponRequest(
        code='ADMINACTIVE10',
        name='Admin active test coupon',
        discount_type='percentage',
        discount_value=10,
        active=True,
        starts_at=now - timedelta(minutes=1),
        expires_at=now + timedelta(days=1),
        eligible_services=['future_pickup'],
    ), database=db, admin=_admin())

    app = FastAPI()
    app.include_router(revenue_rewards_router)
    app.dependency_overrides[get_auth_db] = lambda: db
    with TestClient(app) as client:
        assert client.get('/api/revenue-rewards/household/wallet').status_code == 401
        response = client.get(
            '/api/revenue-rewards/household/wallet?household_id=some-other-account',
            headers={'Authorization': f'Bearer {token}'},
        )

    assert response.status_code == 200, response.text
    payload = response.json()
    assert payload['wallet']['household_id'] == household_id
    assert payload['wallet']['balance'] == 10.0
    assert payload['wallet']['total_earned'] == 10.0
    assert len(payload['ledger']) == 1
    assert payload['ledger'][0]['description'] == green['name']
    assert [row['code'] for row in payload['coupons']] == [coupon['code']]
    assert payload['expired_coupons'] == []
    assert payload['redeemed_coupons'] == []


def test_simultaneous_payments_and_reversals(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    now = datetime.now(timezone.utc)
    db["users"].insert_one({
        "user_id": "trader-1", "role": "trader", "status": "active", "phone_verified": True,
    })
    db["platform_fee_assessments"].insert_one({
        "assessment_id": "a1", "transaction_id": "tx-1", "trader_id": "trader-1",
        "household_id": "household-1", "fee_amount": 1.0,
        "assessment_status": "pending", "assessed_at": now,
    })

    def pay(reference):
        try:
            return record_payment(PaymentRequest(
                trader_id="trader-1",
                amount=0.75,
                payment_reference=reference,
                payment_date=now,
            ), database=db, admin=_admin())
        except HTTPException as error:
            return error.status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        payment_results = list(pool.map(pay, ("BANK-A", "BANK-B")))
    assert sum(isinstance(row, dict) for row in payment_results) == 1
    assert sum(row == 422 for row in payment_results) == 1

    payment = db["platform_fee_payments"].find_one({"reversed": False})

    def reverse(_):
        try:
            return reverse_payment(
                payment["payment_id"],
                ReversalRequest(reason="Concurrent reversal verification"),
                database=db,
                admin=_admin(),
            )
        except HTTPException as error:
            return error.status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        reversal_results = list(pool.map(reverse, (1, 2)))
    assert sum(isinstance(row, dict) for row in reversal_results) == 1
    assert sum(row == 409 for row in reversal_results) == 1
    assert db["platform_fee_payment_reversals"].count_documents(
        {"payment_id": payment["payment_id"]}
    ) == 1


def test_stale_outbox_recovery_and_simultaneous_reward_limit(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)
    now = datetime.now(timezone.utc)

    db["reward_events"].insert_one({
        "event_id": "stale-event",
        "_id": "stale-event",
        "event_type": "green_contributor",
        "household_id": "household-stale",
        "source_transaction_id": "tx-stale",
        "status": "processing",
        "lease_until": now - timedelta(minutes=1),
        "attempt_count": 1,
        "created_at": now - timedelta(minutes=10),
        "updated_at": now - timedelta(minutes=10),
    })
    process_pending_reward_events(db)
    stale_event = db["reward_events"].find_one({"event_id": "stale-event"})
    assert stale_event["status"] == "processed"
    wallet = db["household_reward_wallets"].find_one({"household_id": "household-stale"})
    assert wallet["balance"] == 10.0
    assert db["household_reward_ledger"].count_documents({
        "household_id": "household-stale", "entry_type": "credit",
    }) == 1
    db["household_reward_wallets"].delete_one({"household_id": "household-stale"})
    db["household_reward_ledger"].delete_many({"household_id": "household-stale"})

    campaign = db["reward_campaigns"].find_one({"campaign_key": "green_contributor"})
    db["reward_campaigns"].update_one(
        {"campaign_id": campaign["campaign_id"]},
        {"$set": {"issuance_limit": 1, "issued_count": 0}},
    )

    def issue(household_id):
        return credit_reward(
            db,
            household_id,
            db["reward_campaigns"].find_one({"campaign_id": campaign["campaign_id"]}),
            f"tx-limit-{household_id}",
        )

    with ThreadPoolExecutor(max_workers=2) as pool:
        results = list(pool.map(issue, ("household-limit-a", "household-limit-b")))
    assert sum(results) == 1
    assert db["household_reward_ledger"].count_documents({
        "campaign_id": campaign["campaign_id"], "entry_type": "credit",
    }) == 1


def test_wallet_rollback_and_ewaste_welcome_validation(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)
    now = datetime.now(timezone.utc)

    campaign = db["reward_campaigns"].find_one({"campaign_key": "green_contributor"})
    invalid = dict(campaign)
    invalid["reward_amount"] = -1
    db["reward_campaigns"].update_one(
        {"campaign_id": campaign["campaign_id"]},
        {"$set": {"reward_amount": -1}},
    )
    with pytest.raises(HTTPException) as rollback:
        credit_reward(db, "rollback-household", invalid, "rollback-source")
    assert rollback.value.status_code == 500
    assert db["household_reward_wallets"].find_one({"household_id": "rollback-household"}) is None
    assert db["household_reward_ledger"].count_documents({"household_id": "rollback-household"}) == 0

    with pytest.raises(HTTPException) as ewaste:
        create_campaign(CampaignRequest(
            campaign_key="ewaste_champion",
            name="E-waste Champion",
            description="Verified e-waste collection reward",
            campaign_type="credit",
            reward_amount=15,
            active=True,
            eligible_activities=["verified_ewaste_collection"],
            per_user_limit=1,
            starts_at=now,
        ), database=db, admin=_admin())
    assert ewaste.value.status_code == 422

    db["users"].insert_one({
        "user_id": "household-eligible",
        "role": "household",
        "status": "active",
        "phone_verified": True,
        "welcome_reward_rollout_eligible": True,
    })
    eligible_wallet = household_wallet(
        database=db,
        household={"user_id": "household-eligible", "welcome_reward_rollout_eligible": True},
    )
    assert eligible_wallet["wallet"]["total_earned"] == 5.0
    db["users"].insert_one({
        "user_id": "household-existing",
        "role": "household",
        "status": "active",
        "phone_verified": True,
        "welcome_reward_rollout_eligible": False,
    })
    existing_wallet = household_wallet(
        database=db,
        household={"user_id": "household-existing", "welcome_reward_rollout_eligible": False},
    )
    assert existing_wallet["wallet"]["total_earned"] == 0.0


def test_atomic_fee_campaign_coupon_mutations(isolated_database):
    db = isolated_database
    ensure_revenue_reward_indexes(db)
    ensure_default_fee_and_campaigns(db)
    now = datetime.now(timezone.utc)

    fee = update_fee_config(
        FeeUpdate(fee_amount=0.75, society_fee_amount=6, reason="Verified configuration update"),
        database=db,
        admin=_admin(),
    )
    assert fee["fee_amount"] == 0.75
    assert fee["society_fee_amount"] == 6
    assert db["platform_fee_configs"].count_documents({"config_version": fee["config_version"]}) == 1
    assert db["admin_audit_logs"].count_documents({
        "action": "platform_fee_config_updated",
    }) == 1

    campaign = db["reward_campaigns"].find_one({"campaign_key": "green_contributor"})
    updated = update_campaign(
        campaign["campaign_id"],
        CampaignRequest(
            campaign_key="changed_key",
            name="Green Contributor Updated",
            description="Updated reward campaign",
            campaign_type="credit",
            reward_amount=12,
            active=True,
            eligible_activities=["confirmed_collection"],
            per_user_limit=1,
            starts_at=now,
        ),
        database=db,
        admin=_admin(),
    )
    assert updated["campaign_key"] == "green_contributor"
    assert db["admin_audit_logs"].count_documents({
        "action": "reward_campaign_updated",
    }) == 1

    coupon_id = "coupon-update"
    db["issued_coupons"].insert_one({
        "coupon_id": coupon_id,
        "code": "UPDATE10",
        "name": "Original coupon",
        "description": "",
        "discount_type": "percentage",
        "discount_value": 10,
        "active": True,
        "starts_at": now - timedelta(hours=1),
        "expires_at": now + timedelta(days=30),
        "total_usage_limit": 10,
        "per_user_limit": 2,
        "eligible_services": ["future_pickup"],
        "issued_count": 0,
    })
    coupon = update_coupon(
        coupon_id,
        CouponUpdate(
            name="Updated coupon",
            description="Updated coupon configuration",
            discount_type="fixed",
            discount_value=25,
            active=True,
            starts_at=now - timedelta(hours=1),
            expires_at=now + timedelta(days=60),
            total_usage_limit=20,
            per_user_limit=3,
            eligible_services=["future_pickup"],
        ),
        database=db,
        admin=_admin(),
    )
    assert coupon["discount_type"] == "fixed"
    assert coupon["discount_value"] == 25.0
    assert db["admin_audit_logs"].count_documents({
        "action": "reward_coupon_updated",
    }) == 1
