"""Verify release configuration without a real database, SMS or Google token."""
import pytest
from fastapi.testclient import TestClient

from backend.app.main import app
from backend.app.auth.hosted import configuration_issues

WEB = "test.apps.googleusercontent.com"


@pytest.fixture
def configured(monkeypatch):
    for key, value in {
        "GOOGLE_WEB_CLIENT_ID": WEB,
        "AUTH_GOOGLE_CLIENT_IDS": f"another, {WEB}",
        "AUTH_OTP_SECRET": "x" * 32,
        "AUTH_SMS_PROVIDER": "msg91",
        "AUTH_SMS_MSG91_TEMPLATE_ID": "test-template",
        "AUTH_SMS_MSG91_AUTH_KEY": "test-key",
    }.items():
        monkeypatch.setenv(key, value)


def test_public_config_only_returns_allowlisted_id(configured, monkeypatch):
    client = TestClient(app)
    assert not configuration_issues()
    response = client.get("/api/config")
    assert response.json() == {"google_web_client_id": WEB}
    assert response.headers["cache-control"] == "no-store"
    monkeypatch.setenv("AUTH_GOOGLE_CLIENT_IDS", "other")
    assert client.get("/api/config").json() == {"google_web_client_id": ""}
    assert configuration_issues()


@pytest.mark.parametrize("key", [
    "AUTH_OTP_SECRET", "AUTH_SMS_PROVIDER", "AUTH_SMS_MSG91_TEMPLATE_ID",
    "AUTH_SMS_MSG91_AUTH_KEY", "AUTH_GOOGLE_CLIENT_IDS", "GOOGLE_WEB_CLIENT_ID",
])
def test_missing_configuration_stops_strict_release(configured, monkeypatch, key):
    monkeypatch.setenv(key, " ")
    monkeypatch.setenv("SCRAPWISE_ENV", "production")
    monkeypatch.setenv("SCRAPWISE_BOOKING_PAYMENT_MODE", "disabled")
    monkeypatch.setenv("MONGODB_URI", "mongodb+srv://unused.invalid/")
    monkeypatch.setenv("SCRAPWISE_REQUIRE_AUTH_CONFIG", "1")
    with pytest.raises(RuntimeError, match="Hosted sign-in configuration incomplete") as exc:
        with TestClient(app):
            pass
    assert "test-key" not in str(exc.value)


def test_https_gateway_and_disabled_local_delivery(configured, monkeypatch):
    monkeypatch.setenv("AUTH_SMS_PROVIDER", "local_file")
    assert configuration_issues()
    monkeypatch.setenv("AUTH_SMS_PROVIDER", "http")
    monkeypatch.setenv("AUTH_SMS_HTTP_TOKEN", "test-token")
    monkeypatch.setenv("AUTH_SMS_HTTP_URL", "http://example.invalid/")
    assert configuration_issues()
    monkeypatch.setenv("AUTH_SMS_HTTP_URL", "https://example.invalid/")
    assert not configuration_issues()
