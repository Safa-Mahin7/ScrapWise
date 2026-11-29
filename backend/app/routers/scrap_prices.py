from datetime import date
from typing import Literal
from fastapi import APIRouter, Depends, HTTPException, Query, status
from pymongo.errors import DuplicateKeyError, PyMongoError

from ..auth.dependencies import get_auth_db, has_permissions, require_roles
from ..schemas.scrap_price import (
    DailyPriceBatch,
    PriceCorrectionRequest,
    PriceReviewRequest,
    ScrapPriceCreate,
    TraderPriceReportRequest,
)
from .platform import STANDARD_MATERIALS, active_materials, list_platform_localities
from ..services.scrap_price_service import (
    DailyPriceConflict,
    publish_daily_prices,
    approve_price_report,
    correct_published_price,
    get_price_history,
    get_price_submissions,
    get_published_prices,
    get_trader_reports,
    publish_admin_direct_price,
    reject_price_report,
    submit_trader_price_report,
)

router = APIRouter(
    prefix="/api/prices",
    tags=["Daily Market Prices"],
)


def _price_admin(admin=Depends(require_roles("admin"))):
    if not has_permissions(admin, "prices:manage"):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    return admin


def _validate_market_price(payload, database, materials=None, localities=None):
    material_id = payload.material_id.lower()
    quality_grade = payload.quality_grade.lower()
    material = next((row for row in (active_materials(database) if materials is None else materials) if row["material_id"] == material_id), None)
    if material is None or quality_grade not in material["quality_grades"]:
        raise HTTPException(status_code=422, detail="Unknown material or quality grade.")
    locality_id = payload.locality_id.lower()
    if locality_id != "ballari_general":
        if localities is None:
            localities = list_platform_localities(database)["localities"]
        if not any(row["locality_id"] == locality_id and row["active"] for row in localities):
            raise HTTPException(status_code=422, detail="Unknown or inactive market locality.")


@router.get("/published")
def list_published_prices(
    material_id: str | None = Query(default=None),
    locality_id: str | None = Query(default=None),
    market_stage: Literal["household_buying", "trader_buying", "trader_selling"] | None = Query(default=None),
    quality_grade: str | None = Query(default=None, max_length=64),
    as_of: date | None = None,
    database=Depends(get_auth_db),
    user=Depends(require_roles("household", "trader", "collector", "admin")),
):
    if as_of is not None and (user["role"] != "admin" or not has_permissions(user, "prices:manage")):
        raise HTTPException(status_code=403, detail="Insufficient permissions")
    if user["role"] in {"household", "collector"}:
        if market_stage not in {None, "household_buying"}:
            raise HTTPException(status_code=403, detail="Insufficient permissions")
        market_stage = "household_buying"
    try:
        items = get_published_prices(
            database["scrap_prices"],
            material_id=material_id.lower() if material_id else None,
            locality_id=locality_id,
            as_of=as_of,
            quality_grade=quality_grade,
            market_stage=market_stage,
        )
        return {
            "currency": "INR",
            "disclaimer": "Published indicative reference rates. Final transaction rate is mutually agreed during physical weighing.",
            "count": len(items),
            "prices": items,
        }
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not retrieve published market prices.") from error


@router.get("/history")
def list_price_history(
    material_id: str | None = Query(default=None),
    locality_id: str | None = Query(default=None, max_length=64),
    quality_grade: str | None = Query(default=None, max_length=64),
    market_stage: Literal["household_buying", "trader_buying", "trader_selling"] | None = None,
    start_date: date | None = None,
    end_date: date | None = None,
    limit: int = Query(default=50, ge=1, le=200),
    offset: int = Query(default=0, ge=0),
    database=Depends(get_auth_db),
    user=Depends(require_roles("household", "trader", "collector", "admin")),
):
    if start_date and end_date and start_date > end_date:
        raise HTTPException(status_code=422, detail="Start date must precede end date.")
    try:
        items = get_price_history(
            database["scrap_prices"],
            material_id=material_id.lower() if material_id else None,
            locality_id=locality_id,
            quality_grade=quality_grade,
            start_date=start_date, end_date=end_date,
            limit=limit,
            offset=offset,
            market_stage="household_buying" if user["role"] in {"household", "collector"} else market_stage,
        )
        return {
            "count": len(items),
            "items": items,
        }
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not retrieve price history.") from error


@router.post("/report", status_code=status.HTTP_201_CREATED)
def submit_price_report(
    payload: TraderPriceReportRequest,
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    try:
        _validate_market_price(payload, database)
        record = submit_trader_price_report(
            database["scrap_prices"],
            trader["user_id"],
            payload.model_dump(),
        )
        return record
    except DuplicateKeyError as error:
        raise HTTPException(status_code=409, detail="A conflicting price record already exists.") from error
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not submit price report.") from error


@router.get("/my-reports")
def list_my_price_reports(
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    database=Depends(get_auth_db),
    trader=Depends(require_roles("trader")),
):
    try:
        items = get_trader_reports(database["scrap_prices"], trader["user_id"], limit=limit, offset=offset)
        return {"items": items}
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not retrieve submitted reports.") from error


@router.get("/submissions")
def list_price_submissions(
    status_filter: Literal["pending", "published", "rejected"] | None = Query(default=None, alias="status"),
    limit: int = Query(default=50, ge=1, le=100),
    offset: int = Query(default=0, ge=0),
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        return get_price_submissions(
            database["scrap_prices"],
            status=status_filter,
            limit=limit,
            offset=offset,
        )
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not retrieve price submissions.") from error


@router.post("/submissions/{price_id}/approve")
def approve_submission(
    price_id: str,
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        updated = approve_price_report(database["scrap_prices"], price_id, admin["user_id"])
        if updated is None:
            raise HTTPException(status_code=404, detail="Pending price submission not found.")
        return updated
    except HTTPException:
        raise
    except DuplicateKeyError as error:
        raise HTTPException(status_code=409, detail="A conflicting price record already exists.") from error
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not approve price submission.") from error


@router.post("/submissions/{price_id}/reject")
def reject_submission(
    price_id: str,
    payload: PriceReviewRequest | None = None,
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        reason = payload.reason.strip() if payload and payload.reason else None
        updated = reject_price_report(database["scrap_prices"], price_id, admin["user_id"], reason=reason)
        if updated is None:
            raise HTTPException(status_code=404, detail="Pending price submission not found.")
        return updated
    except HTTPException:
        raise
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not reject price submission.") from error


@router.post("/publish", status_code=status.HTTP_201_CREATED)
def admin_publish_price(
    payload: ScrapPriceCreate,
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        _validate_market_price(payload, database)
        published = publish_admin_direct_price(
            database["scrap_prices"],
            admin["user_id"],
            payload.model_dump(),
        )
        return published
    except DuplicateKeyError as error:
        raise HTTPException(status_code=409, detail="A conflicting price record already exists.") from error
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not publish price.") from error


@router.post("/publish-batch", status_code=status.HTTP_201_CREATED)
def admin_publish_daily_prices(
    payload: DailyPriceBatch,
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        booking_ids = {material["material_id"] for material in STANDARD_MATERIALS}
        materials = [row for row in active_materials(database) if row["material_id"] in booking_ids]
        localities = list_platform_localities(database)["localities"]
        normalized = payload.model_copy(update={
            "locality_id": payload.locality_id.lower(),
            "quality_grade": payload.quality_grade.lower(),
        })
        for row in normalized.rates:
            item = ScrapPriceCreate(**normalized.model_dump(exclude={"rates"}),
                                    material_id=row.material_id, rate_per_kg=row.rate_per_kg)
            _validate_market_price(item, database, materials, localities)
        prices = publish_daily_prices(database, admin["user_id"], normalized)
        return {"count": len(prices), "prices": prices}
    except (DuplicateKeyError, DailyPriceConflict) as error:
        raise HTTPException(status_code=409, detail="Rates changed. Refresh before publishing again.") from error
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not publish the price batch.") from error


@router.post("/corrections/{price_id}", status_code=status.HTTP_201_CREATED)
def admin_correct_price(
    price_id: str,
    payload: PriceCorrectionRequest,
    database=Depends(get_auth_db),
    admin=Depends(_price_admin),
):
    try:
        corrected = correct_published_price(
            database["scrap_prices"],
            price_id,
            admin["user_id"],
            new_rate=payload.new_rate_per_kg,
            reason=payload.reason.strip(),
        )
        if corrected is None:
            raise HTTPException(status_code=404, detail="Published price record not found.")
        return corrected
    except HTTPException:
        raise
    except DuplicateKeyError as error:
        raise HTTPException(status_code=409, detail="A conflicting price record already exists.") from error
    except PyMongoError as error:
        raise HTTPException(status_code=503, detail="Could not apply price correction.") from error
