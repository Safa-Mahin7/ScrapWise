"""Platform eligibility used by discovery and by the existing assignment route."""


def assignment_owner_matches(trader_expression, legacy_actor_matches):
    """Use the team relationship only for records predating explicit ownership."""
    return {"$or": [
        {"$and": [
            {"$eq": [{"$type": "$assigned_trader_id"}, "missing"]},
            legacy_actor_matches,
        ]},
        {"$eq": ["$assigned_trader_id", trader_expression]},
    ]}


def eligible_pickup_filter(trader, database):
    if trader.get("service_profile_verified") is not True:
        return None
    localities = set(trader.get("service_localities") or [])
    materials = set(trader.get("supported_materials") or [])
    if not localities or not materials:
        return None
    disabled_localities = database["platform_localities"].find(
        {"active": False}, {"_id": 0, "locality_id": 1}
    )
    disabled_materials = database["platform_materials"].find(
        {"active": False}, {"_id": 0, "material_id": 1}
    )
    localities.difference_update(row["locality_id"] for row in disabled_localities)
    materials.difference_update(row["material_id"] for row in disabled_materials)
    if not localities or not materials:
        return None
    return {
        "status": "pending",
        "assigned_collector_id": None,
        "collection_transaction_id": {"$exists": False},
        "locality_id": {"$in": sorted(localities)},
        "materials.0": {"$exists": True},
        "materials": {"$not": {"$elemMatch": {"$nin": sorted(materials)}}},
    }
