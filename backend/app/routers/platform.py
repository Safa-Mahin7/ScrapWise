from collections import Counter
from math import floor
from datetime import datetime, timezone
from typing import Literal
from uuid import uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, status
from pydantic import BaseModel, ConfigDict, Field
from pymongo import DESCENDING
from pymongo.errors import PyMongoError

from ..auth.dependencies import current_user, get_auth_db, has_permissions, require_roles
from ..services.scrap_price_service import record_audit_event
from ..services.trader_dispatch import assignment_owner_matches, eligible_pickup_filter
from .pickup_requests import BALLARI_LOCALITIES, pickup_heatmap_data

router = APIRouter(
    prefix="/api/platform",
    tags=["Platform Management & Intelligence"],
)

STANDARD_MATERIALS = [
    {"material_id": "newspaper", "label": "Newspaper", "category": "paper", "quality_grades": ["standard", "clean"], "active": True},
    {"material_id": "old_books", "label": "Old Books & Notebooks", "category": "paper", "quality_grades": ["standard", "sorted"], "active": True},
    {"material_id": "cardboard", "label": "Cardboard & Cartons", "category": "paper", "quality_grades": ["standard", "dry"], "active": True},
    {"material_id": "pet_plastic", "label": "PET Plastic Bottles", "category": "plastic", "quality_grades": ["standard", "clear"], "active": True},
    {"material_id": "mixed_plastic", "label": "Mixed / Hard Plastic", "category": "plastic", "quality_grades": ["standard", "mixed"], "active": True},
    {"material_id": "iron", "label": "Iron & Cast Iron", "category": "metal", "quality_grades": ["standard", "heavy"], "active": True},
    {"material_id": "steel", "label": "Steel & Stainless Steel", "category": "metal", "quality_grades": ["standard", "grade_a"], "active": True},
    {"material_id": "aluminium", "label": "Aluminium", "category": "metal", "quality_grades": ["standard", "clean"], "active": True},
    {"material_id": "copper", "label": "Copper & Brass", "category": "metal", "quality_grades": ["standard", "stripped"], "active": True},
    {"material_id": "glass", "label": "Glass Bottles", "category": "glass", "quality_grades": ["standard"], "active": True},
    {"material_id": "clothes", "label": "Old Textiles / Clothes", "category": "textile", "quality_grades": ["standard"], "active": True},
    {"material_id": "other", "label": "Other Dry Scrap", "category": "other", "quality_grades": ["standard"], "active": True},
]


class PlatformInput(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")


class UserStatusActionRequest(PlatformInput):
    reason: str = Field(min_length=3, max_length=500)


class MaterialConfigRequest(PlatformInput):
    material_id: str = Field(min_length=1, max_length=64, pattern=r"^[a-z0-9_]+$")
    label: str = Field(min_length=1, max_length=120)
    category: str = Field(min_length=1, max_length=64)
    quality_grades: list[str] = Field(default_factory=lambda: ["standard"], max_length=25)
    active: bool = True


class LocalityServiceAreaRequest(PlatformInput):
    locality_id: str = Field(min_length=1, max_length=64)
    active: bool = True
    service_notes: str | None = Field(default=None, max_length=300)


class EwastePartnerRequest(PlatformInput):
    name: str = Field(min_length=2, max_length=160)
    partner_type: Literal["recycler", "refurbisher", "collection_center"]
    locality_id: str = Field(min_length=1, max_length=64)
    authorization_ref: str = Field(min_length=2, max_length=120)
    contact_info: str = Field(min_length=3, max_length=200)
    recovery_guidance: str | None = Field(default=None, max_length=500)
    verified: bool = False


class TraderServiceProfileRequest(PlatformInput):
    service_localities: list[str] = Field(default_factory=list, max_length=100)
    supported_materials: list[str] = Field(default_factory=list, max_length=100)


def _now_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def _account_admin(admin=Depends(require_roles("admin"))):
    if not has_permissions(admin, "accounts:manage"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    return admin



@router.get("/admin/overview")
def platform_admin_overview(
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    try:
        users = database["users"]
        pickups = database["pickup_requests"]
        txns = database["collection_transactions"]

        can_accounts = has_permissions(admin, "accounts:manage")
        can_pickups = has_permissions(admin, "pickups:read_all")
        can_prices = has_permissions(admin, "prices:manage")
        can_txns = has_permissions(admin, "transactions:read_all")

        payload: dict = {}
        if can_accounts:
            payload.update({
                "households": users.count_documents({"role": "household"}),
                "traders": users.count_documents({"role": "trader", "status": "active", "phone_verified": True}),
                "collectors": users.count_documents({"role": "collector", "status": "active", "phone_verified": True}),
                "applications": users.count_documents({"role": "trader", "status": "pending_approval"}),
            })
        if can_pickups:
            payload.update({
                "pending_pickups": pickups.count_documents({
                    "status": "pending",
                    "collection_transaction_id": {"$exists": False},
                    "$or": [{"assigned_collector_id": {"$exists": False}}, {"assigned_collector_id": None}],
                }),
                "assigned_pickups": pickups.count_documents({
                    "status": "pending",
                    "collection_transaction_id": {"$exists": False},
                    "assigned_collector_id": {"$type": "string", "$ne": ""},
                }),
            })
        if can_txns:
            payload.update({
                "completed_collections": txns.count_documents({"transaction_status": "confirmed"}),
                "awaiting_confirmation_transactions": txns.count_documents({"transaction_status": "awaiting_household_confirmation"}),
                "disputed_transactions": txns.count_documents({"transaction_status": "disputed"}),
            })
        if can_prices:
            payload["pending_price_reports"] = database["scrap_prices"].count_documents({
                "source_type": "trader_report",
                "verification_status": "pending",
            })
        if can_accounts:
            payload["recent_activity"] = list(
                database["admin_audit_logs"].find({}, {"_id": 0}).sort("created_at", DESCENDING).limit(10)
            )
        return payload
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not load platform overview.") from error


def _change_account_status(database, admin, user_id, reason, *, suspend):
    expected = "active" if suspend else "suspended"
    updated = "suspended" if suspend else "active"
    action = "user_suspended" if suspend else "user_reactivated"
    now = datetime.now(timezone.utc)
    changes = {"$set": {"status": updated, "updated_at": now}}
    if suspend:
        changes["$set"]["suspension_reason"] = reason
        changes["$inc"] = {"auth_version": 1}
    else:
        changes["$unset"] = {"suspension_reason": ""}

    def commit(session):
        users = database["users"]
        target = users.find_one({"user_id": user_id}, session=session)
        if target is None:
            raise HTTPException(status_code=404, detail="User not found.")
        if target.get("role") == "admin":
            raise HTTPException(status_code=403, detail="Cannot change an admin account's status.")
        result = users.update_one(
            {"user_id": user_id, "role": {"$ne": "admin"}, "status": expected},
            changes,
            session=session,
        )
        if not result.matched_count:
            raise HTTPException(status_code=409, detail="Account status does not allow this action.")
        if suspend:
            database["auth_sessions"].update_many(
                {"user_id": user_id, "revoked": False},
                {"$set": {"revoked": True}},
                session=session,
            )
        record_audit_event(
            database["admin_audit_logs"], admin["user_id"], action, user_id,
            {"reason": reason}, session=session,
        )

    try:
        with database.client.start_session() as session:
            session.with_transaction(commit)
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not change account status.") from error
    return {"user_id": user_id, "status": updated}


@router.post("/admin/users/{user_id}/suspend")
def suspend_user_account(
    user_id: str,
    payload: UserStatusActionRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    return _change_account_status(database, admin, user_id, payload.reason, suspend=True)


@router.post("/admin/users/{user_id}/reactivate")
def reactivate_user_account(
    user_id: str,
    payload: UserStatusActionRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    return _change_account_status(database, admin, user_id, payload.reason, suspend=False)


@router.get("/admin/audit-logs")
def get_admin_audit_logs(
    offset: int = Query(0, ge=0),
    limit: int = Query(25, ge=1, le=100),
    target_id: str | None = Query(None, max_length=128),
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    query = {"target_id": target_id} if target_id else {}
    rows = list(database["admin_audit_logs"].find(query, {"_id": 0}).sort("created_at", DESCENDING).skip(offset).limit(limit + 1))
    return {"items": rows[:limit], "has_more": len(rows) > limit}



@router.get("/admin/pickups")
def admin_enhanced_pickups(
    locality_id: str | None = Query(default=None),
    assignment_state: Literal["unassigned", "assigned"] | None = Query(default=None),
    status_filter: str | None = Query(default=None, alias="status"),
    offset: int = Query(0, ge=0),
    limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    if not has_permissions(admin, "pickups:read_all"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")

    query: dict = {}
    if locality_id:
        query["locality_id"] = locality_id
    if status_filter:
        query["status"] = status_filter
    if assignment_state == "unassigned":
        query["$or"] = [{"assigned_collector_id": {"$exists": False}}, {"assigned_collector_id": None}]
    elif assignment_state == "assigned":
        query["assigned_collector_id"] = {"$type": "string", "$ne": ""}

    rows = list(
        database["pickup_requests"]
        .find(query, {
            "_id": 0, "request_id": 1, "locality_id": 1, "materials": 1,
            "preferred_date": 1, "preferred_time_slot": 1, "status": 1,
            "assigned_collector_id": 1, "assigned_by_user_id": 1, "assigned_trader_id": 1,
            "collection_transaction_id": 1, "cluster_id": 1, "cluster_status": 1,
            "created_at": 1,
        })
        .sort("_id", -1)
        .skip(offset)
        .limit(limit + 1)
    )
    items = rows[:limit]
    has_more = len(rows) > limit

    collector_ids = list({r["assigned_collector_id"] for r in items if r.get("assigned_collector_id")})
    trader_ids = list({r["assigned_by_user_id"] for r in items if r.get("assigned_by_user_id")})
    txn_ids = list({r["collection_transaction_id"] for r in items if r.get("collection_transaction_id")})

    user_map = {}
    if collector_ids or trader_ids:
        for u in database["users"].find({"user_id": {"$in": collector_ids + trader_ids}}, {"_id": 0, "user_id": 1, "full_name": 1}):
            user_map[u["user_id"]] = u.get("full_name")

    txn_map = {}
    if txn_ids:
        for t in database["collection_transactions"].find(
            {"transaction_id": {"$in": txn_ids}},
            {"_id": 0, "transaction_id": 1, "transaction_status": 1},
        ):
            txn_map[t["transaction_id"]] = t

    for item in items:
        if item.get("assigned_collector_id"):
            item["collector_name"] = user_map.get(item["assigned_collector_id"])
            item["assignment_state"] = "assigned"
        else:
            item["assignment_state"] = "unassigned"
        if item.get("assigned_by_user_id"):
            item["assigned_by_name"] = user_map.get(item["assigned_by_user_id"])
        tx = txn_map.get(item.get("collection_transaction_id"))
        if tx:
            item["transaction_status"] = tx.get("transaction_status")

    return {"items": items, "has_more": has_more}


@router.get("/admin/reports")
def platform_reports(
    days: int = Query(30, ge=1, le=90),
    database=Depends(get_auth_db),
    admin=Depends(require_roles("admin")),
):
    from datetime import timedelta
    from ..services.scrap_price_service import BALLARI_TZ

    if not has_permissions(admin, "transactions:read_all"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    today = datetime.now(BALLARI_TZ).date()
    start = today - timedelta(days=days - 1)
    start_dt = datetime.combine(start, datetime.min.time(), BALLARI_TZ)
    end_dt = datetime.combine(today + timedelta(days=1), datetime.min.time(), BALLARI_TZ)

    def summary(field, **metrics):
        return [
            {"$group": {"_id": field, **metrics}},
            {"$sort": {"_id": 1}},
            {"$limit": 200},
            {"$project": {"_id": 0, "key": "$_id", **{name: 1 for name in metrics}}},
        ]

    source = {"$convert": {"input": "$weighed_at", "to": "date", "onError": None, "onNull": None}}
    count = {"collections": {"$sum": 1}}
    confirmed = {"$match": {"transaction_status": "confirmed"}}
    try:
        rows = list(database["collection_transactions"].aggregate([
            {"$set": {"weighed_date": source, "record_weight": {"$sum": "$materials.actual_weight_kg"}}},
            {"$match": {"weighed_date": {"$gte": start_dt, "$lt": end_dt}}},
            {"$facet": {
                "outcomes": summary("$transaction_status", **count),
                "by_locality": [confirmed, *summary("$locality_id", **count, weight_kg={"$sum": "$record_weight"})],
                "totals": [confirmed, *summary(None, **count, weight_kg={"$sum": "$record_weight"},
                                               value_inr={"$sum": "$total_amount"})],
                "by_week": [confirmed, *summary(
                    {"$dateToString": {"format": "%G-W%V", "date": "$weighed_date", "timezone": "Asia/Kolkata"}},
                    **count, weight_kg={"$sum": "$record_weight"},
                )],
                "by_month": [confirmed, *summary(
                    {"$dateToString": {"format": "%Y-%m", "date": "$weighed_date", "timezone": "Asia/Kolkata"}},
                    **count, weight_kg={"$sum": "$record_weight"},
                )],
                "by_collector": [confirmed, *summary("$collector_id", **count)],
                "by_trader": [
                    confirmed,
                    {"$lookup": {"from": "users", "localField": "collector_id", "foreignField": "user_id", "as": "collector"}},
                    {"$unwind": "$collector"},
                    {"$match": {"collector.invited_by_user_id": {"$type": "string"}}},
                    *summary("$collector.invited_by_user_id", **count),
                ],
                "by_day": [confirmed, *summary(
                    {"$dateToString": {"format": "%Y-%m-%d", "date": "$weighed_date", "timezone": "Asia/Kolkata"}},
                    **count,
                )],
                "by_material": [
                    confirmed,
                    {"$unwind": "$materials"},
                    *summary("$materials.material_type", weight_kg={"$sum": "$materials.actual_weight_kg"}),
                ],
            }},
        ]))[0]
        if has_permissions(admin, "pickups:read_all"):
            rows["pickup_requests"] = database["pickup_requests"].count_documents({
                "created_at": {"$gte": start_dt, "$lt": end_dt},
            })
            rows["booking_slots"] = list(database["pickup_requests"].aggregate([
                {"$match": {"created_at": {"$gte": start_dt, "$lt": end_dt}}},
                {"$set": {"booking_date": {"$convert": {
                    "input": "$preferred_date", "to": "date", "onError": None, "onNull": None,
                }}}},
                {"$match": {"booking_date": {"$ne": None}}},
                {"$group": {"_id": {"weekday": {"$isoDayOfWeek": "$booking_date"},
                                    "slot": "$preferred_time_slot"}, "requests": {"$sum": 1}}},
                {"$sort": {"requests": -1}}, {"$limit": 100},
                {"$project": {"_id": 0, "weekday": "$_id.weekday", "slot": "$_id.slot", "requests": 1}},
            ]))
        return {"start_date": start.isoformat(), "end_date": today.isoformat(), **rows}
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not load collection reports.") from error


@router.get("/materials")
def list_platform_materials(
    include_inactive: bool = Query(default=False),
    database=Depends(get_auth_db),
    user=Depends(current_user),
):
    custom = {
        doc["material_id"]: doc
        for doc in database["platform_materials"].find({}, {"_id": 0})
    }
    merged = []
    seen = set()
    for base in STANDARD_MATERIALS:
        mid = base["material_id"]
        seen.add(mid)
        item = {**base, **custom[mid]} if mid in custom else dict(base)
        if include_inactive or item.get("active", True):
            merged.append(item)
    for mid, doc in custom.items():
        if mid not in seen and (include_inactive or doc.get("active", True)):
            merged.append(doc)
    return {"materials": merged}


def active_materials(database):
    return list_platform_materials(include_inactive=False, database=database)["materials"]


@router.post("/admin/materials")
def upsert_platform_material(
    payload: MaterialConfigRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    mid = payload.material_id.strip().lower()
    doc = {
        "material_id": mid,
        "label": payload.label.strip(),
        "category": payload.category.strip().lower(),
        "quality_grades": [g.strip().lower() for g in payload.quality_grades if g.strip()] or ["standard"],
        "active": payload.active,
        "updated_at": _now_iso(),
    }
    database["platform_materials"].update_one({"material_id": mid}, {"$set": doc}, upsert=True)
    record_audit_event(database["admin_audit_logs"], admin["user_id"], "material_updated", mid, doc)
    return doc


@router.get("/localities")
def list_platform_localities(
    database=Depends(get_auth_db),
    user=Depends(current_user),
):
    overrides = {
        doc["locality_id"]: doc
        for doc in database["platform_localities"].find({}, {"_id": 0})
    }
    result = []
    for loc in BALLARI_LOCALITIES:
        lid = loc["locality_id"]
        ov = overrides.get(lid, {})
        result.append({
            **loc,
            "active": ov.get("active", True),
            "service_notes": ov.get("service_notes"),
        })
    return {"city": "Ballari", "localities": result}


@router.post("/admin/localities/service-area")
def update_locality_service_area(
    payload: LocalityServiceAreaRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    valid_ids = {loc["locality_id"] for loc in BALLARI_LOCALITIES}
    lid = payload.locality_id.strip().lower()
    if lid not in valid_ids:
        raise HTTPException(status_code=404, detail="Verified Ballari locality not found.")
    doc = {
        "locality_id": lid,
        "active": payload.active,
        "service_notes": payload.service_notes.strip() if payload.service_notes else None,
        "updated_at": _now_iso(),
    }
    database["platform_localities"].update_one({"locality_id": lid}, {"$set": doc}, upsert=True)
    record_audit_event(database["admin_audit_logs"], admin["user_id"], "locality_service_updated", lid, doc)
    return doc


# E-WASTE RECOVERY PARTNERS & GUIDANCE

@router.get("/ewaste/partners")
def list_ewaste_partners(
    database=Depends(get_auth_db),
    user=Depends(current_user),
):
    items = list(database["ewaste_partners"].find({"verified": True}, {"_id": 0, "created_by_user_id": 0}).limit(100))
    return {
        "partners": items,
        "note": "Verified e-waste recovery and refurbisher partners in Ballari region.",
    }


@router.get("/admin/ewaste/partners")
def list_admin_ewaste_partners(
    offset: int = Query(0, ge=0),
    limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    rows = list(database["ewaste_partners"].find({}, {"_id": 0, "created_by_user_id": 0})
                .sort("partner_id", 1).skip(offset).limit(limit + 1))
    return {"items": rows[:limit], "has_more": len(rows) > limit}


def _partner_fields(payload):
    if payload.locality_id not in {loc["locality_id"] for loc in BALLARI_LOCALITIES}:
        raise HTTPException(status_code=422, detail="Unknown locality.")
    return {**payload.model_dump(), "updated_at": _now_iso()}


@router.post("/admin/ewaste/partners", status_code=status.HTTP_201_CREATED)
def add_ewaste_partner(
    payload: EwastePartnerRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    partner_id = str(uuid4())
    doc = {
        **_partner_fields(payload),
        "partner_id": partner_id,
        "created_at": _now_iso(),
        "created_by_user_id": admin["user_id"],
    }
    database["ewaste_partners"].insert_one(doc)
    record_audit_event(database["admin_audit_logs"], admin["user_id"], "ewaste_partner_added", partner_id, {"name": payload.name})
    doc.pop("_id", None)
    return doc


@router.post("/admin/ewaste/partners/{partner_id}")
def edit_ewaste_partner(
    partner_id: str,
    payload: EwastePartnerRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    fields = _partner_fields(payload)
    result = database["ewaste_partners"].update_one({"partner_id": partner_id}, {"$set": fields})
    if not result.matched_count:
        raise HTTPException(status_code=404, detail="Recovery partner not found.")
    record_audit_event(database["admin_audit_logs"], admin["user_id"], "ewaste_partner_updated", partner_id, {"name": payload.name})
    return {"partner_id": partner_id, **fields}


# TRADER DISPATCH & TEAM MANAGEMENT

def _service_request(user):
    request = user.get("service_profile_request")
    return request if isinstance(request, dict) else None


def _service_fields(database, payload):
    localities = sorted(set(payload.service_localities))
    materials = sorted(set(payload.supported_materials))
    valid_localities = {row["locality_id"] for row in list_platform_localities(database)["localities"] if row["active"]}
    valid_materials = {row["material_id"] for row in active_materials(database)}
    if not localities or not materials or not set(localities) <= valid_localities or not set(materials) <= valid_materials:
        raise HTTPException(422, "Select active service localities and materials.")
    return {"service_localities": localities, "supported_materials": materials}


@router.post("/trader/service-request", status_code=202)
def submit_trader_service_request(payload: TraderServiceProfileRequest,
                                  database=Depends(get_auth_db),
                                  trader=Depends(require_roles("trader"))):
    fields = _service_fields(database, payload)
    request = {**fields, "status": "pending", "request_id": str(uuid4()),
               "submitted_at": datetime.now(timezone.utc)}
    result = database["users"].update_one(
        {"user_id": trader["user_id"], "role": "trader",
         "service_profile_request.status": {"$ne": "pending"}},
        {"$set": {"service_profile_request": request}},
    )
    if not result.matched_count:
        raise HTTPException(409, "A service profile request is already pending.")
    return request


@router.get("/admin/traders/{trader_id}/service-request")
def read_trader_service_request(trader_id: str, database=Depends(get_auth_db),
                                admin=Depends(_account_admin)):
    user = database["users"].find_one({"user_id": trader_id, "role": "trader"},
                                     {"_id": 0, "service_profile_request": 1})
    if user is None:
        raise HTTPException(404, "Trader not found.")
    return {"request": _service_request(user)}


class ServiceReview(PlatformInput):
    request_id: str = Field(min_length=1, max_length=64)
    approve: bool
    reason: str = Field(default="", max_length=500)


@router.post("/admin/traders/{trader_id}/service-request")
def review_trader_service_request(trader_id: str, payload: ServiceReview,
                                  database=Depends(get_auth_db), admin=Depends(_account_admin)):
    query = {"user_id": trader_id, "role": "trader", "status": "active",
             "phone_verified": True, "service_profile_request.request_id": payload.request_id,
             "service_profile_request.status": "pending"}
    user = database["users"].find_one(query)
    if user is None:
        raise HTTPException(409, "The request is no longer pending.")
    request = user["service_profile_request"]
    fields = (_service_fields(database, TraderServiceProfileRequest.model_validate({
        key: request[key] for key in ("service_localities", "supported_materials")
    })) if payload.approve else {})
    decision = {**request, "status": "approved" if payload.approve else "rejected",
                "reason": payload.reason, "reviewed_at": datetime.now(timezone.utc),
                "reviewed_by": admin["user_id"]}
    if payload.approve:
        fields["service_profile_verified"] = True
    if not database["users"].update_one(query, {"$set": {
        **fields, "service_profile_request": decision,
    }}).matched_count:
        raise HTTPException(409, "The request is no longer pending.")
    record_audit_event(database["admin_audit_logs"], admin["user_id"],
                       "trader_service_request_reviewed", trader_id,
                       {"request_id": payload.request_id, "status": decision["status"]})
    return {"status": decision["status"]}


@router.get("/trader/profile")
def get_trader_profile(
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    user = trader
    return {
        "service_request": _service_request(user),
        "user_id": trader["user_id"],
        "full_name": user.get("full_name"),
        "business_name": user.get("business_name"),
        "business_address": user.get("business_address"),
        "service_profile_verified": user.get("service_profile_verified") is True,
        "service_localities": user.get("service_localities", []),
        "supported_materials": user.get("supported_materials", []),
    }


@router.post("/admin/traders/{trader_id}/service-area")
def update_trader_profile(
    trader_id: str,
    payload: TraderServiceProfileRequest,
    database=Depends(get_auth_db),
    admin=Depends(_account_admin),
):
    valid_localities = {loc["locality_id"] for loc in list_platform_localities(database, admin)["localities"] if loc["active"]}
    valid_materials = {row["material_id"] for row in active_materials(database)}
    localities = sorted(set(payload.service_localities))
    materials = sorted(set(payload.supported_materials))
    if not set(localities) <= valid_localities or not set(materials) <= valid_materials:
        raise HTTPException(status_code=422, detail="Unknown locality or material.")
    fields = {
        "service_localities": localities,
        "supported_materials": materials,
        "service_profile_verified": True,
    }
    result = database["users"].update_one(
        {"user_id": trader_id, "role": "trader", "status": "active", "phone_verified": True},
        {"$set": {**fields, "updated_at": datetime.now(timezone.utc)}},
    )
    if not result.matched_count:
        raise HTTPException(status_code=404, detail="Active trader not found.")
    record_audit_event(database["admin_audit_logs"], admin["user_id"], "trader_service_area_updated", trader_id, fields)
    return fields


@router.get("/trader/opportunities")
def list_trader_opportunities(
    offset: int = Query(0, ge=0),
    limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    query = eligible_pickup_filter(trader, database)
    if query is None:
        return {"count": 0, "opportunities": [], "has_more": False}
    docs = list(
        database["pickup_requests"].find(query, {
            "_id": 0, "request_id": 1, "locality_id": 1, "materials": 1,
            "preferred_date": 1, "preferred_time_slot": 1, "booking_type": 1,
        }).sort([("created_at", 1), ("request_id", 1)]).skip(offset).limit(limit + 1)
    )
    return {"count": len(docs[:limit]), "opportunities": docs[:limit], "has_more": len(docs) > limit}


@router.get("/trader/collectors")
def list_trader_team_collectors(
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    collectors = list(
        database["users"].find({
            "role": "collector",
            "invited_by_user_id": trader["user_id"],
            "status": "active",
            "phone_verified": True,
        }, {
            "_id": 0, "user_id": 1, "full_name": 1, "mobile": 1, "status": 1, "created_at": 1,
        })
    )
    # Add counts of active assigned pickups
    collector_ids = [c["user_id"] for c in collectors]
    if collector_ids:
        assigned_counts = {
            cid: database["pickup_requests"].count_documents({
                "assigned_collector_id": cid,
                "status": "pending",
                "collection_transaction_id": {"$exists": False},
            })
            for cid in collector_ids
        }
        for c in collectors:
            c["active_assigned_jobs"] = assigned_counts.get(c["user_id"], 0)
    return {"collectors": collectors}


def _owned_trader_assignments(database, trader_id, *, session=None):
    collectors = database["users"].distinct("user_id", {
        "role": "collector", "invited_by_user_id": trader_id,
    }, session=session)
    admins = database["users"].distinct("user_id", {"role": "admin"}, session=session)
    legacy_actor = {"$in": ["$assigned_by_user_id", {"$literal": [trader_id, *admins]}]}
    return {"$expr": assignment_owner_matches({"$literal": trader_id}, legacy_actor),
            "assigned_collector_id": {"$in": collectors}}


def _trader_transaction_join():
    return {"$lookup": {
            "from": "collection_transactions",
            "localField": "collection_transaction_id",
            "foreignField": "transaction_id",
            "let": {"request": "$request_id", "collector": "$assigned_collector_id"},
            "pipeline": [{"$match": {"$expr": {"$and": [
                {"$eq": ["$request_id", "$$request"]}, {"$eq": ["$collector_id", "$$collector"]},
            ]}}}],
            "as": "transaction",
        }}


@router.get("/trader/workspace")
def get_trader_workspace(
    offset: int = Query(0, ge=0, le=10000),
    limit: int = Query(25, ge=1, le=100),
    locality_id: str | None = Query(None, max_length=64),
    material_id: str | None = Query(None, max_length=64),
    preferred_date: str | None = Query(None, pattern=r"^[0-9]{4}-[0-9]{2}-[0-9]{2}$"),
    time_slot: str | None = Query(None, max_length=32),
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    """Read models for a single Trader, with no Household identity fields."""
    owner = trader["user_id"]
    pickups = database["pickup_requests"]
    eligible = eligible_pickup_filter(trader, database)
    criteria = {
        key: value for key, value in {
            "locality_id": locality_id, "materials": material_id,
            "preferred_date": preferred_date, "preferred_time_slot": time_slot,
        }.items() if value is not None
    }
    if eligible is not None:
        eligible = {"$and": [eligible, criteria]}
    public_fields = {
        "_id": 0, "request_id": 1, "locality_id": 1, "materials": 1,
        "preferred_date": 1, "preferred_time_slot": 1, "booking_type": 1,
    }
    demand_cells = []
    invalid_demand_coordinates = 0
    opportunities = []
    demand = []
    clusters = []
    material_demand = []
    run = None
    cluster_states = {}
    if eligible is not None:
        run = pickups.find_one(
            {"clustering_run_id": {"$type": "string"}, "clustered_at": {"$type": "date"}},
            {"_id": 0, "clustering_run_id": 1, "clustered_at": 1},
            sort=[("clustered_at", DESCENDING)],
        )
        opportunities = list(pickups.find(eligible, {
            **public_fields, "clustering_run_id": 1, "cluster_id": 1,
        }).sort([("preferred_date", 1), ("request_id", 1)]).skip(offset).limit(limit))
        for row in opportunities:
            if not run or row.get("clustering_run_id") != run["clustering_run_id"]:
                row.pop("cluster_id", None)
            row.pop("clustering_run_id", None)
        heatmap = pickup_heatmap_data(database, eligible)
        demand = [{"locality_id": locality, "requests": count}
                  for locality, count in sorted(heatmap["locality_counts"].items(),
                                                key=lambda item: (-item[1], item[0]))]
        material_demand = [{"_id": material, "requests": count}
                           for material, count in sorted(heatmap["material_counts"].items(),
                                                         key=lambda item: (-item[1], item[0]))]
        invalid_demand_coordinates = heatmap["invalid_coordinate_records"]
        # Publish fixed, approximately 1 km cells. Never serialize source points.
        scale = 100
        cells = Counter((floor(point["latitude"] * scale), floor(point["longitude"] * scale))
                        for point in heatmap["heatmap_points"])
        demand_cells = [{"south": lat / scale, "west": lon / scale,
                         "north": (lat + 1) / scale, "east": (lon + 1) / scale,
                         "requests": count}
                        for (lat, lon), count in sorted(cells.items())]
        if run:
            cluster_states = {row["_id"]: row["requests"] for row in pickups.aggregate([
                {"$match": {"$and": [eligible, {"clustering_run_id": run["clustering_run_id"]}]}},
                {"$group": {"_id": "$cluster_status", "requests": {"$sum": 1}}},
            ])}
            clusters = list(pickups.aggregate([
                {"$match": {"$and": [eligible, {
                    "clustering_run_id": run["clustering_run_id"],
                    "cluster_status": "clustered", "cluster_id": {"$type": "string"},
                }]}},
                {"$group": {"_id": "$cluster_id", "requests": {"$sum": 1},
                            "localities": {"$addToSet": "$locality_id"},
                            "materials": {"$addToSet": "$materials"},
                            "dates": {"$addToSet": "$preferred_date"},
                            "slots": {"$addToSet": "$preferred_time_slot"}}},
                {"$sort": {"requests": -1, "_id": 1}},
                {"$limit": 100},
            ]))
    assignments = _owned_trader_assignments(database, owner)
    assigned_map = list(pickups.find({"$and": [assignments, criteria]}, {
        **public_fields, "status": 1, "assigned_collector_id": 1,
        "latitude": 1, "longitude": 1,
    }).sort([("preferred_date", -1), ("request_id", 1)]).limit(100))
    collections = list(pickups.aggregate([
        {"$match": assignments},
        {"$sort": {"preferred_date": -1, "request_id": 1}},
        {"$skip": offset},
        {"$limit": limit},
        _trader_transaction_join(),
        {"$project": {
            **public_fields, "status": 1, "assigned_collector_id": 1,
            "latitude": 1, "longitude": 1,
            "transaction": {"$first": {"$map": {
                "input": "$transaction", "as": "tx", "in": {
                    "status": "$$tx.transaction_status", "amount": "$$tx.total_amount",
                    "weighed_at": "$$tx.weighed_at",
                    "convenience_fee": "$$tx.convenience_fee",
                    "household_payout": "$$tx.household_payout",
                    "materials": {"$map": {
                        "input": {"$ifNull": ["$$tx.materials", []]}, "as": "line",
                        "in": {"material_type": "$$line.material_type",
                               "actual_weight_kg": "$$line.actual_weight_kg",
                               "agreed_rate_per_kg": "$$line.agreed_rate_per_kg"},
                    }},
                },
            }}},
        }},
    ]))
    team_filter = {"role": "collector", "invited_by_user_id": owner}
    team = list(database["users"].find(team_filter, {
        "_id": 0, "user_id": 1, "full_name": 1, "status": 1, "phone_verified": 1,
    }).sort("user_id", 1).skip(offset).limit(limit))
    counts = {row["_id"]: row["jobs"] for row in pickups.aggregate([
        {"$match": {**assignments, "status": "pending",
                    "collection_transaction_id": {"$exists": False}}},
        {"$group": {"_id": "$assigned_collector_id", "jobs": {"$sum": 1}}},
    ])}
    for collector in team:
        collector["active_assigned_jobs"] = counts.get(collector["user_id"], 0)
    invitation_filter = {"role": "collector", "invited_by_user_id": owner,
                         "activated_at": {"$exists": False},
                         "valid_until": {"$gt": datetime.now(timezone.utc)}}
    invitations = list(database["auth_collector_invitations"].find(invitation_filter, {
        "_id": 0, "invitation_id": 1, "full_name": 1, "valid_until": 1,
    }).sort("valid_until", 1).skip(offset).limit(limit))
    waiting = next(iter(pickups.aggregate([
        {"$match": {**assignments, "collection_transaction_id": {"$type": "string"}}},
        _trader_transaction_join(),
        {"$match": {"transaction.transaction_status": "awaiting_household_confirmation"}},
        {"$count": "count"},
    ])), {}).get("count", 0)
    return {
        "opportunities": opportunities, "demand": demand,
        "material_demand": material_demand, "clusters": clusters,
        "demand_cells": demand_cells, "invalid_demand_coordinates": invalid_demand_coordinates,
        "refreshed_at": datetime.now(timezone.utc),
        "noise_count": cluster_states.get("noise", 0),
        "unclustered_count": (sum(row["requests"] for row in demand)
                              - cluster_states.get("clustered", 0) - cluster_states.get("noise", 0)),
        "clustered_at": run.get("clustered_at") if run else None,
        "eligible_count": sum(row["requests"] for row in demand),
        "assigned_map": assigned_map,
        "collections": collections, "collection_count": pickups.count_documents(assignments),
        "active_assignments": sum(counts.values()),
        "awaiting_confirmation": waiting,
        "team": team, "team_count": database["users"].count_documents(team_filter),
        "active_collectors": database["users"].count_documents(
            {**team_filter, "status": "active", "phone_verified": True}),
        "invitations": invitations,
        "pending_invitations": database["auth_collector_invitations"].count_documents(invitation_filter),
    }


@router.get("/trader/analytics")
def get_trader_analytics(
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    confirmed_match = {"$match": {"transaction.transaction_status": "confirmed"}}

    def by_weight(key):
        return [
            confirmed_match,
            {"$match": {"$expr": {"$ne": [key, None]}}},
            {"$group": {"_id": key, "kg": {"$sum": {"$sum":
                       "$transaction.materials.actual_weight_kg"}}, "count": {"$sum": 1}}},
            {"$sort": {"_id": -1}}, {"$limit": 100},
        ]

    def period(fmt):
        return {"$dateToString": {"format": fmt, "timezone": "Asia/Kolkata",
                 "date": {"$convert": {"input": "$transaction.weighed_at",
                          "to": "date", "onError": None, "onNull": None}}}}

    return next(iter(database["pickup_requests"].aggregate([
        {"$match": {**_owned_trader_assignments(database, trader["user_id"]),
                    "collection_transaction_id": {"$type": "string"}}},
        _trader_transaction_join(),
        {"$unwind": "$transaction"},
        {"$facet": {
            "statuses": [{"$group": {"_id": "$transaction.transaction_status",
                                     "count": {"$sum": 1}}}],
            "confirmed": [
                {"$match": {"transaction.transaction_status": "confirmed"}},
                {"$group": {"_id": None, "count": {"$sum": 1},
                            "payout": {"$sum": {"$ifNull": ["$transaction.household_payout",
                                                                   "$transaction.total_amount"]}},
                            "kg": {"$sum": {"$sum": "$transaction.materials.actual_weight_kg"}}}},
            ],
            "localities": by_weight("$locality_id"),
            "collectors": by_weight("$assigned_collector_id"),
            "weekly": by_weight(period("%G-W%V")),
            "monthly": by_weight(period("%Y-%m")),
            "materials": [
                confirmed_match,
                {"$unwind": "$transaction.materials"},
                {"$group": {"_id": "$transaction.materials.material_type",
                            "kg": {"$sum": "$transaction.materials.actual_weight_kg"}}},
                {"$sort": {"kg": -1}}, {"$limit": 100},
            ],
        }},
    ])), {"statuses": [], "confirmed": [], "materials": []})


# COLLECTOR WORKFLOW

@router.get("/collector/pickups")
def list_collector_assigned_pickups(
    database=Depends(get_auth_db),
    collector=Depends(require_roles("collector")),
):
    docs = list(
        database["pickup_requests"].find({
            "assigned_collector_id": collector["user_id"],
            "status": "pending",
            "collection_transaction_id": {"$exists": False},
        }, {
            "_id": 0, "request_id": 1, "household_id": 1, "locality_id": 1,
            "latitude": 1, "longitude": 1, "preferred_date": 1,
            "preferred_time_slot": 1, "materials": 1, "notes": 1,
            "booking_type": 1, "accepted_fee_paise": 1, "assigned_trader_id": 1,
            "fee_collection_mode": 1,
            "created_at": 1,
        }).sort("preferred_date", 1)
    )
    contacts = {
        row["user_id"]: row["mobile"]
        for row in database["users"].find({
            "user_id": {"$in": list({doc["household_id"] for doc in docs})},
            "role": "household", "status": "active", "phone_verified": True,
        }, {"_id": 0, "user_id": 1, "mobile": 1})
        if isinstance(row.get("mobile"), str)
    }
    for doc in docs:
        if not doc.pop("assigned_trader_id", None) or doc.get("fee_collection_mode") in ("manual", "demo"):
            doc["accepted_fee_paise"] = 0
        doc["household_mobile"] = contacts.get(doc["household_id"])
    return {"pickups": docs}


@router.get("/collector/history")
def list_collector_history(
    offset: int = Query(0, ge=0),
    limit: int = Query(30, ge=1, le=100),
    database=Depends(get_auth_db),
    collector=Depends(require_roles("collector")),
):
    transactions = database["collection_transactions"]
    scope = {"collector_id": collector["user_id"]}
    rows = list(transactions.find(scope, {
        "_id": 0, "transaction_id": 1, "locality_id": 1, "weighed_at": 1,
        "materials": 1, "total_amount": 1, "transaction_status": 1,
        "booking_type": 1, "convenience_fee": 1, "household_payout": 1,
    }).sort([("weighed_at", DESCENDING), ("transaction_id", DESCENDING)])
        .skip(offset).limit(limit + 1))
    trader_id = collector.get("invited_by_user_id")
    trader = database["users"].find_one({
        "role": "trader", "user_id": trader_id,
    }, {"_id": 0, "full_name": 1, "business_name": 1})
    return {
        "records": rows[:limit], "has_more": len(rows) > limit,
        "confirmed_count": transactions.count_documents({**scope, "transaction_status": "confirmed"}),
        "trader_name": (trader.get("business_name") or trader.get("full_name")) if trader else None,
    }


@router.get("/collector/history/{transaction_id}/receipt")
def collector_receipt_status(
    transaction_id: str,
    database=Depends(get_auth_db),
    collector=Depends(require_roles("collector")),
):
    transaction = database["collection_transactions"].find_one({
        "transaction_id": transaction_id, "collector_id": collector["user_id"],
    }, {"_id": 0, "transaction_status": 1})
    if transaction is None:
        raise HTTPException(status_code=404, detail="Collection not found.")
    trader_id = collector.get("invited_by_user_id")
    receipt = None
    if trader_id and transaction["transaction_status"] == "confirmed":
        receipt = database["trader_inventory_receipts"].find_one({
            "trader_id": trader_id, "transaction_id": transaction_id,
            "received_grams": {"$gt": 0},
        }, {"_id": 1})
    return {"receipt_recorded": receipt is not None}


# INTELLIGENCE LAYERS & MAPS

@router.get("/intelligence/clusters")
def get_stored_pickup_clusters(
    locality_id: str | None = Query(default=None),
    database=Depends(get_auth_db),
    user=Depends(require_roles("admin")),
):
    if not has_permissions(user, "pickups:cluster"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    pickups = database["pickup_requests"]
    query = {"status": "pending", "collection_transaction_id": {"$exists": False}}
    if locality_id:
        query["locality_id"] = locality_id

    try:
        latest = pickups.find_one(
            {"clustering_run_id": {"$type": "string"}, "clustered_at": {"$type": "date"}},
            {"_id": 0, "clustering_run_id": 1, "clustered_at": 1},
            sort=[("clustered_at", DESCENDING)],
        ) or {}
        run_id = latest.get("clustering_run_id")
        parameters = database["pickup_cluster_runs"].find_one(
            {"_id": run_id}, {"_id": 0, "eps_metres": 1, "min_samples": 1},
        ) if run_id else None
        points = []
        invalid = 0
        for row in pickups.find(query, {
            "_id": 0, "locality_id": 1, "latitude": 1, "longitude": 1,
            "preferred_date": 1, "preferred_time_slot": 1, "materials": 1,
            "clustering_run_id": 1, "cluster_status": 1, "cluster_id": 1,
        }):
            try:
                lat, lon = float(row["latitude"]), float(row["longitude"])
            except (KeyError, TypeError, ValueError):
                invalid += 1
                continue
            if not (-90 <= lat <= 90 and -180 <= lon <= 180):
                invalid += 1
                continue
            same_run = run_id is not None and row.pop("clustering_run_id", None) == run_id
            state = row.pop("cluster_status", None)
            cluster_id = row.pop("cluster_id", None)
            if not same_run or state not in {"clustered", "noise"} or (state == "clustered" and not cluster_id):
                state = "unclustered"
            row.pop("clustering_run_id", None)
            points.append({**row, "latitude": lat, "longitude": lon, "status": state,
                           "cluster_id": cluster_id if state == "clustered" else None})

        visible_sizes = Counter(point["cluster_id"] for point in points if point["cluster_id"])
        summaries = {}
        if visible_sizes:
            for summary in database["pickup_clusters"].find(
                {"clustering_run_id": run_id, "cluster_id": {"$in": list(visible_sizes)}},
                {"_id": 0, "request_ids": 0},
            ):
                summaries[summary["cluster_id"]] = summary
        clusters = [
            {**summaries.get(cluster_id, {}), "cluster_id": cluster_id, "visible_members": size}
            for cluster_id, size in sorted(visible_sizes.items())
        ]
        return {
            "count": len(clusters), "clusters": clusters, "points": points,
            "eligible_point_count": len(points), "invalid_coordinate_records": invalid,
            "noise_count": sum(point["status"] == "noise" for point in points),
            "unclustered_count": sum(point["status"] == "unclustered" for point in points),
            "clustering_run_id": run_id, "clustered_at": latest.get("clustered_at"),
            "parameters": parameters,
        }
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not retrieve clustering results.") from error


@router.get("/intelligence/evaluation")
def get_evaluation_artifacts(admin=Depends(require_roles("admin"))):
    if not has_permissions(admin, "pickups:read_all"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    from csv import DictReader
    from json import load
    from .forecast import FORECAST_FILE

    if FORECAST_FILE.name == "next_week_forecasts_v2.csv":
        experiment = (
            FORECAST_FILE.parent.parent
            / "experiments"
            / "forecast_v2_20261223_174606_836153"
        )
        try:
            with (experiment / "forecast_metrics_v2.json").open(encoding="utf8") as stream:
                metrics = load(stream)

            with (experiment / "test_predictions.csv").open(encoding="utf8", newline="") as stream:
                rows = [
                    (
                        row["week_start_date"],
                        float(row["next_7_days_confirmed_collection_kg"]),
                        float(row["selected_prediction_kg"])
                    )
                    for row in DictReader(stream)
                ]

            if not rows:
                return {"available": False}

            return {
                "available": True,
                "model": metrics["best_method"],
                "sources": ["synthetic_prototype"],
                "sample_size": len(rows),
                "start": min(row[0] for row in rows),
                "end": max(row[0] for row in rows),
                "metrics": metrics["selected_metrics"],
                "bias_kg": sum(predicted - actual for _, actual, predicted in rows) / len(rows),
                "points": [
                    {"actual": actual, "predicted": predicted}
                    for _, actual, predicted in rows[::max(1, (len(rows)+249)//250)]
                ]
            }
        except (OSError, ValueError, KeyError):
            return {"available": False}

    try:
        with FORECAST_FILE.with_name("forecast_metrics.json").open(encoding="utf8") as stream:
            metrics = load(stream)
        with FORECAST_FILE.with_name("forecast_test_predictions.csv").open(encoding="utf8", newline="") as stream:
            rows = [(row["week_start_date"], float(row[metrics["target"]]),
                     float(row["random_forest_prediction_kg"])) for row in DictReader(stream)]
        if not rows:
            return {"available": False}
        residuals = [predicted - actual for _, actual, predicted in rows]
        return {
            "available": True, "sources": metrics["data_sources"],
            "sample_size": len(rows), "start": min(row[0] for row in rows),
            "end": max(row[0] for row in rows), "metrics": metrics["random_forest_metrics"],
            "bias_kg": sum(residuals) / len(residuals),
            "target_matches_current_actual_percentage": metrics.get("target_matches_current_actual_percentage"),
            "points": [{"actual": actual, "predicted": predicted}
                       for _, actual, predicted in rows[::max(1, (len(rows)+249)//250)]],
        }
    except (OSError, ValueError, KeyError):
        return {"available": False}


@router.get("/intelligence/quality")
def get_platform_quality(database=Depends(get_auth_db), admin=Depends(_account_admin)):
    result = {"published_prices": database["scrap_prices"].count_documents({"verification_status": "published"})}
    if has_permissions(admin, "pickups:read_all"):
        pickups = database["pickup_requests"]
        result["pickup_records"] = pickups.count_documents({})
        result["invalid_geography"] = pickups.count_documents({"$nor": [
            {"latitude": {"$gte": -90, "$lte": 90}, "longitude": {"$gte": -180, "$lte": 180}},
        ]})
        result["unverified_localities"] = pickups.count_documents(
            {"locality_id": {"$nin": [row["locality_id"] for row in BALLARI_LOCALITIES]}},
        )
        result["missing_schedule"] = pickups.count_documents({"$or": [
            {"preferred_date": {"$in": [None, ""]}}, {"preferred_time_slot": {"$in": [None, ""]}},
        ]})
    if has_permissions(admin, "transactions:read_all"):
        result["confirmed_transactions"] = database["collection_transactions"].count_documents(
            {"transaction_status": "confirmed"},
        )
    return result
