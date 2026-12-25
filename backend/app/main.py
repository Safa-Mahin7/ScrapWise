from fastapi.middleware.cors import CORSMiddleware
from contextlib import asynccontextmanager
import asyncio
import logging
import os
from fastapi import FastAPI, HTTPException
from pymongo.errors import PyMongoError

from backend.app.database import client, DATABASE_NAME
from backend.app.routers.collection_transactions import router
from backend.app.routers.pickup_requests import router as pickup_router
from backend.app.routers.forecast import router as forecast_router
from backend.app.routers.auth import router as auth_router, initialize_auth_indexes
from backend.app.routers.platform import router as platform_router
from backend.app.routers.inventory import router as inventory_router, ensure_inventory_indexes
from backend.app.routers.scrap_prices import router as prices_router
from backend.app.services.scrap_price_service import ensure_price_indexes
from backend.app.services.collection_transaction_index import (
    verify_collection_transaction_index,
)

from backend.app.routers.revenue_rewards import router as revenue_rewards_router
from backend.app.services.revenue_rewards_service import (
    ensure_revenue_reward_indexes,
    ensure_default_fee_and_campaigns,
    process_pending_reward_events,
)

@asynccontextmanager
async def lifespan(app: FastAPI):
    initialize_auth_indexes()
    verify_collection_transaction_index(
        client[DATABASE_NAME]["collection_transactions"]
    )
    database = client[DATABASE_NAME]
    ensure_price_indexes(database["scrap_prices"])
    ensure_inventory_indexes(database)
    ensure_revenue_reward_indexes(database)
    ensure_default_fee_and_campaigns(database)
    database["platform_materials"].create_index("material_id", unique=True)
    database["platform_localities"].create_index("locality_id", unique=True)
    database["admin_audit_logs"].create_index("created_at")
    database["admin_audit_logs"].create_index([("target_id", 1), ("created_at", -1)])
    database["ewaste_partners"].create_index("partner_id", unique=True)
    stop_event = asyncio.Event()

    async def reward_outbox_worker():
        while not stop_event.is_set():
            try:
                await asyncio.to_thread(
                    process_pending_reward_events, database
                )
            except PyMongoError:
                logging.getLogger(__name__).warning(
                    "Reward processing temporarily unavailable"
                )

            try:
                await asyncio.wait_for(stop_event.wait(), timeout=30)
            except asyncio.TimeoutError:
                continue

    worker = asyncio.create_task(reward_outbox_worker())

    try:
        yield
    finally:
        stop_event.set()
        await worker

app = FastAPI(
    title="ScrapWise API",
    description="Smart Scrap Value Chain Analysis System",
    version="1.0.0",
    lifespan=lifespan,
)
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        origin.strip() for origin in os.getenv(
            "SCRAPWISE_CORS_ORIGINS",
            "http://localhost:3000,http://127.0.0.1:3000",
        ).split(",") if origin.strip() and origin.strip() != "*"
    ],
    allow_credentials=False,
    allow_methods=["GET", "POST", "OPTIONS"],
    allow_headers=["Authorization", "Content-Type"],
)
app.include_router(router)
app.include_router(pickup_router)
app.include_router(forecast_router)
app.include_router(auth_router)
app.include_router(platform_router)
app.include_router(inventory_router)
app.include_router(prices_router)
from backend.app.routers.ewaste import router as ewaste_router
app.include_router(ewaste_router)
app.include_router(revenue_rewards_router)

@app.get("/")
def home():
    return {
        "message": "Welcome to ScrapWise API",
        "status": "running",
    }


@app.get("/health")
def health_check():
    try:
        client.admin.command("ping")

        return {
            "status": "healthy",
            "database": DATABASE_NAME,
            "mongodb": "connected",
        }

    except PyMongoError as error:
        raise HTTPException(
            status_code=503,
            detail="MongoDB connection unavailable.",
        ) from error
