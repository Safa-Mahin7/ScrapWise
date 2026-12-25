from datetime import datetime, timezone
from decimal import Decimal, InvalidOperation
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field
from pymongo.errors import DuplicateKeyError, PyMongoError

from ..auth.dependencies import get_auth_db, has_permissions, require_roles
from ..services.pickup_fees import paise, schedule, booking_payment_config
from ..services.scrap_price_service import record_audit_event
from ..services.revenue_rewards_service import (
    ensure_default_fee_and_campaigns,
    ensure_wallet,
    get_current_fee,
    credit_reward,
)

router = APIRouter(prefix="/api/revenue-rewards", tags=["Revenue and Rewards"])


class StrictInput(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)


class FeeUpdate(StrictInput):
    society_fee_amount: Decimal | None = Field(default=None, ge=0, le=100000, decimal_places=2)
    fee_amount: Decimal = Field(ge=0, le=100000, decimal_places=2)
    reason: str = Field(min_length=3, max_length=500)


class PaymentRequest(StrictInput):
    trader_id: str = Field(min_length=1, max_length=128)
    amount: Decimal = Field(gt=0, le=100000, decimal_places=2)
    payment_reference: str = Field(min_length=1, max_length=200)
    payment_date: datetime
    notes: str | None = Field(default=None, max_length=1000)


class ReversalRequest(StrictInput):
    reason: str = Field(min_length=3, max_length=500)


class CampaignRequest(StrictInput):
    campaign_key: str = Field(min_length=2, max_length=64, pattern=r"^[a-z0-9_]+$")
    name: str = Field(min_length=2, max_length=120)
    description: str = Field(min_length=2, max_length=500)
    campaign_type: Literal["credit", "coupon"] = "credit"
    reward_amount: Decimal = Field(ge=0, le=100000, decimal_places=2)
    active: bool = True
    eligible_activities: list[str] = Field(default_factory=list, max_length=50)
    issuance_limit: int | None = Field(default=None, ge=1)
    per_user_limit: int = Field(default=1, ge=1, le=100)
    starts_at: datetime
    expires_at: datetime | None = None


class CouponRequest(StrictInput):
    code: str = Field(min_length=3, max_length=80, pattern=r"^[A-Za-z0-9_-]+$")
    name: str = Field(min_length=2, max_length=120)
    description: str = Field(default="", max_length=500)
    discount_type: Literal["percentage", "fixed"] = "percentage"
    discount_value: Decimal = Field(gt=0, le=1000000, decimal_places=2)
    active: bool = True
    starts_at: datetime
    expires_at: datetime
    total_usage_limit: int | None = Field(default=None, ge=1)
    per_user_limit: int = Field(default=1, ge=1, le=100)
    eligible_services: list[str] = Field(min_length=1, max_length=50)


class RedemptionRequest(StrictInput):
    coupon_code: str = Field(min_length=3, max_length=80)
    target_service: str = Field(min_length=2, max_length=64)


class CouponUpdate(StrictInput):
    name: str = Field(min_length=2, max_length=120)
    description: str = Field(default="", max_length=500)
    discount_type: Literal["percentage", "fixed"] = "percentage"
    discount_value: Decimal = Field(gt=0, le=1000000, decimal_places=2)
    active: bool = True
    starts_at: datetime
    expires_at: datetime
    total_usage_limit: int | None = Field(default=None, ge=1)
    per_user_limit: int = Field(default=1, ge=1, le=100)
    eligible_services: list[str] = Field(min_length=1, max_length=50)


def _admin(database, user, permission):
    if not has_permissions(user, permission):
        raise HTTPException(403, "Insufficient permissions")


def _money(value):
    try:
        d = Decimal(str(value))
        if not d.is_finite() or d < 0:
            return None
        return round(d, 2)
    except (InvalidOperation, ValueError):
        return None


class BookingPaymentVerification(StrictInput):
    amount_paise: int = Field(strict=True, gt=0, le=10_000_000)
    reference: str = Field(default="", max_length=128)


@router.post("/admin/booking-payments/{request_id}/verify")
def verify_booking_payment(request_id: str, payload: BookingPaymentVerification,
                           database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:manage")
    mode = booking_payment_config()["booking_fee_mode"]
    if mode not in ("manual", "demo"):
        raise HTTPException(409, "Separate booking payment mode is not enabled.")
    reference = payload.reference.strip().upper()
    if mode == "demo":
        reference = "DEMO-" + request_id
    elif not reference or reference.startswith("DEMO-"):
        raise HTTPException(422, "Enter the reference of a received bank payment.")
    now = datetime.now(timezone.utc)
    try:
        result = database["pickup_requests"].update_one(
            {"request_id": request_id, "status": "awaiting_fee_payment",
             "fee_collection_mode": mode, "booking_fee_status": "awaiting_verification",
             "accepted_fee_paise": payload.amount_paise},
            {"$set": {"status": "pending", "booking_fee_status": "verified",
                      "booking_payment_reference": reference,
                      "booking_verified_at": now, "booking_verified_by": admin["user_id"],
                      "updated_at": now}},
        )
    except DuplicateKeyError as exc:
        raise HTTPException(409, "Payment reference was already recorded.") from exc
    if result.modified_count != 1:
        raise HTTPException(409, "Booking or exact fee does not match an awaiting payment.")
    return {"request_id": request_id, "status": "pending",
            "payment_status": "demo_verified" if mode == "demo" else "manually_verified"}


@router.get("/admin/revenue")
def admin_revenue(database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:read_all")
    ensure_default_fee_and_campaigns(database)
    assessments = list(database["platform_fee_assessments"].find(
        {"assessment_status": {"$ne": "reconciliation_required"}}, {"_id": 0}
    ))
    payments = list(database["platform_fee_payments"].find({}, {"_id": 0}))
    by_type = {kind: sum(paise(a["fee_amount"]) for a in assessments
                         if a.get("fee_payer") == "household" and a.get("booking_type") == kind) / 100
               for kind in ("household", "society")}
    active_payments = [p for p in payments if not p.get("reversed")]
    reversed = [p for p in payments if p.get("reversed")]
    assessed = round(sum(float(a["fee_amount"]) for a in assessments), 2)
    paid = round(sum(float(p["amount"]) for p in active_payments), 2)

    booking_rows = list(database["pickup_requests"].find(
        {"fee_collection_mode": {"$in": ["manual", "demo"]}},
        {"_id": 0, "request_id": 1, "booking_type": 1, "accepted_fee_paise": 1,
         "fee_collection_mode": 1, "booking_fee_status": 1, "booking_verified_at": 1,
         "booking_payment_reference": 1, "status": 1},
    ))
    booking_paid = [r for r in booking_rows if r.get("fee_collection_mode") == "manual"
                    and r.get("booking_fee_status") == "verified"]
    booking_demo = sum(r["accepted_fee_paise"] for r in booking_rows
                       if r.get("fee_collection_mode") == "demo"
                       and r.get("booking_fee_status") == "verified") / 100
    direct_paid = sum(r["accepted_fee_paise"] for r in booking_paid) / 100
    legacy_assessed = round(assessed - sum(by_type.values()), 2)
    for row in booking_paid:
        kind = row.get("booking_type", "household")
        if kind in by_type:
            by_type[kind] = round(by_type[kind] + row["accepted_fee_paise"] / 100, 2)
    assessed = round(assessed + direct_paid, 2)
    paid = round(paid + direct_paid, 2)

    trader_ids = sorted({a.get("trader_id") for a in assessments if a.get("trader_id")})
    outstanding = []
    for trader_id in trader_ids:
        trader_assessed = sum(float(a["fee_amount"]) for a in assessments if a["trader_id"] == trader_id)
        trader_paid = sum(float(p["amount"]) for p in active_payments if p["trader_id"] == trader_id)
        balance = round(trader_assessed - trader_paid, 2)
        if balance > 0:
            trader = database["users"].find_one({"user_id": trader_id}, {"_id": 0, "full_name": 1})
            outstanding.append({"trader_id": trader_id, "trader_name": trader.get("full_name") if trader else None, "balance": balance})

    monthly_assessed = {}
    monthly_paid = {}
    for a in assessments:
        key = a["assessed_at"].strftime("%Y-%m") if isinstance(a["assessed_at"], datetime) else str(a["assessed_at"])[:7]
        monthly_assessed[key] = round(monthly_assessed.get(key, 0) + float(a["fee_amount"]), 2)
    for p in active_payments:
        key = p["payment_date"].strftime("%Y-%m") if isinstance(p["payment_date"], datetime) else str(p["payment_date"])[:7]
        monthly_paid[key] = round(monthly_paid.get(key, 0) + float(p["amount"]), 2)
    for row in booking_paid:
        date = row.get("booking_verified_at")
        if date:
            key = date.strftime("%Y-%m") if isinstance(date, datetime) else str(date)[:7]
            amount = row["accepted_fee_paise"] / 100
            monthly_assessed[key] = round(monthly_assessed.get(key, 0) + amount, 2)
            monthly_paid[key] = round(monthly_paid.get(key, 0) + amount, 2)
    return {
        "direct_booking_paid": direct_paid,
        "demo_booking_verified": booking_demo,
        "booking_payment_queue": [r for r in booking_rows if r.get("status") == "awaiting_fee_payment"],
        "verified_booking_payments": booking_paid,
        "total_completed_pickups": database["collection_transactions"].count_documents({"transaction_status": "confirmed"}),
        "assessed_revenue": assessed,
        "assessed_by_booking_type": by_type,
        "legacy_assessed": legacy_assessed,
        "paid_revenue": paid,
        "pending_revenue": round(assessed - paid, 2),
        "fee_assessment_count": len(assessments),
        "payment_record_count": len(payments),
        "active_payment_record_count": len(active_payments),
        "reversed_payment_record_count": len(reversed),
        "monthly_assessed": monthly_assessed,
        "monthly_collected": monthly_paid,
        "outstanding_trader_balances": outstanding,
    }


@router.get("/admin/fee-config")
def read_fee_config(database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:manage")
    config = get_current_fee(database)
    history = list(database["platform_fee_configs"].find({}, {"_id": 0}).sort("config_version", -1))
    fees = schedule(config)
    return {"current": {**{k: v for k, v in config.items() if k != "_id"},
                        "fee_payer": "household", "fee_amount": fees["household"] / 100,
                        "society_fee_amount": fees["society"] / 100}, "history": history}


@router.post("/admin/fee-config")
def update_fee_config(payload: FeeUpdate, database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:manage")
    now = datetime.now(timezone.utc)
    amount = round(float(payload.fee_amount), 2)
    result = {}

    def apply(session):
        current = database["platform_fee_configs"].find_one(
            {},
            sort=[("config_version", -1)],
            session=session,
        )
        if current is None:
            raise HTTPException(503, "Fee configuration is not initialized.")
        fees = schedule(current)
        society = (fees["society"] / 100 if payload.society_fee_amount is None
                   else paise(payload.society_fee_amount) / 100)
        if paise(amount) == fees["household"] and paise(society) == fees["society"]:
            raise HTTPException(409, "Fee amount is unchanged.")
        version = int(current["config_version"]) + 1
        try:
            database["platform_fee_configs"].insert_one({
                "config_id": str(uuid4()),
                "config_version": version,
                "fee_payer": "household",
                "fee_amount": amount,
                "society_fee_amount": society,
                "currency": "INR",
                "changed_by": admin["user_id"],
                "change_reason": payload.reason,
                "effective_from": now,
                "created_at": now,
            }, session=session)
        except DuplicateKeyError as error:
            raise HTTPException(409, "Fee configuration changed concurrently.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "platform_fee_config_updated",
            "platform_fee_configs",
            {"fee_amount": amount, "society_fee_amount": society, "fee_payer": "household",
             "config_version": version, "reason": payload.reason},
            session=session,
        )
        result.update({
            "config_version": version,
            "fee_amount": amount,
            "society_fee_amount": society,
            "fee_payer": "household",
            "effective_from": now,
        })

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Fee configuration transaction unavailable.") from error
    return result


@router.get("/trader/fees")
def trader_fees(database=Depends(get_auth_db), trader=Depends(require_roles("trader"))):
    assessments = list(database["platform_fee_assessments"].find(
        {"trader_id": trader["user_id"]}, {"_id": 0, "household_id": 0}
    ).sort("assessed_at", -1))
    payments = list(database["platform_fee_payments"].find(
        {"trader_id": trader["user_id"]},
        {"_id": 0, "payment_reference": 1, "payment_date": 1, "amount": 1, "reversed": 1}
    ).sort("payment_date", -1))
    assessed = round(sum(float(a["fee_amount"]) for a in assessments), 2)
    paid = round(sum(float(p["amount"]) for p in payments if not p.get("reversed")), 2)
    return {
        "completed_pickups": database["collection_transactions"].count_documents({
            "transaction_status": "confirmed",
            "collector_id": {"$in": database["users"].distinct("user_id", {
                "role": "collector", "invited_by_user_id": trader["user_id"],
            })},
        }),
        "fee_per_pickup": 0.0,
        "household_fees_withheld": sum(paise(a["fee_amount"]) for a in assessments
                                       if a.get("fee_payer") == "household") / 100,
        "legacy_trader_fees": sum(paise(a["fee_amount"]) for a in assessments
                                  if a.get("fee_payer") != "household") / 100,
        "total_assessed": assessed,
        "total_paid": paid,
        "outstanding": round(assessed - paid, 2),
        "settlement_due": round(assessed - paid, 2),
        "assessments": assessments,
        "payments": payments,
    }


def _trader_outstanding(database, trader_id, session=None):
    assessed = sum(float(a["fee_amount"]) for a in database["platform_fee_assessments"].find(
        {"trader_id": trader_id, "assessment_status": {"$ne": "reconciliation_required"}},
        {"fee_amount": 1},
        session=session,
    ))
    paid = sum(float(p["amount"]) for p in database["platform_fee_payments"].find(
        {"trader_id": trader_id, "reversed": {"$ne": True}},
        {"amount": 1},
        session=session,
    ))
    return round(assessed - paid, 2)


def _lock_trader_balance(database, trader_id, session):
    database["platform_fee_trader_locks"].update_one(
        {"trader_id": trader_id},
        {
            "$setOnInsert": {"trader_id": trader_id},
            "$inc": {"lock_revision": 1},
            "$set": {"locked_at": datetime.now(timezone.utc)},
        },
        upsert=True,
        session=session,
    )


@router.post("/admin/payments")
def record_payment(payload: PaymentRequest, database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:manage")
    trader = database["users"].find_one({"user_id": payload.trader_id, "role": "trader", "status": "active"})
    if not trader:
        raise HTTPException(404, "Active Trader not found.")
    reference = payload.payment_reference.strip()
    if not reference:
        raise HTTPException(422, "Payment reference is required.")
    payment_date = payload.payment_date
    if payment_date.tzinfo is None:
        payment_date = payment_date.replace(tzinfo=timezone.utc)
    else:
        payment_date = payment_date.astimezone(timezone.utc)
    if payment_date > datetime.now(timezone.utc):
        raise HTTPException(422, "Payment date cannot be in the future.")
    amount = round(float(payload.amount), 2)
    now = datetime.now(timezone.utc)
    result = {}

    def apply(session):
        _lock_trader_balance(database, payload.trader_id, session)
        outstanding = _trader_outstanding(database, payload.trader_id, session=session)
        if amount > outstanding:
            raise HTTPException(422, f"Payment exceeds outstanding balance of INR {outstanding:.2f}.")
        payment = {
            "payment_id": str(uuid4()),
            "trader_id": payload.trader_id,
            "amount": amount,
            "currency": "INR",
            "payment_reference": reference,
            "payment_date": payment_date,
            "recorded_by": admin["user_id"],
            "created_at": now,
            "notes": payload.notes,
            "reversed": False,
        }
        try:
            database["platform_fee_payments"].insert_one(payment, session=session)
        except DuplicateKeyError as error:
            raise HTTPException(409, "Payment reference already exists.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "platform_fee_payment_recorded",
            payload.trader_id,
            {"payment_id": payment["payment_id"], "amount": amount,
             "payment_reference": reference},
            session=session,
        )
        payment.pop("_id", None)
        result.update({
            "payment": payment,
            "remaining_balance": round(outstanding - amount, 2),
        })

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Payment transaction unavailable.") from error
    return result


@router.post("/admin/payments/{payment_id}/reverse")
def reverse_payment(payment_id: str, payload: ReversalRequest,
                    database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "revenue:manage")
    now = datetime.now(timezone.utc)

    def apply(session):
        payment = database["platform_fee_payments"].find_one(
            {"payment_id": payment_id},
            session=session,
        )
        if not payment:
            raise HTTPException(404, "Payment not found.")
        _lock_trader_balance(database, payment["trader_id"], session)
        if payment.get("reversed"):
            raise HTTPException(409, "Payment is already reversed.")
        reversed_result = database["platform_fee_payments"].update_one(
            {"payment_id": payment_id, "reversed": {"$ne": True}},
            {"$set": {"reversed": True, "reversed_at": now, "reversed_by": admin["user_id"],
                      "reversal_reason": payload.reason, "updated_at": now}},
            session=session,
        )
        if reversed_result.matched_count != 1:
            raise HTTPException(409, "Payment is already reversed.")
        try:
            database["platform_fee_payment_reversals"].insert_one({
                "reversal_id": str(uuid4()),
                "payment_id": payment_id,
                "trader_id": payment["trader_id"],
                "amount": payment["amount"],
                "reason": payload.reason,
                "reversed_by": admin["user_id"],
                "created_at": now,
            }, session=session)
        except DuplicateKeyError as error:
            raise HTTPException(409, "Payment is already reversed.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "platform_fee_payment_reversed",
            payment_id,
            {"reason": payload.reason},
            session=session,
        )

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Payment reversal transaction unavailable.") from error
    return {"payment_id": payment_id, "reversed": True}


@router.get("/household/wallet")
def household_wallet(database=Depends(get_auth_db), household=Depends(require_roles("household"))):
    ensure_wallet(database, household["user_id"])
    ensure_default_fee_and_campaigns(database)
    welcome = database["reward_campaigns"].find_one({"campaign_key": "welcome_reward", "active": True})
    if welcome and household.get("welcome_reward_rollout_eligible") is True:
        credit_reward(database, household["user_id"], welcome, f"welcome:{household['user_id']}")
    wallet = database["household_reward_wallets"].find_one(
        {"household_id": household["user_id"]}, {"_id": 0}
    )
    ledger = list(database["household_reward_ledger"].find(
        {"household_id": household["user_id"]}, {"_id": 0}
    ).sort("created_at", -1))
    now = datetime.now(timezone.utc)
    redemptions = list(database["coupon_redemptions"].find(
        {"household_id": household["user_id"]},
        {"_id": 0},
    ).sort("created_at", -1))
    redeemed_coupon_ids = {row["coupon_id"] for row in redemptions}
    all_coupons = list(database["issued_coupons"].find({}, {"_id": 0}).sort("created_at", -1))
    available = []
    expired = []
    redeemed = []
    for coupon in all_coupons:
        starts_at = coupon["starts_at"]
        expires_at = coupon["expires_at"]
        if starts_at.tzinfo is None:
            starts_at = starts_at.replace(tzinfo=timezone.utc)
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        if coupon["coupon_id"] in redeemed_coupon_ids:
            redeemed.append(coupon)
        elif expires_at < now:
            expired.append(coupon)
        elif coupon.get("active") and starts_at <= now:
            available.append(coupon)
    return {
        "wallet": wallet,
        "ledger": ledger,
        "coupons": available,
        "available_coupons": available,
        "expired_coupons": expired,
        "redeemed_coupons": redeemed,
        "redemptions": redemptions,
        "disclosure": "Simulated promotional credits only. No cash withdrawal, transfer, or external voucher.",
    }


@router.get("/admin/campaigns")
def admin_campaigns(database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "rewards:read_all")
    ensure_default_fee_and_campaigns(database)
    campaigns = list(database["reward_campaigns"].find({}, {"_id": 0}).sort("created_at", -1))
    performance = []
    for campaign in campaigns:
        issued = list(database["household_reward_ledger"].find(
            {"campaign_id": campaign["campaign_id"], "entry_type": "credit"},
            {"_id": 0},
        ))
        performance.append({
            "campaign_id": campaign["campaign_id"],
            "issued_count": len(issued),
            "issued_amount": round(sum(float(row["amount"]) for row in issued), 2),
        })
    return {"campaigns": campaigns, "performance": performance}


@router.post("/admin/campaigns")
def create_campaign(payload: CampaignRequest, database=Depends(get_auth_db),
                    admin=Depends(require_roles("admin"))):
    _admin(database, admin, "rewards:manage")
    if payload.expires_at is not None and payload.expires_at <= payload.starts_at:
        raise HTTPException(422, "Campaign expiry must follow its start date.")
    if payload.campaign_key == "ewaste_champion" and payload.active:
        raise HTTPException(
            422,
            "E-waste Champion cannot be activated without a verified e-waste collection completion event.",
        )
    now = datetime.now(timezone.utc)
    campaign = {
        "campaign_id": str(uuid4()),
        **payload.model_dump(),
        "reward_amount": float(payload.reward_amount),
        "currency": "INR",
        "issued_count": 0,
        "created_at": now,
        "updated_at": now,
        "created_by": admin["user_id"],
    }
    result = {}

    def apply(session):
        try:
            database["reward_campaigns"].insert_one(campaign, session=session)
        except DuplicateKeyError as error:
            raise HTTPException(409, "Campaign key already exists.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_campaign_created",
            campaign["campaign_id"],
            {"name": payload.name, "campaign_key": payload.campaign_key},
            session=session,
        )
        result.update(campaign)

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Campaign transaction unavailable.") from error
    result.pop("_id", None)
    return result


@router.post("/admin/campaigns/{campaign_id}")
def update_campaign(campaign_id: str, payload: CampaignRequest,
                    database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "rewards:manage")
    if payload.expires_at is not None and payload.expires_at <= payload.starts_at:
        raise HTTPException(422, "Campaign expiry must follow its start date.")
    now = datetime.now(timezone.utc)
    result = {}

    def apply(session):
        existing = database["reward_campaigns"].find_one(
            {"campaign_id": campaign_id},
            session=session,
        )
        if not existing:
            raise HTTPException(404, "Campaign not found.")
        campaign_key = existing["campaign_key"]
        if campaign_key == "ewaste_champion" and payload.active:
            raise HTTPException(
                422,
                "E-waste Champion cannot be activated without a verified e-waste collection completion event.",
            )
        changes = payload.model_dump()
        changes["campaign_key"] = campaign_key
        changes["reward_amount"] = float(payload.reward_amount)
        changes.update({"updated_at": now, "updated_by": admin["user_id"]})
        try:
            database["reward_campaigns"].update_one(
                {"campaign_id": campaign_id},
                {"$set": changes},
                session=session,
            )
        except DuplicateKeyError as error:
            raise HTTPException(409, "Campaign key already exists.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_campaign_updated",
            campaign_id,
            {"name": payload.name, "active": payload.active},
            session=session,
        )
        result.update(database["reward_campaigns"].find_one(
            {"campaign_id": campaign_id},
            {"_id": 0},
            session=session,
        ))

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Campaign update transaction unavailable.") from error
    return result


class CampaignStatusRequest(StrictInput):
    active: bool


@router.post("/admin/campaigns/{campaign_id}/status")
def update_campaign_status(
    campaign_id: str,
    payload: CampaignStatusRequest,
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    _admin(database, admin, "rewards:manage")
    now = datetime.now(timezone.utc)
    result = {}

    def apply(session):
        campaign = database["reward_campaigns"].find_one(
            {"campaign_id": campaign_id},
            session=session,
        )
        if not campaign:
            raise HTTPException(404, "Campaign not found.")
        if campaign.get("campaign_key") == "ewaste_champion" and payload.active:
            raise HTTPException(
                422,
                "E-waste Champion cannot be activated without a verified e-waste collection completion event.",
            )
        database["reward_campaigns"].update_one(
            {"campaign_id": campaign_id},
            {"$set": {"active": payload.active, "updated_at": now, "updated_by": admin["user_id"]}},
            session=session,
        )
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_campaign_status_updated",
            campaign_id,
            {"active": payload.active, "campaign_key": campaign["campaign_key"]},
            session=session,
        )
        result.update(database["reward_campaigns"].find_one(
            {"campaign_id": campaign_id},
            {"_id": 0},
            session=session,
        ))

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Campaign status transaction unavailable.") from error
    return result


@router.post("/admin/coupons")
def create_coupon(payload: CouponRequest, database=Depends(get_auth_db),
                  admin=Depends(require_roles("admin"))):
    _admin(database, admin, "rewards:manage")
    if payload.expires_at <= payload.starts_at:
        raise HTTPException(422, "Coupon expiry must follow its start date.")
    if payload.discount_type == "percentage" and payload.discount_value > 100:
        raise HTTPException(422, "Percentage discount cannot exceed 100.")
    now = datetime.now(timezone.utc)
    coupon = {
        "coupon_id": str(uuid4()),
        **payload.model_dump(),
        "code": payload.code.upper(),
        "discount_value": float(payload.discount_value),
        "currency": "INR",
        "issued_count": 0,
        "created_at": now,
        "updated_at": now,
        "created_by": admin["user_id"],
    }
    result = {}

    def apply(session):
        try:
            database["issued_coupons"].insert_one(coupon, session=session)
        except DuplicateKeyError as error:
            raise HTTPException(409, "Coupon code already exists.") from error
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_coupon_created",
            coupon["coupon_id"],
            {"code": coupon["code"]},
            session=session,
        )
        result.update(coupon)

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Coupon transaction unavailable.") from error
    result.pop("_id", None)
    return result


class CouponStatusRequest(StrictInput):
    active: bool


@router.post("/admin/coupons/{coupon_id}")
def update_coupon(
    coupon_id: str,
    payload: CouponUpdate,
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    _admin(database, admin, "rewards:manage")
    if payload.expires_at <= payload.starts_at:
        raise HTTPException(422, "Coupon expiry must follow its start date.")
    if payload.discount_type == "percentage" and payload.discount_value > 100:
        raise HTTPException(422, "Percentage discount cannot exceed 100.")
    now = datetime.now(timezone.utc)
    result = {}

    def apply(session):
        coupon = database["issued_coupons"].find_one(
            {"coupon_id": coupon_id},
            session=session,
        )
        if not coupon:
            raise HTTPException(404, "Coupon not found.")
        changes = payload.model_dump()
        changes["discount_value"] = float(payload.discount_value)
        changes.update({"updated_at": now, "updated_by": admin["user_id"]})
        database["issued_coupons"].update_one(
            {"coupon_id": coupon_id},
            {"$set": changes},
            session=session,
        )
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_coupon_updated",
            coupon_id,
            {"code": coupon["code"], "discount_type": payload.discount_type,
             "discount_value": float(payload.discount_value)},
            session=session,
        )
        result.update(database["issued_coupons"].find_one(
            {"coupon_id": coupon_id},
            {"_id": 0},
            session=session,
        ))

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Coupon update transaction unavailable.") from error
    return result


@router.post("/admin/coupons/{coupon_id}/status")
def update_coupon_status(
    coupon_id: str,
    payload: CouponStatusRequest,
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    _admin(database, admin, "rewards:manage")
    now = datetime.now(timezone.utc)
    result = {}

    def apply(session):
        coupon = database["issued_coupons"].find_one(
            {"coupon_id": coupon_id},
            session=session,
        )
        if not coupon:
            raise HTTPException(404, "Coupon not found.")
        database["issued_coupons"].update_one(
            {"coupon_id": coupon_id},
            {"$set": {"active": payload.active, "updated_at": now, "updated_by": admin["user_id"]}},
            session=session,
        )
        record_audit_event(
            database["admin_audit_logs"],
            admin["user_id"],
            "reward_coupon_status_updated",
            coupon_id,
            {"active": payload.active, "code": coupon["code"]},
            session=session,
        )
        result.update(database["issued_coupons"].find_one(
            {"coupon_id": coupon_id},
            {"_id": 0},
            session=session,
        ))

    try:
        with database.client.start_session() as session:
            session.with_transaction(apply)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Coupon status transaction unavailable.") from error
    return result


@router.get("/admin/payments")
def admin_payment_history(
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    _admin(database, admin, "revenue:read_all")
    payments = list(database["platform_fee_payments"].find(
        {}, {"_id": 0}
    ).sort("created_at", -1).limit(500))
    return {"items": payments}


@router.get("/admin/rewards")
def admin_rewards(database=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    _admin(database, admin, "rewards:read_all")
    issued = list(database["household_reward_ledger"].find(
        {"entry_type": "credit"}, {"_id": 0}
    ).sort("created_at", -1).limit(500))
    redemptions = list(database["coupon_redemptions"].find({}, {"_id": 0}).sort("created_at", -1).limit(500))
    coupons = list(database["issued_coupons"].find({}, {"_id": 0}).sort("created_at", -1).limit(500))
    return {"issued_rewards": issued, "redemptions": redemptions, "coupons": coupons}


@router.post("/household/coupons/redeem")
def redeem_coupon(payload: RedemptionRequest, database=Depends(get_auth_db),
                  household=Depends(require_roles("household"))):
    coupon = database["issued_coupons"].find_one({"code": payload.coupon_code.upper()})
    if not coupon:
        raise HTTPException(404, "Coupon not found.")
    now = datetime.now(timezone.utc)
    if not coupon.get("active"):
        raise HTTPException(409, "Coupon is inactive.")
    if payload.target_service not in coupon.get("eligible_services", []):
        raise HTTPException(409, "Coupon is not eligible for this ScrapWise service.")
    starts_at = coupon["starts_at"]
    expires_at = coupon["expires_at"]
    if starts_at.tzinfo is None:
        starts_at = starts_at.replace(tzinfo=timezone.utc)
    else:
        starts_at = starts_at.astimezone(timezone.utc)
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    else:
        expires_at = expires_at.astimezone(timezone.utc)
    if now < starts_at or now > expires_at:
        raise HTTPException(409, "Coupon is outside its validity period.")

    def redeem(session):
        current = database["issued_coupons"].find_one({"coupon_id": coupon["coupon_id"]}, session=session)
        if not current or not current.get("active"):
            raise HTTPException(409, "Coupon is inactive.")
        if payload.target_service not in current.get("eligible_services", []):
            raise HTTPException(409, "Coupon is not eligible for this ScrapWise service.")
        starts_at = current["starts_at"]
        expires_at = current["expires_at"]
        if starts_at.tzinfo is None:
            starts_at = starts_at.replace(tzinfo=timezone.utc)
        else:
            starts_at = starts_at.astimezone(timezone.utc)
        if expires_at.tzinfo is None:
            expires_at = expires_at.replace(tzinfo=timezone.utc)
        else:
            expires_at = expires_at.astimezone(timezone.utc)
        transaction_now = datetime.now(timezone.utc)
        if transaction_now < starts_at or transaction_now > expires_at:
            raise HTTPException(409, "Coupon is outside its validity period.")
        usage_limit = current.get("total_usage_limit")
        if usage_limit is not None and int(current.get("issued_count", 0)) >= int(usage_limit):
            raise HTTPException(409, "Coupon usage limit has been reached.")
        household_usage = database["coupon_redemptions"].count_documents({
            "coupon_id": current["coupon_id"], "household_id": household["user_id"], "reversed": {"$ne": True}
        })
        if household_usage >= int(current.get("per_user_limit", 1)):
            raise HTTPException(409, "Coupon per-user usage limit has been reached.")
        household_usage_key = household["user_id"].replace(".", "_")
        current_household_usage = (current.get("household_usage") or {}).get(household_usage_key, household_usage)
        if int(current_household_usage) >= int(current.get("per_user_limit", 1)):
            raise HTTPException(409, "Coupon per-user usage limit has been reached.")
        claimed = database["issued_coupons"].update_one(
            {"coupon_id": current["coupon_id"],
             "$expr": {"$and": [
                 {"$lt": [
                     {"$ifNull": ["$issued_count", 0]},
                     {"$ifNull": ["$total_usage_limit", 2147483647]},
                 ]},
                 {"$lt": [
                     {"$ifNull": [f"$household_usage.{household_usage_key}", 0]},
                     int(current.get("per_user_limit", 1)),
                 ]},
             ]}},
            {
                "$inc": {
                    "issued_count": 1,
                    f"household_usage.{household_usage_key}": 1,
                },
                "$set": {"updated_at": now},
            },
            session=session,
        )
        if claimed.matched_count != 1:
            raise HTTPException(409, "Coupon usage limit has been reached.")
        redemption_id = str(uuid4())
        database["coupon_redemptions"].insert_one({
            "redemption_id": redemption_id,
            "coupon_id": current["coupon_id"],
            "coupon_code": current["code"],
            "household_id": household["user_id"],
            "target_service": payload.target_service,
            "discount_type": current["discount_type"],
            "discount_value": current["discount_value"],
            "created_at": now,
            "reversed": False,
        }, session=session)
        return {"redemption_id": redemption_id, "coupon_code": current["code"],
                "target_service": payload.target_service, "status": "redeemed",
                "disclosure": "Simulated discount for ScrapWise services only; no external voucher or transaction alteration."}

    try:
        with database.client.start_session() as session:
            return session.with_transaction(redeem)
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(503, "Coupon redemption transaction unavailable.") from error
