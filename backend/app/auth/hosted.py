"""Hosted sign-in configuration. No outbound calls or secret values in diagnostics."""
import os

from fastapi import HTTPException

from .sms import require_sms_provider


def web_client_id() -> str:
    web = os.getenv("GOOGLE_WEB_CLIENT_ID", "").strip()
    allowed = {v.strip() for v in os.getenv("AUTH_GOOGLE_CLIENT_IDS", "").split(",")}
    return web if web in allowed else ""


def configuration_issues() -> list[str]:
    issues = []
    if not web_client_id().endswith(".apps.googleusercontent.com"):
        issues.append("check GOOGLE_WEB_CLIENT_ID and AUTH_GOOGLE_CLIENT_IDS")
    if len(os.getenv("AUTH_OTP_SECRET", "").strip()) < 32:
        issues.append("set a persistent AUTH_OTP_SECRET of at least 32 characters")
    if os.getenv("AUTH_SMS_PROVIDER") not in {"msg91", "http"}:
        issues.append("set AUTH_SMS_PROVIDER to msg91 or http")
    else:
        try:
            require_sms_provider()
        except HTTPException:
            issues.append("check SMS provider credentials and template or HTTPS gateway")
    return issues
