"""One fee per combined booking. Keep integer paise until the API boundary."""
from decimal import Decimal, ROUND_HALF_UP, localcontext
import os
import re


def booking_payment_config():
    mode = os.getenv("SCRAPWISE_BOOKING_PAYMENT_MODE", "legacy").strip().lower()
    if mode == "disabled":
        raise HTTPException(503, "Booking payment is not configured for this deployment.")
    if mode == "legacy":
        return {"booking_fee_mode": "legacy"}
    if mode == "demo":
        if (os.getenv("SCRAPWISE_ENV") != "development"
                or os.getenv("DATABASE_NAME") != "scrapwise_android_manual_test"
                or os.getenv("MONGODB_URI") != "mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true"):
            raise HTTPException(503, "Demo booking payments require the designated local database.")
        return {"booking_fee_mode": "demo"}
    if mode == "manual":
        upi = os.getenv("SCRAPWISE_BOOKING_UPI_ID", "").strip()
        if not re.fullmatch(r"[A-Za-z0-9._-]{2,100}@[A-Za-z0-9.-]{2,50}", upi):
            raise HTTPException(503, "Booking payment recipient is not configured.")
        return {"booking_fee_mode": "manual", "booking_upi_id": upi}
    raise HTTPException(503, "Unsupported booking payment configuration.")

from fastapi import HTTPException


DEFAULT_HOUSEHOLD_PAISE = 50
DEFAULT_SOCIETY_PAISE = 500


def paise(amount):
    value = Decimal(str(amount))
    if not value.is_finite() or value < 0 or value > Decimal("90071992547409"):
        raise ValueError("Invalid rupee amount.")
    return int((value * 100).to_integral_value(rounding=ROUND_HALF_UP))


def gross_value(materials):
    # Round once across the whole collection, even with fractional weights.
    with localcontext() as ctx:
        ctx.prec = 50
        total = sum(Decimal(str(item["actual_weight_kg"])) *
                    Decimal(str(item["agreed_rate_per_kg"])) for item in materials)
        try:
            return paise(total) / 100
        except ValueError as exc:
            raise HTTPException(422, "Invalid collection value.") from exc


def schedule(config):
    # A previous trader-only price is not consent to charge households that rate.
    current = config.get("fee_payer") == "household"
    return {
        "household": paise(config["fee_amount"]) if current else DEFAULT_HOUSEHOLD_PAISE,
        "society": paise(config["society_fee_amount"]) if current else DEFAULT_SOCIETY_PAISE,
        "config_version": config.get("config_version", 0),
    }


def latest_schedule(database):
    config = database["platform_fee_configs"].find_one({}, sort=[("config_version", -1)])
    return schedule(config or {})


def payout_preview(gross, pickup):
    """Historical bookings without a quote keep the entire scrap value."""
    gross_paise = paise(gross)
    if pickup.get("fee_collection_mode") in ("manual", "demo"):
        return {"booking_type": pickup.get("booking_type", "household"),
                "convenience_fee": 0.0, "household_payout": gross_paise / 100}
    quoted = pickup.get("accepted_fee_paise")
    if not isinstance(quoted, int) or isinstance(quoted, bool) or quoted < 0:
        quoted = 0
    # Never leave the seller with a negative balance or a zero payout for positive scrap.
    charge = quoted if gross_paise > quoted and pickup.get("assigned_trader_id") else 0
    return {
        "booking_type": pickup.get("booking_type", "household"),
        "convenience_fee": charge / 100,
        "household_payout": (gross_paise - charge) / 100,
    }
