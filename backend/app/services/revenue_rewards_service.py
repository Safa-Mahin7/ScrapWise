from datetime import datetime, timezone, timedelta
from uuid import uuid4

from pymongo import ASCENDING, DESCENDING
from pymongo.errors import DuplicateKeyError, PyMongoError
from fastapi import HTTPException

from .pickup_fees import DEFAULT_HOUSEHOLD_PAISE, DEFAULT_SOCIETY_PAISE, payout_preview


NOW = lambda: datetime.now(timezone.utc)


def _aware(value):
    if not isinstance(value, datetime):
        return None
    if value.tzinfo is None:
        return value.replace(tzinfo=timezone.utc)
    return value.astimezone(timezone.utc)


def ensure_revenue_reward_indexes(database):
    database["platform_fee_configs"].create_index("config_version", unique=True)
    database["pickup_requests"].create_index(
        "booking_payment_reference", unique=True,
        partialFilterExpression={"booking_payment_reference": {"$type": "string"}},
        name="unique_booking_payment_reference")
    database["platform_fee_assessments"].create_index("assessment_id", unique=True)
    database["platform_fee_assessments"].create_index("transaction_id", unique=True)
    database["platform_fee_assessments"].create_index([("trader_id", ASCENDING), ("assessed_at", DESCENDING)])
    database["platform_fee_assessments"].create_index([("household_id", ASCENDING), ("assessed_at", DESCENDING)])
    database["platform_fee_payments"].create_index("payment_id", unique=True)
    database["platform_fee_payments"].create_index(
        "payment_reference", unique=True,
    )
    database["platform_fee_payments"].create_index([("trader_id", ASCENDING), ("payment_date", DESCENDING)])
    database["platform_fee_trader_locks"].create_index("trader_id", unique=True)
    database["platform_fee_payment_reversals"].create_index("reversal_id", unique=True)
    database["platform_fee_payment_reversals"].create_index("payment_id", unique=True)
    database["reward_campaigns"].create_index("campaign_id", unique=True)
    database["reward_campaigns"].create_index("campaign_key", unique=True)
    database["household_reward_wallets"].create_index("household_id", unique=True)
    database["household_reward_ledger"].create_index("ledger_id", unique=True)
    database["household_reward_ledger"].create_index(
        "idempotency_key",
        unique=True,
        partialFilterExpression={"idempotency_key": {"$type": "string"}},
        name="unique_reward_idempotency_key",
    )
    database["household_reward_ledger"].create_index(
        [("campaign_id", ASCENDING), ("source_transaction_id", ASCENDING), ("household_id", ASCENDING)],
        unique=True,
        partialFilterExpression={"entry_type": "credit"},
        name="unique_campaign_source_issuance",
    )
    database["issued_coupons"].create_index("coupon_id", unique=True)
    database["issued_coupons"].create_index("code", unique=True)
    database["coupon_redemptions"].create_index("redemption_id", unique=True)
    database["coupon_redemptions"].create_index(
        [("coupon_id", ASCENDING), ("household_id", ASCENDING)],
        name="coupon_household_usage",
    )
    database["reward_events"].create_index("event_id", unique=True)
    database["reward_events"].create_index([("status", ASCENDING), ("created_at", ASCENDING)])
    database["reward_events"].create_index([("status", ASCENDING), ("lease_until", ASCENDING)])


def ensure_default_fee_and_campaigns(database):
    now = NOW()
    if database["platform_fee_configs"].count_documents({}) == 0:
        database["platform_fee_configs"].insert_one({
            "config_id": str(uuid4()),
            "config_version": 1,
            "fee_payer": "household",
            "fee_amount": DEFAULT_HOUSEHOLD_PAISE / 100,
            "society_fee_amount": DEFAULT_SOCIETY_PAISE / 100,
            "currency": "INR",
            "changed_by": "system",
            "change_reason": "Initial platform fee configuration",
            "effective_from": now,
            "created_at": now,
        })
    defaults = [
        ("welcome_reward", "Welcome Reward", "₹5 promotional credit for newly activated households", 5.0,
         ["household_activation"]),
        ("green_contributor", "Green Contributor", "₹10 promotional credit for the first confirmed completed pickup", 10.0,
         ["confirmed_collection"]),
        ("ewaste_champion", "E-waste Champion", "Verified e-waste collection reward", 15.0,
         ["verified_ewaste_collection"]),
    ]
    for key, name, description, amount, eligible in defaults:
        if database["reward_campaigns"].find_one({"campaign_key": key}) is None:
            database["reward_campaigns"].insert_one({
                "campaign_id": str(uuid4()),
                "campaign_key": key,
                "name": name,
                "description": description,
                "campaign_type": "credit",
                "reward_amount": amount,
                "currency": "INR",
                "active": key != "ewaste_champion",
                "eligible_activities": eligible,
                "issuance_limit": None,
                "per_user_limit": 1,
                "issued_count": 0,
                "starts_at": now,
                "expires_at": None,
                "created_at": now,
                "updated_at": now,
            })


def get_current_fee(database):
    ensure_default_fee_and_campaigns(database)
    return database["platform_fee_configs"].find_one(
        {}, sort=[("config_version", DESCENDING)]
    )


def resolve_validated_trader(database, transaction, pickup, session=None):
    collector_id = transaction.get("collector_id")
    if not collector_id:
        return None
    collector = database["users"].find_one(
        {"user_id": collector_id, "role": "collector", "status": "active", "phone_verified": True},
        session=session,
    )
    trader_id = pickup.get("assigned_trader_id")
    if (
        collector is None
        or not isinstance(trader_id, str)
        or not trader_id
        or collector.get("invited_by_user_id") != trader_id
        or pickup.get("assigned_collector_id") != collector_id
        or pickup.get("collection_transaction_id") != transaction["transaction_id"]
    ):
        return None
    trader = database["users"].find_one(
        {"user_id": trader_id, "role": "trader", "status": "active", "phone_verified": True},
        session=session,
    )
    return trader["user_id"] if trader else None


def create_completion_records(database, transaction, pickup, session):
    now = NOW()
    if transaction["transaction_status"] != "confirmed":
        raise ValueError("Only confirmed collections can be assessed.")
    trader_id = resolve_validated_trader(database, transaction, pickup, session=session)
    preview = payout_preview(transaction["total_amount"], pickup)
    if preview["convenience_fee"] and (
        not trader_id
        or pickup.get("household_id") != transaction["household_id"]
        or pickup.get("request_id") != transaction["request_id"]
    ):
        raise ValueError("Could not verify the collection for this fee.")
    if any(transaction.get(k, default) != preview[k] for k, default in (
        ("booking_type", "household"),
        ("convenience_fee", 0),
        ("household_payout", transaction["total_amount"]),
    )):
        raise ValueError("The saved payout differs from the original booking. Review the collection.")

    # The household funds the deduction. The trader only forwards the withheld amount.
    amount = preview["convenience_fee"]
    assessment = {
        "assessment_id": str(uuid4()),
        "transaction_id": transaction["transaction_id"],
        "request_id": transaction["request_id"],
        "trader_id": trader_id,
        "household_id": transaction["household_id"],
        "fee_payer": "household",
        "booking_type": preview["booking_type"],
        "fee_amount": amount,
        "currency": "INR",
        "config_version": pickup.get("fee_config_version"),
        "assessment_status": "pending" if amount else "waived",
        "assessed_at": now,
        "created_at": now,
    }
    if not trader_id:
        assessment.update(assessment_status="reconciliation_required",
                          reconciliation_reason="Missing or ambiguous settlement assignment.")
    if pickup.get("fee_collection_mode") not in ("manual", "demo"):
        database["platform_fee_assessments"].insert_one(assessment, session=session)

    event_id = f"green:{transaction['household_id']}:{transaction['transaction_id']}"
    database["reward_events"].insert_one({
        "_id": event_id,
        "event_id": event_id,
        "event_type": "green_contributor",
        "household_id": transaction["household_id"],
        "source_transaction_id": transaction["transaction_id"],
        "status": "pending",
        "attempt_count": 0,
        "created_at": now,
        "updated_at": now,
    }, session=session)
    return assessment


def ensure_wallet(database, household_id, session=None):
    now = NOW()
    result = database["household_reward_wallets"].update_one(
        {"household_id": household_id},
        {"$setOnInsert": {
            "household_id": household_id,
            "balance": 0.0,
            "total_earned": 0.0,
            "total_redeemed": 0.0,
            "created_at": now,
            "updated_at": now,
        }},
        upsert=True,
        session=session,
    )
    return database["household_reward_wallets"].find_one(
        {"household_id": household_id}, session=session
    )


def credit_reward(database, household_id, campaign, source_transaction_id, session=None):
    result = {"credited": False}

    def apply(session):
        now = NOW()
        current = database["reward_campaigns"].find_one(
            {"campaign_id": campaign["campaign_id"]},
            session=session,
        )
        if not current or not current.get("active"):
            return result
        starts_at = _aware(current.get("starts_at"))
        expires_at = _aware(current.get("expires_at"))
        if starts_at is not None and now < starts_at:
            return result
        if expires_at is not None and now > expires_at:
            return result

        campaign_id = current["campaign_id"]
        ledger_filter = {
            "campaign_id": campaign_id,
            "source_transaction_id": source_transaction_id,
            "household_id": household_id,
            "entry_type": "credit",
        }
        if database["household_reward_ledger"].find_one(ledger_filter, session=session):
            return result

        limit = int(current.get("per_user_limit") or 1)
        already = database["household_reward_ledger"].count_documents({
            "campaign_id": campaign_id,
            "household_id": household_id,
            "entry_type": "credit",
        }, session=session)
        if already >= limit:
            return result

        issuance_limit = current.get("issuance_limit")
        campaign_filter = {"campaign_id": campaign_id, "active": True}
        campaign_update = {"$inc": {"issued_count": 1}}
        if issuance_limit is not None:
            campaign_filter["$expr"] = {
                "$lt": [{"$ifNull": ["$issued_count", 0]}, int(issuance_limit)]
            }
        claimed = database["reward_campaigns"].update_one(
            campaign_filter,
            campaign_update,
            session=session,
        )
        if claimed.matched_count != 1:
            return result

        amount = round(float(current["reward_amount"]), 2)
        if amount < 0:
            raise HTTPException(500, "Invalid reward campaign configuration")

        ensure_wallet(database, household_id, session=session)
        ledger_id = str(uuid4())
        try:
            database["household_reward_ledger"].insert_one({
                "ledger_id": ledger_id,
                "idempotency_key": f"{campaign_id}:{household_id}:{source_transaction_id}",
                "household_id": household_id,
                "campaign_id": campaign_id,
                "source_transaction_id": source_transaction_id,
                "entry_type": "credit",
                "amount": amount,
                "currency": "INR",
                "description": current["name"],
                "created_at": now,
            }, session=session)
        except DuplicateKeyError:
            return result
        database["household_reward_wallets"].update_one(
            {"household_id": household_id},
            {"$inc": {"balance": amount, "total_earned": amount},
             "$set": {"updated_at": now}},
            session=session,
        )
        result["credited"] = True
        return result

    if session is not None:
        apply(session)
        return result["credited"]
    with database.client.start_session() as mongo_session:
        mongo_session.with_transaction(apply)
    return result["credited"]


def process_pending_reward_events(database):
    now = NOW()
    lease_until = now + timedelta(minutes=5)
    stale_before = now
    pending = list(database["reward_events"].find({
        "$or": [
            {"status": "pending"},
            {"status": "processing", "lease_until": {"$lte": stale_before}},
        ]
    }).sort("created_at", ASCENDING).limit(100))
    for event in pending:
        claimed = database["reward_events"].update_one(
            {
                "event_id": event["event_id"],
                "$or": [
                    {"status": "pending"},
                    {"status": "processing", "lease_until": {"$lte": stale_before}},
                ],
            },
            {
                "$set": {
                    "status": "processing",
                    "processing_at": now,
                    "lease_until": lease_until,
                    "updated_at": now,
                },
                "$inc": {"attempt_count": 1},
            },
        )
        if claimed.matched_count != 1:
            continue
        try:
            if event["event_type"] == "green_contributor":
                campaign = database["reward_campaigns"].find_one({"campaign_key": "green_contributor"})
                if campaign and campaign.get("active"):
                    credit_reward(
                        database,
                        event["household_id"],
                        campaign,
                        event["source_transaction_id"],
                    )
            database["reward_events"].update_one(
                {"event_id": event["event_id"]},
                {"$set": {"status": "processed", "processed_at": NOW(), "updated_at": NOW()}},
            )
        except (HTTPException, PyMongoError, DuplicateKeyError) as error:
            database["reward_events"].update_one(
                {"event_id": event["event_id"]},
                {"$set": {"status": "pending", "last_error": str(error), "updated_at": NOW()}},
            )
