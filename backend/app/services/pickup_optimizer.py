from math import radians, sin, cos, sqrt, asin


def distance_km(a, b):
    lat1, lon1 = radians(a["latitude"]), radians(a["longitude"])
    lat2, lon2 = radians(b["latitude"]), radians(b["longitude"])

    dlat = lat2 - lat1
    dlon = lon2 - lon1

    h = (
        sin(dlat / 2) ** 2
        + cos(lat1) * cos(lat2) * sin(dlon / 2) ** 2
    )

    return 6371 * 2 * asin(sqrt(min(1, max(0, h))))


def route_distance(requests):
    return sum(
        distance_km(requests[i], requests[i + 1])
        for i in range(len(requests) - 1)
    )


def optimize_pickup_route(requests):
    if not requests:
        return {
            "pickup_sequence": [],
            "original_distance_km": 0.0,
            "optimized_distance_km": 0.0,
            "distance_reduction_percent": 0.0,
        }

    original = list(requests)
    remaining = original[1:]
    optimized = [original[0]]

    while remaining:
        current = optimized[-1]

        index = min(
            range(len(remaining)),
            key=lambda i: distance_km(current, remaining[i])
        )

        optimized.append(remaining.pop(index))

    original_distance = route_distance(original)
    optimized_distance = route_distance(optimized)

    if optimized_distance > original_distance:
        optimized = original
        optimized_distance = original_distance

    reduction = (
        (original_distance - optimized_distance)
        / original_distance * 100
        if original_distance > 0 else 0.0
    )

    return {
        "pickup_sequence": [
            str(item["request_id"])
            for item in optimized
        ],
        "original_distance_km": round(original_distance, 3),
        "optimized_distance_km": round(optimized_distance, 3),
        "distance_reduction_percent": round(reduction, 2),
    }


def get_cluster_priority(number_of_requests):
    if number_of_requests >= 8:
        return "high"
    if number_of_requests >= 4:
        return "medium"
    return "low"