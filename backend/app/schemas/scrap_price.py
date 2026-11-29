from datetime import date, datetime, timezone
from typing import Literal
from decimal import Decimal

from pydantic import AwareDatetime, BaseModel, ConfigDict, Field, field_validator


class PriceInput(BaseModel):
    model_config = ConfigDict(str_strip_whitespace=True, extra="forbid")

    @field_validator("observed_at", check_fields=False)
    @classmethod
    def validate_observation(cls, value):
        if value > datetime.now(timezone.utc):
            raise ValueError("Observation cannot be in the future")
        return value


class AdminPriceContext(PriceInput):
    quality_grade: str = Field(default="standard", min_length=1, max_length=64)
    locality_id: str = Field(default="ballari_general", min_length=1, max_length=64)
    market_stage: Literal["household_buying", "trader_buying", "trader_selling"] = "household_buying"
    currency: Literal["INR"] = "INR"
    source_name: str = Field(min_length=1, max_length=128)
    source_type: Literal["admin_direct", "apmc_reference"] = "admin_direct"
    source_reference: str | None = Field(default=None, max_length=256)
    observed_at: AwareDatetime
    effective_date: date | None = None


class ScrapPriceCreate(AdminPriceContext):
    material_id: str = Field(min_length=1, max_length=64)
    rate_per_kg: float = Field(ge=0.01, allow_inf_nan=False)


class DailyPriceChange(PriceInput):
    material_id: str = Field(min_length=1, max_length=64)
    rate_per_kg: float = Field(ge=0.01, allow_inf_nan=False)
    expected_price_id: str | None = Field(max_length=128)


    @field_validator("rate_per_kg")
    @classmethod
    def validate_rate_precision(cls, rate):
        if Decimal(str(rate)).as_tuple().exponent < -2:
            raise ValueError("Use up to two decimal places")
        return rate


class DailyPriceBatch(AdminPriceContext):
    effective_date: date
    rates: list[DailyPriceChange] = Field(min_length=1, max_length=100)

    @field_validator("rates")
    @classmethod
    def validate_rates(cls, rates):
        if len({row.material_id.lower() for row in rates}) != len(rates):
            raise ValueError("A material may appear only once per batch")
        return rates


class TraderPriceReportRequest(PriceInput):
    material_id: str = Field(min_length=1, max_length=64)
    quality_grade: str = Field(default="standard", min_length=1, max_length=64)
    locality_id: str = Field(default="ballari_general", min_length=1, max_length=64)
    market_stage: Literal["household_buying", "trader_buying", "trader_selling"] = "trader_buying"
    rate_per_kg: float = Field(ge=0.01, allow_inf_nan=False)
    currency: Literal["INR"] = "INR"
    source_name: str = Field(min_length=1, max_length=128)
    source_reference: str | None = Field(default=None, max_length=256)
    observed_at: AwareDatetime
    notes: str | None = Field(default=None, max_length=500)


class PriceReviewRequest(PriceInput):
    reason: str | None = Field(default=None, max_length=500)


class PriceCorrectionRequest(PriceInput):
    new_rate_per_kg: float = Field(ge=0.01, allow_inf_nan=False)
    reason: str = Field(min_length=3, max_length=500)


class ScrapPriceResponse(BaseModel):
    price_id: str
    material_id: str
    quality_grade: str
    locality_id: str
    market_stage: str
    rate_per_kg: float
    currency: str
    source_name: str
    source_type: str
    source_reference: str | None = None
    reported_by_user_id: str | None = None
    observed_at: str
    effective_date: str
    verification_status: Literal["pending", "approved", "rejected", "published"]
    verified_by_user_id: str | None = None
    rejection_reason: str | None = None
    published_at: str | None = None
    created_at: str
    updated_at: str
    version: int
