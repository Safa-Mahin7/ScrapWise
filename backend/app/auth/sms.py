"""Server-side SMS delivery adapters; delivery is disabled by default.

Configure an operator-controlled SMS gateway that accepts POST JSON:
{'mobile': E164, 'code': 6 digit string, 'purpose': string}
with Authorization: Bearer <AUTH_SMS_HTTP_TOKEN>.

MSG91 uses its SMS Flow API with an operator-approved template. The locally
generated OTP is sent as the template's VAR1 value and verified by ScrapWise.
Do NOT log verification codes, include them in API responses, or use HTTP URLs.
"""
import os
import re
import logging
from subprocess import SubprocessError

import httpx
from fastapi import HTTPException

from . import local_otp

MSG91_FLOW_URL = 'https://control.msg91.com/api/v5/flow'
logger = logging.getLogger(__name__)


def require_sms_provider() -> None:
    _require_provider(os.getenv('AUTH_SMS_PROVIDER', ''))


def _require_provider(provider: str) -> None:
    if provider == local_otp.PROVIDER:
        from backend.app import database

        configured = (
            bool(database.LOCAL_OTP_CONFIGURED)
            and local_otp.enabled_for(database.MONGODB_URI, database.DATABASE_NAME)
        )
        if not configured:
            logger.error(
                'Local OTP provider is not configured for active database %r',
                database.DATABASE_NAME,
            )
            raise HTTPException(status_code=503, detail='SMS delivery provider is not configured')
        return
    if provider == 'http':
        if (not os.getenv('AUTH_SMS_HTTP_URL', '').startswith('https://')
                or not os.getenv('AUTH_SMS_HTTP_TOKEN', '').strip()):
            raise HTTPException(
                status_code=503,
                detail='SMS delivery provider is not configured',
            )
        return
    if provider == 'msg91':
        if (not os.getenv('AUTH_SMS_MSG91_AUTH_KEY', '').strip()
                or not os.getenv('AUTH_SMS_MSG91_TEMPLATE_ID', '').strip()):
            raise HTTPException(
                status_code=503,
                detail='SMS delivery provider is not configured',
            )
        return
    raise HTTPException(
        status_code=503,
        detail='SMS delivery provider is not configured',
    )


def send_verification_code(mobile: str, code: str, purpose: str) -> None:
    provider = os.getenv('AUTH_SMS_PROVIDER', '')
    _require_provider(provider)
    if provider == local_otp.PROVIDER:
        use_console = local_otp.console_output_enabled()
        if os.getenv('SCRAPWISE_ENV') == 'development':
            logger.warning(
                'AUTH DEV DIAGNOSTIC flow=otp_delivery_selected purpose=%s channel=%s',
                purpose,
                'console' if use_console else 'protected_file',
            )
        if use_console:
            try:
                local_otp.write_console_code(mobile, code, purpose)
            except (OSError, ValueError) as error:
                logger.exception(
                    'Local OTP console delivery failed: %s',
                    type(error).__name__,
                )
                raise HTTPException(status_code=503, detail='SMS delivery unavailable') from error
            if os.getenv('SCRAPWISE_ENV') == 'development':
                logger.warning(
                    'AUTH DEV DIAGNOSTIC flow=otp_delivery_completed purpose=%s channel=console',
                    purpose,
                )
            return
        try:
            local_otp.write_private_code(mobile, code, purpose)
        except (KeyError, OSError, SubprocessError) as error:
            logger.exception(
                'Local OTP delivery file failed: %s',
                type(error).__name__,
            )
            raise HTTPException(status_code=503, detail='SMS delivery unavailable') from error
        if os.getenv('SCRAPWISE_ENV') == 'development':
            logger.warning(
                'AUTH DEV DIAGNOSTIC flow=otp_delivery_completed purpose=%s channel=protected_file',
                purpose,
            )
        return
    if provider == 'msg91':
        _send_msg91_code(mobile, code)
        return

    try:
        response = httpx.post(
            os.environ['AUTH_SMS_HTTP_URL'],
            headers={'Authorization': 'Bearer ' + os.environ['AUTH_SMS_HTTP_TOKEN']},
            json={'mobile': mobile, 'code': code, 'purpose': purpose},
            timeout=8.0,
        )
        response.raise_for_status()
    except (httpx.HTTPError, OSError):
        raise HTTPException(status_code=503, detail='SMS delivery unavailable') from None


def _send_msg91_code(mobile: str, code: str) -> None:
    if re.fullmatch(r'\+91[6-9]\d{9}', mobile) is None:
        raise HTTPException(
            status_code=422,
            detail='MSG91 delivery supports valid Indian mobile numbers only',
        )

    try:
        response = httpx.post(
            MSG91_FLOW_URL,
            headers={
                'authkey': os.environ['AUTH_SMS_MSG91_AUTH_KEY'],
                'accept': 'application/json',
                'content-type': 'application/json',
            },
            json={
                'template_id': os.environ['AUTH_SMS_MSG91_TEMPLATE_ID'],
                'realTimeResponse': '1',
                'recipients': [
                    {'mobiles': mobile[1:], 'VAR1': code},
                ],
            },
            timeout=8.0,
        )
        response.raise_for_status()
        result = response.json()
    except (httpx.HTTPError, OSError, ValueError):
        raise HTTPException(
            status_code=503,
            detail='SMS delivery unavailable',
        ) from None

    if not isinstance(result, dict) or result.get('type') != 'success':
        raise HTTPException(
            status_code=503,
            detail='SMS delivery unavailable',
        )
