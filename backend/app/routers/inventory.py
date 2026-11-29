from datetime import date, datetime, timezone
from decimal import Decimal, InvalidOperation, ROUND_DOWN, ROUND_HALF_UP
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException, Query
from pydantic import BaseModel, ConfigDict, Field, model_validator
from pymongo.errors import DuplicateKeyError, PyMongoError

from ..auth.dependencies import get_auth_db, has_permissions, require_roles
from ..services.scrap_price_service import get_published_prices
from .platform import STANDARD_MATERIALS, _owned_trader_assignments, _trader_transaction_join
from ..services.trader_dispatch import assignment_owner_matches

router = APIRouter(prefix="/api/platform", tags=["Physical inventory"])
BALANCES = "trader_inventory_balances"
MOVEMENTS = "trader_inventory_movements"
RECEIPTS = "trader_inventory_receipts"
CATALOG = {row["material_id"]: row for row in STANDARD_MATERIALS}


def ensure_inventory_indexes(db):
    db[MOVEMENTS].create_index([("trader_id", 1), ("movement_date", -1), ("created_at", -1)])
    db[BALANCES].create_index([("trader_id", 1), ("material_id", 1)])
    db[RECEIPTS].create_index([("trader_id", 1), ("transaction_id", 1), ("line", 1)])


class Movement(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    operation_id: str = Field(pattern=r"^[a-zA-Z0-9_-]{8,80}$")
    kind: Literal["receipt", "out", "adjustment"]
    material_id: str = Field(max_length=64)
    kg: Decimal = Field(gt=0, le=1000000, decimal_places=3, allow_inf_nan=False)
    movement_date: date
    transaction_id: str | None = Field(default=None, min_length=1, max_length=100)
    line: int | None = Field(default=None, ge=0, le=1000)
    direction: Literal["add", "remove"] | None = None
    purpose: Literal["sale", "transfer", "recycling_handover"] | None = None
    selling_rate: Decimal | None = Field(default=None, ge=0, le=1000000, decimal_places=2, allow_inf_nan=False)
    reference: str = Field(default="", max_length=200)
    reason: str = Field(default="", max_length=500)

    @model_validator(mode="after")
    def validate_fields(self):
        if self.material_id not in CATALOG:
            raise ValueError("Unknown material")
        if self.kind == "receipt" and (self.transaction_id is None or self.line is None):
            raise ValueError("Select a confirmed transaction line")
        if self.kind == "adjustment" and (not self.reason or self.direction is None):
            raise ValueError("Adjustment direction and reason are required")
        if self.kind == "out" and self.purpose is None:
            raise ValueError("Movement purpose is required")
        if self.selling_rate is not None and (self.kind != "out" or self.purpose != "sale"):
            raise ValueError("A selling rate is only valid for an external sale")
        return self


def _grams(value):
    try:
        decimal = Decimal(str(value))
        if not decimal.is_finite() or decimal <= 0:
            return 0
        return int((decimal * 1000).to_integral_value(rounding=ROUND_DOWN))
    except (InvalidOperation, ValueError):
        return 0


def _receipt_id(transaction_id, line):
    return f"{transaction_id}:{line}"


def _source(db, trader_id, transaction_id, session):
    tx = db.collection_transactions.find_one(
        {"transaction_id": transaction_id, "transaction_status": "confirmed"}, session=session
    )
    if tx is None:
        raise HTTPException(404, "Confirmed collection not found.")
    pickup = db.pickup_requests.find_one({
        "$and": [
            _owned_trader_assignments(db, trader_id, session=session),
            {"request_id": tx["request_id"], "collection_transaction_id": transaction_id,
             "assigned_collector_id": tx["collector_id"]},
        ],
    }, session=session)
    if not pickup:
        raise HTTPException(404, "Confirmed collection not found.")
    return tx


def _public_movement(row):
    return {key: value for key, value in row.items() if key not in {"_id", "fingerprint"}}


@router.post("/trader/inventory/movements")
def record_movement(payload: Movement, db=Depends(get_auth_db), trader=Depends(require_roles("trader"))):
    owner = trader["user_id"]
    key = f"{owner}:{payload.operation_id}"
    balance_id = f"{owner}:{payload.material_id}"
    fingerprint = payload.model_dump(mode="json", exclude={"operation_id"})
    grams = _grams(payload.kg)
    now = datetime.now(timezone.utc)

    def replay(row):
        if row["fingerprint"] != fingerprint:
            raise HTTPException(409, "Operation ID already used for a different movement.")
        return _public_movement(row)

    def apply(session):
        existing = db[MOVEMENTS].find_one({"_id": key}, session=session)
        if existing:
            return replay(existing)
        delta = -grams if payload.kind == "out" or payload.direction == "remove" and payload.kind == "adjustment" else grams
        movement = {
            "_id": key, "operation_id": payload.operation_id, "fingerprint": fingerprint,
            "trader_id": owner, "actor_id": owner, "material_id": payload.material_id,
            "kind": payload.kind, "delta_grams": delta, "created_at": now,
            "movement_date": payload.movement_date.isoformat(), "purpose": payload.purpose,
            "reason": payload.reason, "reference": payload.reference,
        }
        if payload.kind == "receipt":
            tx = _source(db, owner, payload.transaction_id, session)
            lines = tx.get("materials", [])
            if payload.line >= len(lines):
                raise HTTPException(422, "Unknown collection line.")
            line = lines[payload.line]
            cap = _grams(line.get("actual_weight_kg"))
            if str(line.get("material_type", "")).lower() != payload.material_id or not cap:
                raise HTTPException(422, "Material does not match the collection line.")
            receipt_id = _receipt_id(payload.transaction_id, payload.line)
            previous = db[RECEIPTS].find_one({"_id": receipt_id}, session=session)
            if previous and previous["trader_id"] != owner:
                raise HTTPException(409, "Collection requires ownership reconciliation.")
            already = previous["received_grams"] if previous else 0
            if already + grams > cap:
                raise HTTPException(409, "Receipt exceeds the remaining confirmed weight.")
            if already + grams < cap and not payload.reason:
                raise HTTPException(422, "Record a reason for a partial receipt.")
            db[RECEIPTS].update_one({"_id": receipt_id}, {
                "$setOnInsert": {"trader_id": owner, "transaction_id": payload.transaction_id,
                                 "line": payload.line, "material_id": payload.material_id},
                "$inc": {"received_grams": grams},
            }, upsert=True, session=session)
            movement.update(transaction_id=payload.transaction_id, line=payload.line,
                            collector_id=tx["collector_id"], confirmed_grams=cap,
                            agreed_rate_per_kg=line.get("agreed_rate_per_kg"))
        if payload.selling_rate is not None:
            movement["selling_rate_paise"] = int(payload.selling_rate * 100)
            movement["sale_value_paise"] = int((payload.selling_rate * payload.kg * 100)
                                               .quantize(Decimal("1"), rounding=ROUND_HALF_UP))
        if delta < 0:
            result = db[BALANCES].update_one(
                {"_id": balance_id, "grams": {"$gte": -delta}},
                {"$inc": {"grams": delta}, "$set": {"updated_at": now}}, session=session,
            )
            if not result.matched_count:
                raise HTTPException(409, "Insufficient available inventory.")
        else:
            db[BALANCES].update_one({"_id": balance_id}, {
                "$setOnInsert": {"trader_id": owner, "material_id": payload.material_id},
                "$inc": {"grams": delta}, "$set": {"updated_at": now},
            }, upsert=True, session=session)
        db[MOVEMENTS].insert_one(movement, session=session)
        return _public_movement(movement)

    try:
        # A concurrent first insert can race on a deterministic balance/receipt key.
        for _ in range(3):
            try:
                with db.client.start_session() as session:
                    return session.with_transaction(apply)
            except DuplicateKeyError:
                existing = db[MOVEMENTS].find_one({"_id": key})
                if existing:
                    return replay(existing)
        raise HTTPException(409, "Inventory changed concurrently. Retry the same operation.")
    except PyMongoError as error:
        raise HTTPException(503, "Inventory transaction unavailable. Retry the same operation.") from error


def _movement_filter(owner, start, end, material, category=None):
    if start and end and start > end:
        raise HTTPException(422, "Start date follows end date.")
    filters = {}
    if owner:
        filters["trader_id"] = owner
    if material is not None:
        if material not in CATALOG:
            raise HTTPException(422, "Unknown material.")
        filters["material_id"] = material
    if category:
        options = [key for key, row in CATALOG.items() if row["category"] == category]
        if not options:
            raise HTTPException(422, "Unknown material category.")
        filters["material_id"] = {"$in": [key for key in options if material in (None, key)]}
    if start or end:
        filters["movement_date"] = {
            **({"$gte": start.isoformat()} if start else {}),
            **({"$lte": end.isoformat()} if end else {}),
        }
    return filters


def _movement_page(db, filters, offset, limit, *, admin=False):
    cursor = db[MOVEMENTS].find(filters).sort([("movement_date", -1), ("created_at", -1), ("_id", -1)])
    rows = list(cursor.skip(offset).limit(limit + 1))
    hidden = {"reference", "selling_rate_paise", "sale_value_paise", "agreed_rate_per_kg"} if admin else set()
    source_ids = [row["transaction_id"] for row in rows[:limit] if row["kind"] == "receipt"]
    confirmed = {doc["transaction_id"] for doc in db.collection_transactions.find(
        {"transaction_id": {"$in": source_ids}, "transaction_status": "confirmed"},
        {"_id": 0, "transaction_id": 1},
    )}
    items = []
    for row in rows[:limit]:
        item = {k: v for k, v in _public_movement(row).items() if k not in hidden}
        item["requires_reconciliation"] = (row["kind"] == "receipt"
                                           and row["transaction_id"] not in confirmed)
        items.append(item)
    return {"items": items, "has_more": len(rows) > limit}


def _balances(db, filters):
    return list(db[BALANCES].aggregate([
        {"$match": filters},
        {"$group": {"_id": "$material_id", "grams": {"$sum": "$grams"},
                    "updated_at": {"$max": "$updated_at"}}},
        {"$project": {"_id": 0, "material_id": "$_id", "grams": 1, "updated_at": 1}},
    ]))


def _movement_analytics(db, filters):
    weekly = {"$dateToString": {
        "format": "%G-W%V",
        "date": {"$convert": {"input": "$movement_date", "to": "date", "onNull": None, "onError": None}},
    }}

    def by_period(value):
        return [
            {"$group": {"_id": {"date": value, "kind": "$kind"},
                        "grams": {"$sum": "$delta_grams"}}},
            {"$sort": {"_id.date": -1}}, {"$limit": 366},
        ]

    found = next(iter(db[MOVEMENTS].aggregate([
        {"$match": filters},
        {"$facet": {
            "trends": by_period("$movement_date"),
            "weekly": by_period(weekly),
            "outgoing": [{"$match": {"kind": "out"}},
                         {"$group": {"_id": None, "grams": {"$sum": "$delta_grams"}}}],
            "collector_contributions": [
                {"$match": {"kind": "receipt"}},
                {"$group": {"_id": "$collector_id", "grams": {"$sum": "$delta_grams"}}},
                {"$sort": {"grams": -1}}, {"$limit": 100},
            ],
            "discrepancies": [
                {"$match": {"kind": "receipt", "reason": {"$ne": ""}}},
                {"$count": "count"},
            ],
        }},
    ])), {})
    found["outgoing_grams"] = -next(iter(found.pop("outgoing", [])), {}).get("grams", 0)
    found["discrepancy_count"] = next(iter(found.pop("discrepancies", [])), {}).get("count", 0)
    return found


def _pending(db, owner, material, offset=0, limit=25):
    scope = (_owned_trader_assignments(db, owner) if owner else
             {"assigned_collector_id": {"$type": "string"}})
    team_stages = [] if owner else [
        {"$lookup": {"from": "users", "localField": "assigned_collector_id", "foreignField": "user_id",
                     "pipeline": [{"$match": {"role": "collector", "invited_by_user_id": {"$type": "string"}}}],
                     "as": "owned_collector"}},
        {"$unwind": "$owned_collector"},
        {"$lookup": {"from": "users", "localField": "assigned_by_user_id",
                     "foreignField": "user_id", "pipeline": [{"$match": {"role": "admin"}}],
                     "as": "admin_assigner"}},
        {"$match": {"$expr": assignment_owner_matches(
            "$owned_collector.invited_by_user_id",
            {"$or": [
                {"$eq": ["$assigned_by_user_id", "$owned_collector.invited_by_user_id"]},
                {"$in": ["$assigned_by_user_id", "$admin_assigner.user_id"]},
            ]},
        )}},
        {"$lookup": {"from": "users", "localField": "owned_collector.invited_by_user_id",
                     "foreignField": "user_id", "pipeline": [{"$match": {"role": "trader"}}],
                     "as": "owning_trader"}},
        {"$match": {"owning_trader.0": {"$exists": True}}},
    ]
    pipeline = [
        {"$match": {**scope, "collection_transaction_id": {"$type": "string"}}},
        *team_stages,
        _trader_transaction_join(), {"$unwind": "$transaction"},
        {"$match": {"transaction.transaction_status": "confirmed"}},
        {"$unwind": {"path": "$transaction.materials", "includeArrayIndex": "line"}},
        {"$set": {
            "material_id": {"$toLower": "$transaction.materials.material_type"},
            "receipt_key": {"$concat": ["$transaction.transaction_id", ":", {"$toString": "$line"}]},
        }},
        {"$match": {"material_id": material if material else {"$in": list(CATALOG)}}},
        {"$lookup": {"from": RECEIPTS, "localField": "receipt_key", "foreignField": "_id", "as": "receipt"}},
        {"$set": {"remaining_grams": {"$subtract": [
            {"$convert": {"input": {"$multiply": [
                {"$convert": {"input": {"$toString": "$transaction.materials.actual_weight_kg"},
                              "to": "decimal", "onError": 0, "onNull": 0}}, 1000,
            ]}, "to": "long", "onError": 0, "onNull": 0}},
            {"$ifNull": [{"$first": "$receipt.received_grams"}, 0]},
        ]}}},
        {"$match": {"remaining_grams": {"$gt": 0}}},
        {"$facet": {
            "summary": [
                {"$group": {"_id": "$transaction.transaction_id", "grams": {"$sum": "$remaining_grams"}}},
                {"$group": {"_id": None, "grams": {"$sum": "$grams"}, "count": {"$sum": 1}}},
            ],
            "items": [
                {"$sort": {"transaction.confirmed_at": -1, "transaction.transaction_id": 1, "line": 1}},
                {"$skip": offset}, {"$limit": limit + 1},
                {"$project": {"_id": 0, "transaction_id": "$transaction.transaction_id",
                              "collector_id": "$assigned_collector_id", "line": 1,
                              "material_id": 1, "remaining_grams": 1}},
            ],
        }},
    ]
    return next(iter(db.pickup_requests.aggregate(pipeline)), {"items": [], "summary": []})


def _priced_balances(db, balances):
    rates = {}
    for stage in ("household_buying", "trader_selling"):
        for price in get_published_prices(db["scrap_prices"], locality_id="ballari_general",
                                          quality_grade="standard", market_stage=stage):
            rates[price["material_id"]] = price
    for balance in balances:
        balance["category"] = CATALOG.get(balance["material_id"], {}).get("category")
        price = rates.get(balance["material_id"])
        if price:
            balance["price"] = price
            balance["estimated_paise"] = int(
                (Decimal(str(price["rate_per_kg"])) * Decimal(balance["grams"]) / 10)
                .quantize(Decimal("1"), rounding=ROUND_HALF_UP)
            )
    return balances


@router.get("/trader/inventory")
def read_inventory(kind: Literal["receipt", "out", "adjustment"] | None = None,
                   start: date | None = None, end: date | None = None,
                   material: str | None = Query(None, max_length=64),
                   category: str | None = Query(None, max_length=32),
                   offset: int = Query(0, ge=0, le=10000), limit: int = Query(25, ge=1, le=100),
                   db=Depends(get_auth_db), trader=Depends(require_roles("trader"))):
    owner = trader["user_id"]
    filters = _movement_filter(owner, start, end, material, category)
    if kind:
        filters["kind"] = kind
    pending_result = _pending(db, owner, filters.get("material_id"), offset, limit)
    pending = pending_result["items"]
    return {**_movement_page(db, filters, offset, limit),
            "balances": _priced_balances(db, _balances(db, {"trader_id": owner})),
            "pending": pending[:limit],
            "pending_has_more": len(pending) > limit,
            "pending_summary": next(iter(pending_result["summary"]), {}),
            **_movement_analytics(db, filters)}


@router.get("/admin/inventory")
def monitor_inventory(trader_id: str | None = Query(None, max_length=100),
                      material: str | None = Query(None, max_length=64),
                      category: str | None = Query(None, max_length=32),
                      start: date | None = None, end: date | None = None,
                      offset: int = Query(0, ge=0, le=10000), limit: int = Query(25, ge=1, le=100),
                      db=Depends(get_auth_db), admin=Depends(require_roles("admin"))):
    if not has_permissions(admin, "transactions:read_all"):
        raise HTTPException(403, "Insufficient permissions.")
    filters = _movement_filter(trader_id, start, end, material, category)
    scope = {key: value for key, value in filters.items() if key != "movement_date"}
    counts = list(db[BALANCES].aggregate([
        {"$match": scope}, {"$group": {"_id": "$trader_id"}}, {"$count": "count"},
    ]))
    return {**_movement_page(db, filters, offset, limit, admin=True),
            "balances": _priced_balances(db, _balances(db, scope)),
            "trader_count": counts[0]["count"] if counts else 0,
            "pending_summary": next(iter(_pending(db, trader_id, filters.get("material_id"), limit=1)["summary"]), {}),
            **_movement_analytics(db, filters)}
