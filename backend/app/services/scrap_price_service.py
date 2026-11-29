from datetime import datetime, date, timezone
from uuid import uuid4
from zoneinfo import ZoneInfo

from pymongo import ASCENDING, DESCENDING

BALLARI_TZ = ZoneInfo("Asia/Kolkata")
PRICE_KEY = ("material_id", "quality_grade", "locality_id", "market_stage")
PRICE_SORT = [("effective_date", DESCENDING), ("version", DESCENDING), ("price_id", ASCENDING)]


def now_utc_iso() -> str:
    return datetime.now(timezone.utc).isoformat()


def ensure_price_indexes(prices_collection):
    prices_collection.create_index("price_id", unique=True)
    prices_collection.create_index(
        [(field, ASCENDING) for field in (*PRICE_KEY, "effective_date", "version")],
        unique=True,
        partialFilterExpression={"verification_status": "published"},
        name="unique_daily_publication_version",
    )
    prices_collection.create_index(
        [(field, ASCENDING) for field in (
            "reported_by_user_id", *PRICE_KEY, "observed_at", "source_name",
        )],
        unique=True,
        partialFilterExpression={"source_type": "trader_report", "version": 1},
        name="unique_trader_observation",
    )
    prices_collection.create_index([
        ("verification_status", ASCENDING),
        ("material_id", ASCENDING),
        ("market_stage", ASCENDING),
        ("effective_date", DESCENDING)
    ])
    prices_collection.create_index([("effective_date", DESCENDING)])


def _format_price(doc: dict) -> dict:
    if not doc:
        return doc
    clean = dict(doc)
    clean.pop("_id", None)
    return clean


def get_published_prices(prices_collection, material_id: str | None = None, locality_id: str | None = None, market_stage: str | None = None, *, as_of: date | None = None, quality_grade: str | None = None):
    query = {"verification_status": "published"}
    if material_id:
        query["material_id"] = material_id
    if locality_id:
        query["locality_id"] = locality_id
    if market_stage:
        query["market_stage"] = market_stage

    if quality_grade:
        query["quality_grade"] = quality_grade
    today = (as_of or datetime.now(BALLARI_TZ).date()).isoformat()
    query["effective_date"] = {"$lte": today}
    docs = prices_collection.aggregate([
        {"$match": query},
        {"$sort": dict(PRICE_SORT)},
        {"$group": {
            "_id": {field: "$" + field for field in PRICE_KEY},
            "price": {"$first": "$$ROOT"},
        }},
        {"$replaceRoot": {"newRoot": "$price"}},
        {"$sort": dict(PRICE_SORT)},
        {"$limit": 200},
    ])
    return [{**public_price(doc), "stale": doc["effective_date"] < today} for doc in docs]


def public_price(doc):
    fields = (*PRICE_KEY, "price_id", "rate_per_kg", "currency", "source_name",
              "source_type", "observed_at", "effective_date", "verification_status",
              "published_at", "version", "corrects_price_id")
    return {field: doc[field] for field in fields if field in doc}


def submit_trader_price_report(prices_collection, reporter_user_id: str, payload_data: dict) -> dict:
    now_str = now_utc_iso()
    today_str = datetime.now(BALLARI_TZ).date().isoformat()
    price_id = str(uuid4())

    doc = {
        "price_id": price_id,
        "material_id": payload_data["material_id"].strip().lower(),
        "quality_grade": payload_data.get("quality_grade", "standard").strip().lower(),
        "locality_id": payload_data.get("locality_id", "ballari_general").strip().lower(),
        "market_stage": payload_data.get("market_stage", "trader_buying"),
        "rate_per_kg": round(float(payload_data["rate_per_kg"]), 2),
        "currency": payload_data.get("currency", "INR"),
        "source_name": payload_data["source_name"].strip(),
        "source_type": "trader_report",
        "source_reference": payload_data.get("source_reference"),
        "reported_by_user_id": reporter_user_id,
        "observed_at": payload_data["observed_at"].astimezone(timezone.utc).isoformat(),
        "notes": payload_data.get("notes"),
        "effective_date": today_str,
        "verification_status": "pending",
        "verified_by_user_id": None,
        "rejection_reason": None,
        "published_at": None,
        "created_at": now_str,
        "updated_at": now_str,
        "version": 1,
    }
    prices_collection.insert_one(doc)
    return _format_price(doc)


def _direct_price_document(admin_user_id: str, payload_data: dict) -> dict:
    now_str = now_utc_iso()
    eff_date = payload_data.get("effective_date")
    eff_date_str = eff_date.isoformat() if isinstance(eff_date, date) else (eff_date or datetime.now(BALLARI_TZ).date().isoformat())
    obs_at = payload_data.get("observed_at")
    obs_at_str = obs_at.astimezone(timezone.utc).isoformat() if isinstance(obs_at, datetime) else (obs_at or now_str)

    price_id = str(uuid4())
    doc = {
        "price_id": price_id,
        "material_id": payload_data["material_id"].strip().lower(),
        "quality_grade": payload_data.get("quality_grade", "standard").strip().lower(),
        "locality_id": payload_data.get("locality_id", "ballari_general").strip().lower(),
        "market_stage": payload_data.get("market_stage", "household_buying"),
        "rate_per_kg": round(float(payload_data["rate_per_kg"]), 2),
        "currency": payload_data.get("currency", "INR"),
        "source_name": payload_data["source_name"].strip(),
        "source_type": payload_data.get("source_type", "admin_direct"),
        "source_reference": payload_data.get("source_reference"),
        "reported_by_user_id": admin_user_id,
        "observed_at": obs_at_str,
        "effective_date": eff_date_str,
        "verification_status": "published",
        "verified_by_user_id": admin_user_id,
        "rejection_reason": None,
        "published_at": now_str,
        "created_at": now_str,
        "updated_at": now_str,
        "version": 1,
    }
    return doc


def publish_admin_direct_price(prices_collection, admin_user_id: str, payload_data: dict) -> dict:
    doc = _direct_price_document(admin_user_id, payload_data)
    prices_collection.insert_one(doc)
    return _format_price(doc)


class DailyPriceConflict(Exception):
    pass


def publish_daily_prices(database, admin_user_id, payload):
    prices = database["scrap_prices"]
    scope = payload.model_dump(exclude={"rates"})
    effective_date = payload.effective_date.isoformat()
    batch_id = str(uuid4())

    def commit(session):
        documents = []
        for row in payload.rates:
            doc = _direct_price_document(admin_user_id, {**scope, **row.model_dump(exclude={"expected_price_id"})})
            previous = prices.find_one(
                {**{field: doc[field] for field in PRICE_KEY},
                 "verification_status": "published", "effective_date": {"$lte": effective_date}},
                sort=PRICE_SORT, session=session,
            )
            if (previous["price_id"] if previous else None) != row.expected_price_id:
                raise DailyPriceConflict()
            if previous and previous["rate_per_kg"] == doc["rate_per_kg"]:
                continue
            if previous and previous["effective_date"] == effective_date:
                doc["version"] = previous["version"] + 1
                doc["corrects_price_id"] = previous["price_id"]
            doc["batch_id"] = batch_id
            documents.append(doc)
        if documents:
            prices.insert_many(documents, session=session)
            record_audit_event(
                database["admin_audit_logs"], admin_user_id, "daily_prices_published", batch_id,
                {"effective_date": effective_date, "price_ids": [doc["price_id"] for doc in documents]},
                session=session,
            )
        return [public_price(doc) for doc in documents]

    with database.client.start_session() as session:
        return session.with_transaction(commit)


def approve_price_report(prices_collection, price_id: str, admin_user_id: str) -> dict | None:
    now_str = now_utc_iso()
    res = prices_collection.find_one_and_update(
        {"price_id": price_id, "verification_status": "pending"},
        {
            "$set": {
                "verification_status": "published",
                "verified_by_user_id": admin_user_id,
                "published_at": now_str,
                "updated_at": now_str,
            }
        },
        return_document=True
    )
    return _format_price(res) if res else None


def reject_price_report(prices_collection, price_id: str, admin_user_id: str, reason: str | None = None) -> dict | None:
    now_str = now_utc_iso()
    res = prices_collection.find_one_and_update(
        {"price_id": price_id, "verification_status": "pending"},
        {
            "$set": {
                "verification_status": "rejected",
                "verified_by_user_id": admin_user_id,
                "rejection_reason": reason,
                "updated_at": now_str,
            }
        },
        return_document=True
    )
    return _format_price(res) if res else None


def correct_published_price(prices_collection, price_id: str, admin_user_id: str, new_rate: float, reason: str) -> dict | None:
    existing = prices_collection.find_one({"price_id": price_id})
    if not existing or existing.get("verification_status") != "published":
        return None

    now_str = now_utc_iso()
    new_version_id = str(uuid4())
    new_version = existing.get("version", 1) + 1

    corrected_doc = dict(existing)
    corrected_doc.pop("_id", None)
    corrected_doc.pop("batch_id", None)
    corrected_doc.update({
        "price_id": new_version_id,
        "rate_per_kg": round(float(new_rate), 2),
        "corrects_price_id": price_id,
        "correction_reason": reason,
        "verified_by_user_id": admin_user_id,
        "created_at": now_str,
        "updated_at": now_str,
        "published_at": now_str,
        "version": new_version,
    })

    prices_collection.insert_one(corrected_doc)
    return _format_price(corrected_doc)




def get_trader_reports(prices_collection, trader_user_id: str, limit: int = 50, offset: int = 0):
    return list(
        prices_collection.find(
            {"reported_by_user_id": trader_user_id, "source_type": "trader_report", "corrects_price_id": {"$exists": False}},
            {"_id": 0},
        ).sort([("created_at", DESCENDING), ("price_id", ASCENDING)]).skip(offset).limit(limit)
    )


def get_price_submissions(prices_collection, status: str | None = None, limit: int = 50, offset: int = 0):
    query = {"source_type": "trader_report", "corrects_price_id": {"$exists": False}}
    if status:
        query["verification_status"] = status
    docs = list(
        prices_collection.find(query, {"_id": 0})
        .sort("created_at", DESCENDING)
        .skip(offset)
        .limit(limit + 1)
    )
    return {"items": docs[:limit], "has_more": len(docs) > limit}


def record_audit_event(audit_collection, actor_user_id: str, action: str, target_id: str, details: dict | None = None, *, session=None):
    audit_collection.insert_one({
        "audit_id": str(uuid4()),
        "actor_user_id": actor_user_id,
        "action": action,
        "target_id": target_id,
        "details": details or {},
        "created_at": now_utc_iso(),
    }, session=session)


def get_price_history(prices_collection, material_id: str | None = None, limit: int = 50, offset: int = 0, market_stage: str | None = None, *, locality_id: str | None = None, quality_grade: str | None = None, start_date: date | None = None, end_date: date | None = None):
    query = {"verification_status": "published"}
    if market_stage:
        query["market_stage"] = market_stage
    if material_id:
        query["material_id"] = material_id
    if locality_id:
        query["locality_id"] = locality_id
    if quality_grade:
        query["quality_grade"] = quality_grade
    if start_date or end_date:
        query["effective_date"] = {}
        if start_date:
            query["effective_date"]["$gte"] = start_date.isoformat()
        if end_date:
            query["effective_date"]["$lte"] = end_date.isoformat()
    docs = list(prices_collection.find(query, {"_id": 0}).sort(PRICE_SORT).skip(offset).limit(limit))
    return [public_price(doc) for doc in docs]
