import os
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timedelta, timezone
from threading import Barrier
from uuid import uuid4

import pytest
from fastapi import HTTPException
from fastapi.testclient import TestClient
from pymongo import MongoClient
from pymongo.collection import Collection

from backend.app.auth.dependencies import get_auth_db
from backend.app.auth.security import token_digest
from backend.app.main import app
from backend.app.routers.collection_transactions import create_transaction
from backend.app.schemas.collection_transaction import CollectionTransactionCreate
from backend.app.services.collection_transaction_index import (
    ensure_collection_transaction_index,
)

TEST_URI = "mongodb://127.0.0.1:27028/?replicaSet=scrapwiseTestRs&directConnection=true"


@pytest.fixture
def replica_set_database():
    uri = os.environ.get("SCRAPWISE_TEST_MONGODB_URI")
    if not uri:
        pytest.skip(
            "Set SCRAPWISE_TEST_MONGODB_URI to a local MongoDB replica set "
            "to run database atomicity tests."
        )
    if uri != TEST_URI:
        pytest.fail("MongoDB tests require the approved direct loopback URI")

    client = MongoClient(uri, serverSelectionTimeoutMS=2000)
    try:
        hello = client.admin.command("hello")
        if (
            hello.get("setName") != "scrapwiseTestRs"
            or hello.get("me") != "127.0.0.1:27028"
            or hello.get("isWritablePrimary") is not True
        ):
            pytest.fail("The approved MongoDB endpoint is not a writable primary")

        database = client[f"scrapwise_tx_test_{uuid4().hex}"]
        print(f"MongoDB {hello['setName']} primary {hello['me']} using {database.name}")
        database.create_collection("pickup_requests")
        database.create_collection("users")
        database.create_collection("collection_transactions")
        ensure_collection_transaction_index(
            database["collection_transactions"],
            apply=True,
        )
        yield database
    finally:
        try:
            if "database" in locals():
                client.drop_database(database.name)
                assert database.name not in client.list_database_names()
                print(f"Cleanup verified: {database.name}")
        finally:
            client.close()


def _seed_collection(database):
    database["users"].insert_one({
        "user_id": "collector-1",
        "role": "collector",
        "status": "active",
        "phone_verified": True,
    })
    database["pickup_requests"].insert_one({
        "request_id": "pickup-1",
        "household_id": "household-1",
        "locality_id": "locality-1",
        "assigned_collector_id": "collector-1",
        "status": "pending",
    })


def _payload():
    return CollectionTransactionCreate(
        request_id="pickup-1",
        household_id="household-1",
        locality_id="locality-1",
        collector_id="collector-1",
        recorded_by_user_id="collector-1",
        entry_mode="collector_self",
        materials=[{
            "material_type": "newspaper",
            "actual_weight_kg": 2.5,
            "agreed_rate_per_kg": 10,
        }],
        weighed_at=datetime.now(timezone.utc),
    )


def _collector():
    return {"user_id": "collector-1", "role": "collector"}


def test_replica_set_allows_only_one_concurrent_transaction(replica_set_database):
    database = replica_set_database
    _seed_collection(database)
    barrier = Barrier(2, timeout=10)

    def submit():
        barrier.wait()
        try:
            result = create_transaction(_payload(), database, _collector())
            return result["transaction_id"]
        except HTTPException as error:
            return error.status_code

    with ThreadPoolExecutor(max_workers=2) as executor:
        results = list(executor.map(lambda _: submit(), range(2)))

    print(f"Transaction concurrency results (created ID or HTTP status): {results}")
    assert sum(isinstance(result, str) for result in results) == 1
    assert results.count(409) == 1
    assert database["collection_transactions"].count_documents(
        {"request_id": "pickup-1"}
    ) == 1
    pickup = database["pickup_requests"].find_one({"request_id": "pickup-1"})
    assert pickup["collection_transaction_id"] in results


def test_replica_set_rolls_back_pickup_claim_when_insert_fails(replica_set_database):
    database = replica_set_database
    database.drop_collection("collection_transactions")
    database.create_collection(
        "collection_transactions",
        validator={
            "$jsonSchema": {
                "bsonType": "object",
                "required": ["test_only_rejected"],
            },
        },
    )
    ensure_collection_transaction_index(
        database["collection_transactions"],
        apply=True,
    )
    _seed_collection(database)

    with pytest.raises(HTTPException) as failure:
        create_transaction(_payload(), database, _collector())

    assert failure.value.status_code == 503
    pickup = database["pickup_requests"].find_one({"request_id": "pickup-1"})
    assert "collection_transaction_id" not in pickup
    assert database["collection_transactions"].count_documents({}) == 0
    print("Transaction insert failure returned 503 and rolled back the claim")

    database.command("collMod", "collection_transactions", validator={})
    created = create_transaction(_payload(), database, _collector())
    assert database["pickup_requests"].find_one(
        {"request_id": "pickup-1"}
    )["collection_transaction_id"] == created["transaction_id"]
    assert database["collection_transactions"].count_documents(
        {"request_id": "pickup-1"}
    ) == 1
    print(f"Transaction retry created {created['transaction_id']}")


def test_replica_set_assignment_has_one_http_winner(replica_set_database, monkeypatch):
    database = replica_set_database
    for number in (1, 2):
        trader = f"trader-{number}"
        database.users.insert_many([
            {"user_id": trader, "role": "trader", "status": "active", "phone_verified": True,
             "service_profile_verified": True, "service_localities": ["cowl_bazar"],
             "supported_materials": ["newspaper"]},
            {"user_id": f"collector-{number}", "role": "collector", "status": "active",
             "phone_verified": True, "invited_by_user_id": trader},
        ])
        database.auth_sessions.insert_one({
            "user_id": trader,
            "token_hash": token_digest(f"test-trader-{number}"),
            "revoked": False,
            "expires_at": datetime.now(timezone.utc) + timedelta(minutes=10),
        })
    database.pickup_requests.insert_one({
        "request_id": "pickup-1", "status": "pending",
        "locality_id": "cowl_bazar", "materials": ["newspaper"],
    })
    monkeypatch.setitem(app.dependency_overrides, get_auth_db, lambda: database)
    before_write = Barrier(2, timeout=10)
    original_update = Collection.update_one

    def synchronized_update(collection, query, *args, **kwargs):
        if collection.full_name == database.pickup_requests.full_name:
            assert query["assigned_collector_id"] == {"$exists": False}
            assert query["assigned_by_user_id"] == {"$exists": False}
            before_write.wait()
        return original_update(collection, query, *args, **kwargs)

    def assign(number):
        return TestClient(app).post(
            "/api/pickups/pickup-1/assignment",
            headers={"Authorization": f"Bearer test-trader-{number}"},
            json={"collector_id": f"collector-{number}"},
        )

    with monkeypatch.context() as patch:
        patch.setattr(Collection, "update_one", synchronized_update)
        with ThreadPoolExecutor(max_workers=2) as pool:
            responses = list(pool.map(assign, (1, 2)))

    statuses = [response.status_code for response in responses]
    print(f"Assignment HTTP responses: {[(r.status_code, r.json()) for r in responses]}")
    assert sorted(statuses) == [200, 409]
    winner = statuses.index(200) + 1
    loser = statuses.index(409) + 1
    assert responses[winner - 1].json() == {
        "message": "Pickup assigned", "request_id": "pickup-1",
        "collector_id": f"collector-{winner}",
    }
    assert responses[loser - 1].json() == {"detail": "Pickup assignment changed"}
    stored = database.pickup_requests.find_one({"request_id": "pickup-1"}, {"_id": 0})
    assert stored["assigned_collector_id"] == f"collector-{winner}"
    assert stored["assigned_by_user_id"] == f"trader-{winner}"
    assert len(stored["assignment_history"]) == 1
    assert stored["assignment_history"][0]["actor_user_id"] == f"trader-{winner}"
    assert stored["assignment_history"][0]["collector_id"] == f"collector-{winner}"
    retry = assign(loser)
    assert retry.status_code == 403
    assert database.pickup_requests.find_one({"request_id": "pickup-1"}, {"_id": 0}) == stored
    count = database.collection_transactions.count_documents({})
    assert count == 0
    print(f"Stored assignment: {stored}; losing retry: {retry.status_code}; transactions: {count}")



def test_daily_price_publication_is_scoped_and_versioned(replica_set_database, monkeypatch):
    from backend.app.services.scrap_price_service import ensure_price_indexes

    database = replica_set_database
    ensure_price_indexes(database.scrap_prices)
    for role, user_id, permissions in (
        ("admin", "publisher", ["prices:manage"]),
        ("admin", "administrator", ["accounts:manage", "pickups:read_all"]),
        ("household", "household", []),
        ("trader", "trader", []),
        ("trader", "other-trader", []),
        ("collector", "collector", []),
    ):
        database.users.insert_one({
            "role": role, "user_id": user_id, "permissions": permissions,
            "phone_verified": True, "status": "active",
        })
        database.auth_sessions.insert_one({
            "user_id": user_id, "token_hash": token_digest(user_id),
            "revoked": False, "expires_at": datetime.now(timezone.utc) + timedelta(minutes=10),
        })
    database.collection_transactions.insert_one({"request_id": "existing", "total_amount": 42, "transaction_status": "confirmed"})
    monkeypatch.setitem(app.dependency_overrides, get_auth_db, lambda: database)
    client = TestClient(app)

    def auth(user_id):
        return {"Authorization": f"Bearer {user_id}"}

    payload = {
        "material_id": "newspaper", "market_stage": "household_buying",
        "rate_per_kg": 8, "source_name": "Fixture market contact",
        "source_reference": "Private fixture evidence",
        "observed_at": datetime.now(timezone.utc).isoformat(),
    }
    assert client.get("/api/prices/published").status_code == 401
    assert client.post("/api/prices/publish", headers=auth("administrator"), json=payload).status_code == 403
    assert client.post("/api/prices/report", headers=auth("household"), json=payload).status_code == 403
    assert client.post("/api/prices/report", headers=auth("trader"), json={**payload, "currency": "USD"}).status_code == 422
    submitted = client.post("/api/prices/report", headers=auth("trader"), json=payload)
    assert submitted.status_code == 201, submitted.text
    assert client.post("/api/prices/report", headers=auth("trader"), json=payload).status_code == 409
    price_id = submitted.json()["price_id"]
    assert client.get("/api/prices/my-reports", headers=auth("other-trader")).json()["items"] == []
    assert client.get("/api/prices/published", headers=auth("household")).json()["prices"] == []
    approval = f"/api/prices/submissions/{price_id}/approve"
    assert client.post(approval, headers=auth("publisher")).status_code == 200
    assert client.post(approval, headers=auth("publisher")).status_code == 404
    assert client.post("/api/prices/publish", headers=auth("publisher"), json=payload).status_code == 409

    def correct(_):
        return client.post(
            f"/api/prices/corrections/{price_id}", headers=auth("publisher"),
            json={"new_rate_per_kg": 9, "reason": "Corrected source reading"},
        ).status_code

    with ThreadPoolExecutor(max_workers=2) as pool:
        assert sorted(pool.map(correct, range(2))) == [201, 409]
    for role in ("household", "trader", "collector"):
        prices = client.get("/api/prices/published", headers=auth(role)).json()["prices"]
        assert len(prices) == 1
        assert prices[0]["rate_per_kg"] == 9
        assert "source_reference" not in prices[0]
        assert "reported_by_user_id" not in prices[0]
    history = client.get("/api/prices/history", headers=auth("household")).json()["items"]
    assert [row["rate_per_kg"] for row in history] == [9, 8]
    assert database.collection_transactions.find_one({"request_id": "existing"})["total_amount"] == 42
    unauthorized_paths = ("/api/prices/publish", f"/api/prices/corrections/{price_id}")
    for role in ("household", "trader"):
        for path in unauthorized_paths:
            body = payload if path.endswith("publish") else {"new_rate_per_kg": 10, "reason": "Fixture"}
            assert client.post(path, headers=auth(role), json=body).status_code == 403

    rejected = client.post("/api/prices/report", headers=auth("trader"), json={
        **payload, "market_stage": "trader_buying",
    }).json()
    rejection_path = f"/api/prices/submissions/{rejected['price_id']}/reject"
    assert client.post(rejection_path, headers=auth("publisher"),
                       json={"reason": "Unverified fixture source"}).json()["verification_status"] == "rejected"
    assert client.get("/api/prices/my-reports", headers=auth("trader")).json()["items"][0]["verification_status"] == "rejected"

    from backend.app.services.scrap_price_service import BALLARI_TZ
    effective_date = (datetime.now(BALLARI_TZ).date() - timedelta(days=1)).isoformat()
    direct = client.post("/api/prices/publish", headers=auth("publisher"), json={
        **payload, "quality_grade": "clean", "market_stage": "trader_selling",
        "locality_id": "cowl_bazar", "effective_date": effective_date, "rate_per_kg": 12,
    })
    assert direct.status_code == 201, direct.text
    assert direct.json()["effective_date"] == effective_date
    for role in ("household", "trader", "collector", "publisher"):
        prices = client.get("/api/prices/published", headers=auth(role)).json()["prices"]
        assert [(row["market_stage"], row["rate_per_kg"]) for row in prices] == (
            [("household_buying", 9), ("trader_selling", 12)]
            if role in ("trader", "publisher") else [("household_buying", 9)]
        )
    assert database.collection_transactions.find_one({"request_id": "existing"})["total_amount"] == 42

    flags_path = "/api/auth/admin/capabilities"
    assert client.get(flags_path, headers=auth("administrator")).json()["prices"] is False
    database.users.update_one({"user_id": "administrator"}, {"$addToSet": {"permissions": {"$each": [
        "prices:manage", "transactions:read_all", "pickups:cluster",
    ]}}})
    capabilities = client.get(flags_path, headers=auth("administrator")).json()
    assert all(capabilities[key] for key in ("accounts", "pickups", "prices", "clusters", "reports"))
    assert capabilities["revenue"] is False
    assert capabilities["revenueManage"] is False
    assert capabilities["rewards"] is False
    assert capabilities["rewardsManage"] is False
    assert client.get("/api/platform/admin/reports", headers=auth("administrator")).status_code == 200
    assert client.post("/api/pickups/cluster", headers=auth("administrator"), json={}).status_code == 200
    assert client.get("/api/platform/intelligence/clusters", headers=auth("administrator")).status_code == 200
    batch_url = "/api/prices/publish-batch"
    corrected = client.get("/api/prices/published", headers=auth("household")).json()["prices"][0]
    batch = {
        **{key: payload[key] for key in ("source_name", "source_reference", "observed_at")},
        "effective_date": corrected["effective_date"],
        "rates": [
            {"material_id": "newspaper", "rate_per_kg": 9, "expected_price_id": corrected["price_id"]},
            {"material_id": "cardboard", "rate_per_kg": 5, "expected_price_id": None},
            {"material_id": "PET_plastic", "rate_per_kg": 11, "expected_price_id": None},
        ],
    }
    for role in ("household", "collector", "trader"):
        assert client.post(batch_url, headers=auth(role), json=batch).status_code == 403
    invalid = {**batch, "rates": [*batch["rates"], {
        "material_id": "non-booking", "rate_per_kg": 10, "expected_price_id": None,
    }]}
    assert client.post(batch_url, headers=auth("administrator"), json=invalid).status_code == 422
    zero = {**batch, "rates": [{**batch["rates"][1], "rate_per_kg": 0}]}
    assert client.post(batch_url, headers=auth("administrator"), json=zero).status_code == 422
    duplicate = {**batch, "rates": [batch["rates"][2], {**batch["rates"][2], "material_id": "pet_plastic"}]}
    assert client.post(batch_url, headers=auth("administrator"), json=duplicate).status_code == 422
    assert database.scrap_prices.count_documents({"material_id": "cardboard"}) == 0

    def publish(_):
        return client.post(batch_url, headers=auth("administrator"), json=batch)

    with ThreadPoolExecutor(max_workers=2) as pool:
        responses = list(pool.map(publish, range(2)))
    assert sorted(response.status_code for response in responses) == [201, 409]
    assert next(response.json()["count"] for response in responses if response.status_code == 201) == 2
    assert database.scrap_prices.count_documents({"material_id": "newspaper", "market_stage": "household_buying"}) == 2
    assert database.admin_audit_logs.count_documents({"action": "daily_prices_published"}) == 1
    updated = client.post(batch_url, headers=auth("administrator"), json={
        **batch, "rates": [{**batch["rates"][0], "rate_per_kg": 10}],
    })
    assert updated.status_code == 201
    assert updated.json()["prices"][0]["version"] == 3
    assert updated.json()["prices"][0]["corrects_price_id"] == corrected["price_id"]
    history = client.get("/api/prices/history", params={"material_id": "newspaper"},
                         headers=auth("household")).json()["items"]
    assert [row["rate_per_kg"] for row in history] == [10, 9, 8]
    conflict = {**batch, "rates": [
        {"material_id": "glass", "rate_per_kg": 3, "expected_price_id": None},
        batch["rates"][1],
    ]}
    assert client.post(batch_url, headers=auth("administrator"), json=conflict).status_code == 409
    assert database.scrap_prices.count_documents({"material_id": "glass"}) == 0
    for role in ("household", "collector", "trader", "administrator"):
        result = client.get("/api/prices/published", params={
            "material_id": "PET_plastic", "market_stage": "household_buying",
        }, headers=auth(role)).json()["prices"]
        assert [(row["material_id"], row["rate_per_kg"]) for row in result] == [("pet_plastic", 11)]
    assert database.collection_transactions.find_one({"request_id": "existing"})["total_amount"] == 42

    assert client.get("/api/platform/intelligence/clusters", headers=auth("publisher")).status_code == 403
    assert client.get("/api/platform/intelligence/clusters", headers=auth("collector")).status_code == 403



def test_platform_management_and_cross_team_scoping(replica_set_database, monkeypatch):
    database = replica_set_database
    users = [
        ("admin", "admin", ["accounts:manage", "pickups:read_all", "transactions:read_all"]),
        ("household", "household", []),
        ("trader", "trader-1", []),
        ("trader", "trader-2", []),
        ("collector", "collector-1", []),
        ("collector", "collector-2", []),
    ]
    for role, user_id, permissions in users:
        database.users.insert_one({
            "role": role, "user_id": user_id, "permissions": permissions,
            "phone_verified": True, "status": "active",
            **({"invited_by_user_id": user_id.replace("collector", "trader")} if role == "collector" else {}),
        })
        database.auth_sessions.insert_one({
            "user_id": user_id, "token_hash": token_digest(user_id),
            "revoked": False, "expires_at": datetime.now(timezone.utc) + timedelta(minutes=10),
        })
    database.users.update_one({"user_id": "household"}, {"$set": {"mobile": "+919000000001"}})
    now = datetime.now(timezone.utc)
    database.pickup_requests.insert_one({
        "request_id": "opportunity", "household_id": "household", "status": "pending",
        "locality_id": "cowl_bazar", "materials": ["newspaper"],
        "notes": "Private fixture address", "latitude": 15.13, "longitude": 76.89,
        "created_at": now,
    })
    monkeypatch.setitem(app.dependency_overrides, get_auth_db, lambda: database)
    api = TestClient(app)

    def auth(user_id):
        return {"Authorization": f"Bearer {user_id}"}

    opportunities = "/api/platform/trader/opportunities"
    assert api.get(opportunities, headers=auth("trader-1")).json()["opportunities"] == []
    profile = {"service_localities": ["cowl_bazar"], "supported_materials": ["newspaper"]}
    update = "/api/platform/admin/traders/trader-1/service-area"
    assert api.post(update, headers=auth("trader-1"), json=profile).status_code == 403
    assert api.post(update, headers=auth("admin"), json={**profile, "supported_materials": ["unknown"]}).status_code == 422
    assert api.post(update, headers=auth("admin"), json=profile).status_code == 200
    rows = api.get(opportunities, headers=auth("trader-1")).json()["opportunities"]
    assert [row["request_id"] for row in rows] == ["opportunity"]
    assert not {"household_id", "latitude", "longitude", "notes"} & rows[0].keys()
    assert api.get(opportunities, headers=auth("trader-2")).json()["opportunities"] == []
    workspace = "/api/platform/trader/workspace"
    analytics = "/api/platform/trader/analytics"
    assert api.get(workspace, headers=auth("household")).status_code == 403
    assert api.get(analytics, headers=auth("collector-1")).status_code == 403
    result = api.get(workspace, headers=auth("trader-1"))
    assert result.status_code == 200, result.text
    assert result.json()["opportunities"] == rows
    assert result.json()["demand"] == [{"locality_id": "cowl_bazar", "requests": 1}]
    cells = result.json()["demand_cells"]
    assert cells == [{"south": 15.13, "west": 76.89, "north": 15.14, "east": 76.90, "requests": 1}]
    assert "heatmap_points" not in result.json()

    assert api.get(workspace, headers=auth("trader-1"),
                   params={"material_id": "steel"}).json()["eligible_count"] == 0
    assignment = "/api/pickups/opportunity/assignment"
    assert api.post(assignment, headers=auth("trader-1"), json={"collector_id": "collector-2"}).status_code == 403
    assert api.post(assignment, headers=auth("trader-1"), json={"collector_id": "collector-1"}).status_code == 200
    assert api.get(opportunities, headers=auth("trader-1")).json()["opportunities"] == []
    assert api.get("/api/platform/collector/pickups", headers=auth("collector-2")).json()["pickups"] == []
    own = api.get("/api/platform/collector/pickups", headers=auth("collector-1")).json()["pickups"]
    assert len(own) == 1 and own[0]["notes"] == "Private fixture address"
    assert own[0]["household_mobile"] == "+919000000001"
    assert api.get("/api/platform/collector/pickups", headers=auth("trader-1")).status_code == 403
    assert api.get("/api/platform/collector/history/unknown/receipt",
                   headers=auth("collector-2")).status_code == 404
    assert api.get(workspace, headers=auth("trader-1"),
                   params={"material_id": "steel"}).json()["assigned_map"] == []
    assigned = api.get(workspace, headers=auth("trader-1")).json()
    assert assigned["collections"][0]["request_id"] == "opportunity"
    assert assigned["active_assignments"] == 1
    assert not {"household_id", "notes"} & assigned["collections"][0].keys()
    assert api.get(workspace, headers=auth("trader-2")).json()["collections"] == []
    database.pickup_requests.insert_one({
        "request_id": "unrelated-assignment", "assigned_by_user_id": "trader-1",
        "assigned_collector_id": "collector-2", "status": "pending",
    })
    assert api.get(workspace, headers=auth("trader-1")).json()["collection_count"] == 1


    assert api.get("/api/platform/admin/pickups", headers=auth("admin")).json()["items"][0]["assignment_state"] == "assigned"

    states = (("confirmed", 2.0), ("disputed", 99.0))
    for state, weight in states:
        database.collection_transactions.insert_one({
            "transaction_id": state, "request_id": state, "transaction_status": state,
            "weighed_at": now, "locality_id": "cowl_bazar", "collector_id": "collector-1",
            "materials": [{"material_type": "newspaper", "actual_weight_kg": weight}],
        })
    reports = "/api/platform/admin/reports"
    assert api.get(reports, headers=auth("trader-1")).status_code == 403
    report = api.get(reports, headers=auth("admin"))
    assert report.status_code == 200, report.text
    assert report.json()["by_material"] == [{"key": "newspaper", "weight_kg": 2.0}]
    assert report.json()["by_trader"] == [{"key": "trader-1", "collections": 1}]
    # Scope must require a linked request with matching Collector and owner.
    for state, _ in states:
        database.pickup_requests.insert_one({
            "request_id": state, "assigned_by_user_id": "trader-1",
            "assigned_collector_id": "collector-1", "collection_transaction_id": state,
        })
    overview = api.get(analytics, headers=auth("trader-1")).json()
    assert overview["confirmed"][0]["kg"] == 2.0
    assert overview["confirmed"][0]["count"] == 1
    assert api.get(analytics, headers=auth("trader-2")).json()["confirmed"] == []


    partner = {
        "name": "Fixture partner", "partner_type": "recycler", "locality_id": "cowl_bazar",
        "authorization_ref": "Fixture reference", "contact_info": "Fixture contact",
    }
    add = "/api/platform/admin/ewaste/partners"
    created = api.post(add, headers=auth("admin"), json=partner)
    assert created.status_code == 201
    assert api.get("/api/platform/ewaste/partners", headers=auth("household")).json()["partners"] == []
    assert api.post(f"{add}/{created.json()['partner_id']}", headers=auth("admin"),
                    json={**partner, "verified": True}).status_code == 200
    listed = api.get("/api/platform/ewaste/partners", headers=auth("household")).json()["partners"]
    assert len(listed) == 1 and "created_by_user_id" not in listed[0]

    status_path = "/api/platform/admin/users/collector-1/"
    assert api.post(status_path + "suspend", headers=auth("admin"),
                    json={"reason": "Fixture suspension"}).status_code == 200
    assert api.get("/api/platform/collector/pickups", headers=auth("collector-1")).status_code == 401
    assert api.post(status_path + "reactivate", headers=auth("admin"),
                    json={"reason": "Fixture reactivation"}).status_code == 200
    audit = api.get("/api/platform/admin/audit-logs", headers=auth("admin"),
                    params={"target_id": "collector-1"}).json()["items"]
    assert {row["action"] for row in audit} == {"user_suspended", "user_reactivated"}



def test_intelligence_retrieves_actual_cluster_members_and_demand(replica_set_database, monkeypatch):
    database = replica_set_database
    database.users.insert_one({
        "role": "admin", "user_id": "analyst", "status": "active", "phone_verified": True,
        "permissions": ["pickups:read_all", "pickups:cluster"],
    })
    database.auth_sessions.insert_one({
        "user_id": "analyst", "token_hash": token_digest("intelligence-fixture"),
        "revoked": False, "expires_at": datetime.now(timezone.utc) + timedelta(minutes=10),
    })
    monkeypatch.setitem(app.dependency_overrides, get_auth_db, lambda: database)
    api = TestClient(app)
    headers = {"Authorization": "Bearer intelligence-fixture"}
    base = {
        "preferred_date": "2026-11-28", "locality_id": "cowl_bazar",
        "materials": ["newspaper", "cardboard"], "preferred_time_slot": "morning",
        "status": "pending",
    }
    for i, latitude in enumerate((15.14, 15.1401, 15.17, None)):
        database.pickup_requests.insert_one({**base, "request_id": f"pickup-{i}",
            "latitude": latitude, "longitude": 76.92})
    demand = api.get("/api/pickups/heatmap", params={"time_slot": "morning"},
                     headers=headers).json()
    assert demand["request_count"] == 3
    assert demand["matching_request_count"] == 4
    assert demand["invalid_coordinate_records"] == 1
    assert demand["locality_counts"] == {"cowl_bazar": 4}
    assert demand["material_counts"] == {"newspaper": 4, "cardboard": 4}

    response = api.post("/api/pickups/cluster", headers=headers, json={})
    assert response.status_code == 200, response.text
    assert response.json()["total_clusters"] == 1
    database.pickup_requests.insert_one({**base, "request_id": "new",
        "latitude": 15.15, "longitude": 76.92})
    result = api.get("/api/platform/intelligence/clusters", headers=headers).json()
    assert result["clustering_run_id"] == response.json()["clustering_run_id"]
    assert result["parameters"] == {"eps_metres": 500.0, "min_samples": 2}
    assert result["eligible_point_count"] == 4
    assert result["count"] == result["noise_count"] == result["unclustered_count"] == 1
    assert result["clusters"][0]["number_of_requests"] == result["clusters"][0]["visible_members"] == 2
    assert sorted(point["status"] for point in result["points"]) == [
        "clustered", "clustered", "noise", "unclustered",
    ]
    assert all("request_id" not in point and "household_id" not in point for point in result["points"])
    filtered = api.get("/api/platform/intelligence/clusters", headers=headers,
        params={"locality_id": "other"}).json()
    assert filtered["eligible_point_count"] == 0
    assert filtered["clustering_run_id"] == result["clustering_run_id"]

    forecast = api.get("/api/forecast").json()
    assert forecast["data_source"] == "synthetic_prototype"
    assert abs(sum(row["predicted_collection_kg_next_7_days"] for row in forecast["localities"])
               - sum(row["predicted_collection_kg_next_7_days"] for row in forecast["materials"])) < 0.01


@pytest.mark.parametrize("assignment_mode", ["trader", "admin", "legacy-admin"])
def test_trader_coverage_request_keeps_unverified_trader_out_until_review(
    replica_set_database, monkeypatch, assignment_mode,
):
    db = replica_set_database
    _inventory_users(db, monkeypatch)
    api = TestClient(app)
    trader = {"Authorization": "Bearer inventory-trader"}
    admin = {"Authorization": "Bearer inventory-admin"}
    household = {"Authorization": "Bearer inventory-household"}
    collector = {"Authorization": "Bearer inventory-collector"}
    fees = api.get("/api/pickups/fees", headers=household)
    assert fees.status_code == 200
    assert fees.json()["society"] == 500
    booking = api.post("/api/pickups", headers=household, json={
        "booking_type": "society", "accepted_fee_paise": 500,
        "household_id": "inventory-household", "locality_id": "cowl_bazar",
        "latitude": 15.13649, "longitude": 76.91, "preferred_date": "2026-11-29",
        "preferred_time_slot": "morning", "materials": ["newspaper"], "notes": "Private fixture note",
    })
    assert booking.status_code == 201, booking.text
    request_id = booking.json()["request_id"]
    db.users.update_one({"user_id": "inventory-collector"}, {"$set": {"status": "suspended"}})
    path = "/api/platform/trader/opportunities"
    assert api.get(path, headers=trader).json()["opportunities"] == []
    review = "/api/platform/admin/traders/inventory-trader/service-request"
    payload = {"service_localities": ["cowl_bazar"], "supported_materials": ["newspaper"]}
    created = api.post("/api/platform/trader/service-request", headers=trader, json=payload)
    assert created.status_code == 202, created.text
    assert api.get(path, headers=trader).json()["opportunities"] == []
    decision = {"request_id": created.json()["request_id"], "approve": True}
    assert api.post(review, headers=trader, json=decision).status_code == 403
    assert api.post(review, headers=admin, json=decision).status_code == 200
    assert api.post(review, headers=admin, json=decision).status_code == 409
    opportunities = api.get(path, headers=trader).json()["opportunities"]
    assert [row["request_id"] for row in opportunities] == [request_id]
    assert not {"latitude", "longitude", "household_id", "notes"} & opportunities[0].keys()
    assignment = f"/api/pickups/{request_id}/assignment"
    assert api.post(assignment, headers=trader, json={"collector_id": "inventory-collector"}).status_code != 200
    db.users.update_one({"user_id": "inventory-collector"}, {"$set": {"status": "active"}})
    actor = trader if assignment_mode == "trader" else admin
    assigned = api.post(assignment, headers=actor, json={"collector_id": "inventory-collector"})
    assert assigned.status_code == 200, assigned.text
    stored = db.pickup_requests.find_one({"request_id": request_id})
    assert stored["assigned_trader_id"] == "inventory-trader"
    assert stored["assigned_by_user_id"] == ("inventory-trader" if assignment_mode == "trader" else "inventory-admin")
    assert stored["assignment_history"][0]["trader_id"] == "inventory-trader"
    if assignment_mode == "legacy-admin":
        db.pickup_requests.update_one({"request_id": request_id}, {"$unset": {"assigned_trader_id": ""}})
    assert api.get("/api/platform/collector/pickups", headers=collector).json()["pickups"][0]["request_id"] == request_id
    collection = api.post("/api/transactions", headers=collector, json={
        "request_id": request_id, "household_id": "inventory-household",
        "locality_id": "cowl_bazar", "collector_id": "inventory-collector",
        "recorded_by_user_id": "inventory-collector", "entry_mode": "collector_self",
        "weighed_at": "2026-11-29T08:00:00Z",
        "materials": [{"material_type": "newspaper", "actual_weight_kg": 2.5, "agreed_rate_per_kg": 10}],
    })
    assert collection.status_code == 201, collection.text
    transaction_id = collection.json()["transaction_id"]
    history = "/api/platform/collector/history"
    collector_history = api.get(history, headers=collector).json()
    assert collector_history["confirmed_count"] == 0
    assert collector_history["records"][0]["transaction_id"] == transaction_id
    assert collector_history["records"][0]["transaction_status"] == "awaiting_household_confirmation"
    assert "household_id" not in collector_history["records"][0]
    assert api.get(history, headers=trader).status_code == 403
    receipt_view = f"{history}/{transaction_id}/receipt"
    assert api.get(receipt_view, headers=collector).json() == {"receipt_recorded": False}
    inventory = "/api/platform/trader/inventory"
    assert api.get(inventory, headers=trader).json()["pending"] == []
    decision = api.post(f"/api/transactions/{transaction_id}/confirm",
                        headers=household, json={"household_id": "inventory-household"})
    assert decision.status_code == 200, decision.text
    assert api.get(inventory, headers=trader).json()["pending"][0]["remaining_grams"] == 2500
    assert api.get("/api/platform/admin/inventory", headers=admin).json()["pending_summary"]["grams"] == 2500
    other = {"Authorization": "Bearer inventory-other"}
    assert api.get(inventory, headers=other).json()["pending"] == []
    receipt_payload = {
        "operation_id": "workflow-receipt", "kind": "receipt", "material_id": "newspaper",
        "kg": "2.5", "movement_date": "2026-11-29", "transaction_id": transaction_id, "line": 0,
    }
    assert api.post(f"{inventory}/movements", headers=other, json=receipt_payload).status_code == 404
    receipt = api.post(f"{inventory}/movements", headers=trader, json=receipt_payload)
    assert receipt.status_code == 200, receipt.text
    assert api.get(receipt_view, headers=collector).json() == {"receipt_recorded": True}
    assert api.get(history, headers=collector).json()["confirmed_count"] == 1
    overview = api.get("/api/platform/admin/inventory", headers=admin).json()
    assert overview["balances"][0]["grams"] == 2500
    recorded = api.get("/api/transactions/my", headers=household).json()[0]
    assert recorded["total_amount"] == 25
    expected_fee = 0 if assignment_mode == "legacy-admin" else 5
    assert recorded["convenience_fee"] == expected_fee
    assert recorded["household_payout"] == 25 - expected_fee
    charge = db.platform_fee_assessments.find_one({"transaction_id": transaction_id})
    assert charge["fee_payer"] == "household"
    assert charge["fee_amount"] == expected_fee
    assert recorded["transaction_status"] == "confirmed"


def _inventory_users(db, monkeypatch):
    users = [
        {"user_id": "inventory-trader", "role": "trader"},
        {"user_id": "inventory-other", "role": "trader"},
        {"user_id": "inventory-household", "role": "household"},
        {"user_id": "inventory-collector", "role": "collector", "invited_by_user_id": "inventory-trader"},
        {"user_id": "inventory-admin", "role": "admin", "permissions": ["accounts:manage", "transactions:read_all", "pickups:assign"]},
    ]
    db.users.insert_many([{**row, "status": "active", "phone_verified": True} for row in users])
    db.auth_sessions.insert_many([
        {"user_id": row["user_id"], "token_hash": token_digest(row["user_id"]),
         "revoked": False, "expires_at": datetime.now(timezone.utc) + timedelta(minutes=10)}
        for row in users
    ])
    monkeypatch.setitem(app.dependency_overrides, get_auth_db, lambda: db)


def test_inventory_receipts_retries_concurrency_and_reconciliation(replica_set_database, monkeypatch):
    db = replica_set_database
    _inventory_users(db, monkeypatch)
    db.pickup_requests.insert_one({
        "request_id": "inventory-pickup", "assigned_by_user_id": "inventory-trader",
        "assigned_collector_id": "inventory-collector", "collection_transaction_id": "inventory-source",
    })
    db.collection_transactions.insert_one({
        "request_id": "inventory-pickup", "collector_id": "inventory-collector",
        "transaction_id": "inventory-source", "transaction_status": "awaiting_household_confirmation",
        "materials": [{"material_type": "newspaper", "actual_weight_kg": 5.125, "agreed_rate_per_kg": 10}],
    })
    from backend.app.routers.inventory import ensure_inventory_indexes
    ensure_inventory_indexes(db)
    api = TestClient(app)

    def auth(actor):
        return {"Authorization": f"Bearer inventory-{actor}"}

    base = "/api/platform/trader/inventory"
    write = f"{base}/movements"
    receipt = {"operation_id": "receipt-partial", "kind": "receipt", "material_id": "newspaper",
               "kg": "2.125", "movement_date": "2026-11-29", "reason": "Partial delivery",
               "transaction_id": "inventory-source", "line": 0}
    assert api.get(base, headers=auth("trader")).json()["pending"] == []
    assert api.post(write, headers=auth("trader"), json=receipt).status_code == 404
    db.collection_transactions.update_one({"transaction_id": "inventory-source"},
                                           {"$set": {"transaction_status": "confirmed"}})
    assert api.get(base, headers=auth("trader")).json()["pending"][0]["remaining_grams"] == 5125
    assert api.get(base, headers=auth("other")).json()["pending"] == []
    assert api.post(write, headers=auth("other"), json=receipt).status_code == 404
    assert api.post(write, headers=auth("admin"), json=receipt).status_code == 403
    result = api.post(write, headers=auth("trader"), json=receipt)
    assert result.status_code == 200, result.text
    assert api.post(write, headers=auth("trader"), json=receipt).json()["delta_grams"] == 2125
    assert api.post(write, headers=auth("trader"), json={**receipt, "kg": "2"}).status_code == 409
    assert api.get(base, headers=auth("trader")).json()["pending"][0]["remaining_grams"] == 3000
    assert api.post(write, headers=auth("trader"), json={**receipt, "operation_id": "oversize-receipt", "kg": "4"}).status_code == 409

    def competing(payload):
        barrier = Barrier(2)
        def send(index):
            barrier.wait(timeout=10)
            return api.post(write, headers=auth("trader"),
                            json={**payload, "operation_id": f'{payload["kind"]}-race-{index}'}).status_code
        with ThreadPoolExecutor(max_workers=2) as pool:
            return sorted(pool.map(send, range(2)))

    assert competing({**receipt, "kg": "3"}) == [200, 409]
    assert api.get(base, headers=auth("trader")).json()["pending"] == []
    out = {"kind": "out", "material_id": "newspaper", "kg": "4.125",
           "movement_date": "2026-11-29", "purpose": "sale", "selling_rate": "12.50"}
    assert competing(out) == [200, 409]
    overview = api.get(base, headers=auth("trader")).json()
    assert overview["balances"][0]["grams"] == 1000
    assert sum(row["delta_grams"] for row in overview["items"]) == 1000
    assert api.get("/api/platform/admin/inventory", headers=auth("other")).status_code == 403
    admin = api.get("/api/platform/admin/inventory", headers=auth("admin")).json()
    assert admin["balances"][0]["grams"] == 1000
    assert all("selling_rate_paise" not in row for row in admin["items"])
    db.collection_transactions.update_one({"transaction_id": "inventory-source"},
                                           {"$set": {"transaction_status": "disputed"}})
    revised = api.get(base, headers=auth("trader")).json()
    assert revised["balances"][0]["grams"] == 1000
    assert any(row["requires_reconciliation"] for row in revised["items"])
    adjustment = {"operation_id": "adjust-add", "kind": "adjustment", "material_id": "newspaper",
                  "kg": "0.5", "movement_date": "2026-11-29", "direction": "add"}
    assert api.post(write, headers=auth("trader"), json=adjustment).status_code == 422
    assert api.post(write, headers=auth("trader"),
                    json={**adjustment, "reason": "Physical stock count", "kg": "0.0001"}).status_code == 422
    increased = api.post(write, headers=auth("trader"),
                         json={**adjustment, "reason": "Physical stock count"})
    assert increased.status_code == 200, increased.text
    decreased = api.post(write, headers=auth("trader"),
                         json={**adjustment, "operation_id": "adjust-remove", "direction": "remove",
                               "reason": "Contamination removed"})
    assert decreased.status_code == 200, decreased.text
    result = api.get(base, headers=auth("trader")).json()
    assert result["balances"][0]["grams"] == sum(row["delta_grams"] for row in result["items"]) == 1000
