import hashlib
import json
import os
import unittest
from datetime import datetime, timedelta, timezone
from types import SimpleNamespace
from unittest.mock import patch

from backend.app.auth.demo_google import (
    demo_role, identity_from_verified_claims, user_from_demo_identity, identity_from_demo_code,
    demo_request_allowed,
)


class DemoDatabase:
    name = "scrapwise_cloud_demo"
    existing_user = None

    def __getitem__(self, name):
        assert name == "users"
        return self

    def find_one(self, query):
        return self.existing_user


class DemoAuthTests(unittest.TestCase):
    def setUp(self):
        self.database = DemoDatabase()
        self.env = {
            "SCRAPWISE_ENV": "production",
            "SCRAPWISE_BOOKING_PAYMENT_MODE": "disabled",
            "AUTH_SMS_PROVIDER": "",
            "DATABASE_NAME": "scrapwise_cloud_demo",
            "SCRAPWISE_DEMO_GOOGLE_ROLES": '{"test-admin@gmail.com":"admin","test-household@gmail.com":"household","test-trader@gmail.com":"trader","test-collector@gmail.com":"collector"}',
            "SCRAPWISE_DEMO_GOOGLE_UNTIL": (datetime.now(timezone.utc)+timedelta(hours=12)).isoformat(),
        }
        self.guard = patch.dict(os.environ, self.env, clear=True)
        self.guard.start()
        self.addCleanup(self.guard.stop)

    def test_four_roles_and_no_phone_verification(self):
        for role in ("admin", "household", "trader", "collector"):
            identity = identity_from_verified_claims(self.database, {
                "email": f"test-{role}@gmail.com", "sub": f"subject-{role}",
                "email_verified": True,
            })
            user = user_from_demo_identity(self.database, identity)
            self.assertEqual(user["role"], role)
            self.assertFalse(user["phone_verified"])
            self.assertEqual(user["mobile"], "")
            self.assertTrue(user["demo_google"])
            self.assertNotIn("accounts:manage", user["permissions"])

    def test_claims_must_be_verified_and_allowlisted(self):
        for email, verified in (("unknown@gmail.com", True), ("test-admin@gmail.com", False), ("test-admin@gmail.com", "true")):
            self.assertIsNone(identity_from_verified_claims(self.database, {
                "email": email, "sub": "subject", "email_verified": verified,
            }))
        self.assertIsNone(identity_from_verified_claims(self.database, {
            "email": "test-admin@gmail.com", "email_verified": True,
        }))

    def test_fail_closed_on_wrong_database_sms_expiry_or_real_users(self):
        email = "test-admin@gmail.com"
        for overrides in (
            {"DATABASE_NAME": "other"},
            {"SCRAPWISE_BOOKING_PAYMENT_MODE": "manual"},
            {"AUTH_SMS_PROVIDER": "msg91"},
            {"SCRAPWISE_DEMO_GOOGLE_UNTIL": "2020-01-01T00:00:00+00:00"},
            {"SCRAPWISE_DEMO_GOOGLE_ROLES": "invalid"},
            {"SCRAPWISE_DEMO_GOOGLE_UNTIL": (datetime.now(timezone.utc)+timedelta(days=2)).isoformat()},
        ):
            with patch.dict(os.environ, overrides):
                self.assertIsNone(demo_role(self.database, email))
        self.database.existing_user = {"user_id": "real"}
        self.assertIsNone(demo_role(self.database, email))

    def test_demo_password_and_revocation(self):
        code = "random-example-only"
        env = {"SCRAPWISE_DEMO_CODES": json.dumps({"+919000000001": {"email": "test-admin@gmail.com", "hash": hashlib.sha256(code.encode()).hexdigest()}})}
        with patch.dict(os.environ, env):
            identity = identity_from_demo_code(self.database, "+919000000001", code)
            self.assertEqual(user_from_demo_identity(self.database, identity)["role"], "admin")
            self.assertIsNone(identity_from_demo_code(self.database, "+919000000001", "wrong"))
        self.assertIsNone(user_from_demo_identity(self.database, identity))

    def test_no_mutations_or_private_reads(self):
        def permitted(role, method, path):
            return demo_request_allowed({"role": role}, SimpleNamespace(method=method, url=SimpleNamespace(path=path)))
        self.assertTrue(permitted("admin", "GET", "/api/platform/admin/overview"))
        self.assertFalse(permitted("admin", "GET", "/api/auth/admin/users"))
        self.assertFalse(permitted("admin", "POST", "/api/platform/admin/users/example/suspend"))
        self.assertFalse(permitted("trader", "POST", "/api/pickups/cluster"))
        self.assertTrue(permitted("admin", "POST", "/api/prices/publish-batch"))
        self.assertFalse(permitted("trader", "POST", "/api/prices/publish-batch"))
        self.assertTrue(permitted("household", "POST", "/api/e-waste/assessments"))
        self.assertFalse(permitted("admin", "POST", "/api/e-waste/assessments"))
        self.assertTrue(permitted("household", "GET", "/api/e-waste/questionnaire/smartphone"))
        self.assertFalse(permitted("household", "GET", "/api/future-route"))


if __name__ == "__main__":
    unittest.main()
