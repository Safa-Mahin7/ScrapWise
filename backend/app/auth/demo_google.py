"""Temporary Google-only demonstration sessions, not database user accounts."""
import hashlib
import hmac
import json
import os
from datetime import datetime, timezone
from uuid import NAMESPACE_URL, uuid5

ROLES = {"household", "collector", "trader", "admin"}
ADMIN_READ_PERMISSIONS = [
    "pickups:read_all", "transactions:read_all",
    "pickups:cluster", "prices:manage",
]

def demo_role(database, email):
    """Fail closed outside the explicitly isolated, empty-user demo database."""
    if (
        os.getenv("SCRAPWISE_ENV") != "production"
        or os.getenv("SCRAPWISE_BOOKING_PAYMENT_MODE") != "disabled"
        or os.getenv("AUTH_SMS_PROVIDER")
        or os.getenv("DATABASE_NAME") != "scrapwise_cloud_demo"
        or getattr(database, "name", None) != "scrapwise_cloud_demo"
    ):
        return None
    if not isinstance(email, str) or not email.endswith("@gmail.com"):
        return None
    try:
        roles = json.loads(os.getenv("SCRAPWISE_DEMO_GOOGLE_ROLES", "{}"))
        expires = datetime.fromisoformat(os.getenv("SCRAPWISE_DEMO_GOOGLE_UNTIL", ""))
        remaining = (expires - datetime.now(timezone.utc)).total_seconds()
        if not isinstance(roles, dict) or not 0 < remaining <= 86400:
            return None
        role = roles.get(email)
    except (TypeError, ValueError, AttributeError):
        return None
    if not isinstance(role, str) or role not in ROLES:
        return None
    if database["users"].find_one({}) is not None:
        return None
    return role


def identity_from_verified_claims(database, claims):
    """Only call after Google signature, audience, issuer and expiry verification."""
    email = claims.get("email")
    subject = claims.get("sub")
    if claims.get("email_verified") is not True or not isinstance(subject, str) or not subject:
        return None
    role = demo_role(database, email)
    if not role:
        return None
    return {"email": email, "subject": subject, "role": role}


def demo_code_entry(mobile):
    try:
        entries = json.loads(os.getenv("SCRAPWISE_DEMO_CODES", "{}"))
        entry = entries.get(mobile)
        if isinstance(entry, dict) and isinstance(entry.get("hash"), str) and len(entry["hash"]) == 64:
            return entry
    except (TypeError, ValueError, AttributeError):
        pass
    return None


def identity_from_demo_code(database, mobile, password):
    entry = demo_code_entry(mobile)
    if not entry:
        return None
    email = entry.get("email")
    role = demo_role(database, email)
    digest = hashlib.sha256(password.encode()).hexdigest()
    if not role or not hmac.compare_digest(digest, entry["hash"]):
        return None
    return {"email": email, "subject": "code:" + digest, "role": role, "mobile": mobile}


def user_from_demo_identity(database, identity):
    if not isinstance(identity, dict):
        return None
    email, role, subject = identity.get("email"), identity.get("role"), identity.get("subject")
    if not isinstance(subject, str) or not subject or not isinstance(role, str) or role != demo_role(database, email) or role not in ROLES:
        return None
    if subject.startswith("code:"):
        entry = demo_code_entry(identity.get("mobile"))
        if not entry or entry.get("email") != email or not hmac.compare_digest(subject[5:], entry["hash"]):
            return None
    return {
        "user_id": str(uuid5(NAMESPACE_URL, "scrapwise-demo:" + email)),
        "mobile": "", "role": role, "status": "active", "phone_verified": False,
        "full_name": "Demo " + role.title(), "demo_google": True,
        "permissions": ADMIN_READ_PERMISSIONS.copy() if role == "admin" else [],
    }


def demo_request_allowed(user, request):
    if request is None:
        return False
    method, path = request.method, request.url.path
    if method in {"GET", "HEAD"}:
        # Deliberately permit only reviewed routes. Never expose user lists,
        # raw audit logs, payments, account management or future GET endpoints.
        safe = {
            "/api/auth/me", "/api/auth/admin/capabilities", "/api/auth/admin/overview",
            "/api/platform/admin/overview", "/api/platform/admin/reports", "/api/platform/admin/pickups", "/api/platform/admin/inventory",
            "/api/platform/intelligence/evaluation", "/api/platform/intelligence/quality",
            "/api/platform/intelligence/clusters",
            "/api/platform/trader/profile", "/api/platform/trader/opportunities",
            "/api/platform/trader/collectors", "/api/platform/trader/workspace",
            "/api/platform/trader/analytics", "/api/platform/trader/inventory",
            "/api/platform/collector/pickups", "/api/platform/collector/history",
            "/api/platform/materials", "/api/platform/localities",
            "/api/platform/ewaste/partners",
            "/api/pickups/my", "/api/pickups/fees", "/api/pickups/heatmap",
            "/api/pickups/localities/ballari", "/api/prices/published",
            "/api/prices/history", "/api/prices/my-reports", "/api/transactions/my",
            "/api/transactions/confirmed-weekly",
        }
        return path in safe or (
            user.get("role") == "household"
            and path.startswith("/api/e-waste/questionnaire/")
        )
    # Only the expressly isolated demo database allows indicative scrap price publishing.
    if user.get("role") == "admin" and method == "POST" and path in {
        "/api/prices/publish", "/api/prices/publish-batch",
    }:
        return True
    # These two existing endpoints perform inference only; they do not persist assessments.
    return user.get("role") == "household" and method == "POST" and path in {
        "/api/e-waste/assessments", "/api/e-waste/recommendations",
    }
