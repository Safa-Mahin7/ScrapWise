"""Authentication APIs for the EXISTING ScrapWise FastAPI application.

No public role selection or admin registration. SMS delivery is disabled until
an actual provider is configured. API clients never choose their own roles.
"""
from datetime import datetime, timedelta, timezone
from functools import partial
import logging
import os
import re
from typing import Literal
import secrets
from threading import BoundedSemaphore
from uuid import uuid4

from google.auth.exceptions import GoogleAuthError, TransportError
from google.auth.transport import requests as google_requests
from google.oauth2 import id_token as google_id_token
from fastapi import APIRouter, Depends, HTTPException, Query, Request, Response
from fastapi.exceptions import RequestValidationError
from fastapi.responses import JSONResponse
from fastapi.routing import APIRoute
from pymongo import ASCENDING, ReturnDocument
from pymongo.errors import DuplicateKeyError, PyMongoError

from backend.app.auth import local_otp, sms
from backend.app.auth.dependencies import (
    bearer, current_user, get_auth_db, has_permissions, require_roles, session_account_is_active,
)
from backend.app.auth.schemas import (
    AdminCollectorInvitation, AdminTraderInvitation, TraderRejection,
    ChangeMobileConfirm, ChangeMobileRequest, CollectorActivation,
    GoogleHouseholdRegistration, GoogleLinkRequest, GoogleTokenRequest,
    HouseholdRegistration, InvitationOtpRequest, InviteCollector,
    LoginRequest, LoginResponse, LogoutRequest, MobileRequest, PasswordReset,
    RefreshRequest, ResendOtp, TraderApplication, UserResponse, VerifyOtp,
)
from backend.app.auth.security import (
    aware_utc, compare_digest, hash_password, now_utc, otp_digest, random_secret,
    token_digest, verify_password,
)

_VALIDATION_MESSAGES = {
    'missing': 'Field required',
    'string_type': 'Expected a string',
    'string_too_short': 'Value is too short',
    'string_too_long': 'Value is too long',
    'string_pattern_mismatch': 'Invalid format',
    'literal_error': 'Unsupported value',
    'json_invalid': 'Malformed JSON',
}
logger = logging.getLogger(__name__)


class AuthRoute(APIRoute):
    def get_route_handler(self):
        handle = super().get_route_handler()

        async def handle_auth(request: Request):
            try:
                return await handle(request)
            except RequestValidationError as error:
                # Error inputs, context, and custom messages can contain credentials.
                detail = [
                    {
                        'loc': item['loc'],
                        'msg': _VALIDATION_MESSAGES.get(item['type'], 'Invalid value'),
                        'type': item['type'],
                    }
                    for item in error.errors()
                ]
                return JSONResponse(
                    status_code=422, content={'detail': detail},
                    headers={'Cache-Control': 'no-store'},
                )

        return handle_auth


router = APIRouter(prefix='/api/auth', tags=['Authentication'], route_class=AuthRoute)
OTP_EXPIRY = timedelta(minutes=5)
OTP_COOLDOWN = timedelta(seconds=60)
OTP_ATTEMPTS = 5
OTP_RATE_WINDOW = timedelta(hours=1)
OTP_RATE_LIMITS = {
    'send': {'mobile': 5, 'ip': 30},
    'verify': {'mobile': 10, 'ip': 100},
    'reset': {'mobile': 10, 'ip': 100},
}
LOGIN_RATE_WINDOW_SECONDS = 900
LOGIN_ACCOUNT_LIMIT = 10
LOGIN_CLIENT_LIMIT = 50
PASSWORD_VERIFICATION_SLOTS = BoundedSemaphore(2)
SESSION_EXPIRY = timedelta(hours=1)
REFRESH_EXPIRY = timedelta(days=30)
RESET_EXPIRY = timedelta(minutes=10)
INVITATION_EXPIRY = timedelta(days=7)
GOOGLE_TOKEN_VERIFY_TIMEOUT_SECONDS = 5


def initialize_auth_indexes(database=None) -> None:
    """Call once at startup. Existing user records must be checked before unique indexes."""
    if database is None:
        from backend.app.database import db
        database = db
    database['users'].create_index('mobile', unique=True, name='users_unique_mobile')
    database['users'].create_index('user_id', unique=True, name='users_unique_id')
    database['users'].create_index(
        'google_sub', unique=True, sparse=True, name='users_unique_google_sub',
    )
    database['auth_sessions'].create_index('token_hash', unique=True)
    database['auth_sessions'].create_index(
        'refresh_token_hash', unique=True, sparse=True,
    )
    database['auth_sessions'].create_index('used_refresh_token_hashes')
    database['auth_sessions'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_login_attempts'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_otp_challenges'].create_index(
        [('purpose', ASCENDING), ('mobile', ASCENDING), ('subject', ASCENDING)],
        unique=True, name='otp_unique_purpose_mobile_subject',
    )
    database['auth_otp_challenges'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_reset_grants'].create_index('token_hash', unique=True)
    database['auth_reset_grants'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_mobile_changes'].create_index('user_id', unique=True)
    database['auth_mobile_changes'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_collector_invitations'].create_index('token_hash', unique=True)
    database['auth_collector_invitations'].create_index('expires_at', expireAfterSeconds=0)
    database['auth_collector_invitations'].create_index('pending_mobile', unique=True, sparse=True)
    database['users'].create_index('activation_invitation_id', unique=True, sparse=True)
    database['users'].create_index([('role', ASCENDING), ('status', ASCENDING)])
    database['users'].create_index([('invited_by_user_id', ASCENDING), ('role', ASCENDING)])


def _public_user(user: dict) -> UserResponse:
    return UserResponse(
        user_id=user['user_id'], mobile=user['mobile'], role=user['role'],
        status=user['status'], phone_verified=bool(user.get('phone_verified')),
        full_name=user.get('full_name'),
    )


def _client_ip(request: Request) -> str:
    return request.client.host if request.client else 'unknown'


def _auth_development_diagnostic(event: str, **details) -> None:
    """Emit fixed-stage metadata above the default Uvicorn/root log threshold."""
    if os.getenv('SCRAPWISE_ENV') == 'development':
        fields = ' '.join(f'{key}={value}' for key, value in details.items())
        logger.warning('AUTH DEV DIAGNOSTIC flow=%s%s', event, f' {fields}' if fields else '')


def _enforce_otp_rate_limits(
    database,
    *,
    action: str,
    mobile: str,
    client_ip: str,
) -> None:
    """Apply fixed UTC-hour limits using the existing TTL-indexed OTP collection."""
    now = now_utc()
    bucket = int(now.timestamp()) // int(OTP_RATE_WINDOW.total_seconds())
    retry_after = (bucket + 1) * int(OTP_RATE_WINDOW.total_seconds()) - int(now.timestamp())
    exceeded = False
    collection = database['auth_otp_challenges']

    for scope, value in (('mobile', mobile), ('ip', client_ip or 'unknown')):
        purpose = f'__rate_{action}_{scope}'
        query = {
            'purpose': purpose,
            'mobile': otp_digest(purpose, value, str(bucket)),
            'subject': str(bucket),
        }
        update = {
            '$inc': {'count': 1},
            '$setOnInsert': {
                'record_type': 'rate_limit',
                'created_at': now,
                'expires_at': now + timedelta(seconds=retry_after + 60),
            },
        }
        try:
            record = collection.find_one_and_update(
                query,
                update,
                upsert=True,
                return_document=ReturnDocument.AFTER,
            )
        except DuplicateKeyError:
            record = collection.find_one_and_update(
                query,
                {'$inc': {'count': 1}},
                return_document=ReturnDocument.AFTER,
            )
        if record is None:
            logger.error('OTP rate limit reservation returned no document (action=%s, scope=%s)', action, scope)
            raise HTTPException(
                status_code=503,
                detail='OTP rate limiting is temporarily unavailable',
            )
        exceeded = exceeded or record['count'] > OTP_RATE_LIMITS[action][scope]

    if exceeded:
        raise HTTPException(
            status_code=429,
            detail='Too many OTP requests. Please try again later',
            headers={'Retry-After': str(retry_after)},
        )


def _create_pending_user(database, *, mobile: str, name: str, password: str,
                         role: str, extra: dict):
    if database['users'].find_one({'mobile': mobile}):
        raise HTTPException(status_code=409, detail='Mobile number already registered')
    now = now_utc()
    user = {
        'user_id': str(uuid4()), 'mobile': mobile, 'full_name': name.strip(),
        'password_hash': hash_password(password), 'role': role,
        'status': 'pending_phone', 'phone_verified': False,
        'created_at': now, 'updated_at': now, **extra,
    }
    try:
        database['users'].insert_one(user)
    except DuplicateKeyError as exc:
        raise HTTPException(status_code=409, detail='Mobile number already registered') from exc
    return user


def _google_client_ids() -> list[str]:
    client_ids = [
        value.strip()
        for value in os.getenv('AUTH_GOOGLE_CLIENT_IDS', '').split(',')
        if value.strip()
    ]
    if not client_ids:
        raise HTTPException(status_code=503, detail='Google sign-in is not configured')
    return client_ids


def _verify_google_id_token(token: str) -> dict:
    try:
        claims = google_id_token.verify_oauth2_token(
            token,
            partial(
                google_requests.Request(),
                timeout=GOOGLE_TOKEN_VERIFY_TIMEOUT_SECONDS,
            ),
            audience=_google_client_ids(),
        )
    except TransportError as exc:
        raise HTTPException(
            status_code=503,
            detail='Google identity verification is temporarily unavailable',
        ) from exc
    except (GoogleAuthError, ValueError) as exc:
        raise HTTPException(status_code=401, detail='Invalid Google identity token') from exc

    subject = claims.get('sub') if isinstance(claims, dict) else None
    if not isinstance(subject, str) or not subject:
        raise HTTPException(status_code=401, detail='Invalid Google identity token')
    return claims


def _issue_otp(database, mobile: str, purpose: str, *, subject: str = ''):
    """Persist a digest, deliver, and roll back the challenge on provider failure."""
    sms.require_sms_provider()
    _auth_development_diagnostic('otp_provider_guard_passed', purpose=purpose)
    now = now_utc()
    code = f'{secrets.randbelow(1_000_000):06d}'
    _auth_development_diagnostic('otp_generated', purpose=purpose)
    digest = otp_digest(purpose, mobile, code, subject)
    challenge_id = str(uuid4())
    challenge = {
        'challenge_id': challenge_id, 'mobile': mobile,
        'purpose': purpose, 'subject': subject,
        'code_hash': digest, 'attempts': 0,
        'created_at': now, 'expires_at': now + OTP_EXPIRY,
    }
    try:
        reserved = database['auth_otp_challenges'].find_one_and_update(
            {
                'mobile': mobile,
                'purpose': purpose,
                'subject': subject,
                'created_at': {'$lte': now - OTP_COOLDOWN},
            },
            {'$set': challenge},
            upsert=True,
            return_document=ReturnDocument.AFTER,
        )
    except DuplicateKeyError as exc:
        raise HTTPException(
            status_code=429,
            detail='Please wait before requesting another code',
            headers={'Retry-After': str(int(OTP_COOLDOWN.total_seconds()))},
        ) from exc
    if reserved is None:
        logger.error('OTP challenge reservation returned no document (purpose=%s)', purpose)
        raise HTTPException(
            status_code=503,
            detail='OTP challenge could not be reserved',
        )
    _auth_development_diagnostic('otp_challenge_persisted', purpose=purpose)
    try:
        sms.send_verification_code(mobile, code, purpose)
    except HTTPException:
        database['auth_otp_challenges'].delete_one({'challenge_id': challenge_id})
        raise
    _auth_development_diagnostic('otp_delivery_returned', purpose=purpose)


def _consume_otp(database, mobile: str, purpose: str, code: str, *, subject: str = ''):
    now = now_utc()
    challenge = database['auth_otp_challenges'].find_one_and_update(
        {
            'mobile': mobile, 'purpose': purpose, 'subject': subject,
            'expires_at': {'$gt': now}, 'attempts': {'$lt': OTP_ATTEMPTS},
        },
        {'$inc': {'attempts': 1}},
        return_document=ReturnDocument.BEFORE,
    )
    if not challenge:
        raise HTTPException(status_code=400, detail='Invalid or expired verification code')
    digest = otp_digest(purpose, mobile, code, subject)
    if not compare_digest(digest, challenge['code_hash']):
        raise HTTPException(status_code=400, detail='Invalid or expired verification code')
    consumed = database['auth_otp_challenges'].delete_one({'challenge_id': challenge['challenge_id']})
    if consumed.deleted_count != 1:
        raise HTTPException(status_code=409, detail='Verification code already used')


def _make_session(database, user: dict) -> LoginResponse:
    access_token = random_secret()
    refresh_token = random_secret()
    now = now_utc()
    database['auth_sessions'].insert_one({
        'session_id': str(uuid4()), 'user_id': user['user_id'],
        'auth_version': user.get('auth_version', 0),
        'token_hash': token_digest(access_token),
        'access_expires_at': now + SESSION_EXPIRY,
        'refresh_token_hash': token_digest(refresh_token),
        'used_refresh_token_hashes': [],
        'created_at': now,
        'expires_at': now + REFRESH_EXPIRY,
        'revoked': False,
    })
    return LoginResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        expires_in=int(SESSION_EXPIRY.total_seconds()),
        refresh_expires_in=int(REFRESH_EXPIRY.total_seconds()),
        user=_public_user(user),
    )


@router.post('/register/household', status_code=202)
def register_household(payload: HouseholdRegistration, request: Request,
                       database=Depends(get_auth_db)):
    sms.require_sms_provider()  # Fail before creating an unusable account.
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    user = _create_pending_user(
        database, mobile=payload.mobile, name=payload.full_name,
        password=payload.password, role='household',
        extra={'locality_id': payload.locality_id.strip()},
    )
    try:
        _issue_otp(database, user['mobile'], 'registration')
    except Exception:
        database['users'].delete_one({'user_id': user['user_id'], 'status': 'pending_phone'})
        raise
    return {'message': 'Verification code request accepted', 'status': 'pending_phone'}


@router.post('/google/register', status_code=202)
def register_google_household(
    payload: GoogleHouseholdRegistration,
    request: Request,
    database=Depends(get_auth_db),
):
    claims = _verify_google_id_token(payload.id_token)
    subject = claims['sub']
    if database['users'].find_one({'google_sub': subject}):
        raise HTTPException(status_code=409, detail='Google identity already registered')
    if database['users'].find_one({'mobile': payload.mobile}):
        raise HTTPException(status_code=409, detail='Mobile number already registered')

    sms.require_sms_provider()
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    now = now_utc()
    user = {
        'user_id': str(uuid4()),
        'mobile': payload.mobile,
        'full_name': payload.full_name.strip(),
        'role': 'household',
        'status': 'pending_phone',
        'phone_verified': False,
        'locality_id': payload.locality_id.strip(),
        'google_sub': subject,
        'created_at': now,
        'updated_at': now,
    }
    try:
        database['users'].insert_one(user)
    except DuplicateKeyError as exc:
        raise HTTPException(
            status_code=409,
            detail='Google identity or mobile number already registered',
        ) from exc

    try:
        _issue_otp(database, user['mobile'], 'registration')
    except Exception:
        database['users'].delete_one({
            'user_id': user['user_id'],
            'status': 'pending_phone',
        })
        raise
    return {'message': 'Verification code request accepted', 'status': 'pending_phone'}


@router.post('/trader/apply', status_code=202)
def apply_trader(payload: TraderApplication, request: Request,
                 database=Depends(get_auth_db)):
    sms.require_sms_provider()
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    user = _create_pending_user(
        database, mobile=payload.mobile, name=payload.full_name,
        password=payload.password, role='trader', extra={
            'business_name': payload.business_name.strip(),
            'business_address': payload.business_address.strip(),
        },
    )
    try:
        _issue_otp(database, user['mobile'], 'registration')
    except Exception:
        database['users'].delete_one({'user_id': user['user_id'], 'status': 'pending_phone'})
        raise
    return {'message': 'Verification code request accepted', 'status': 'pending_phone'}


@router.post('/otp/resend', status_code=202)
def resend_otp(payload: ResendOtp, request: Request, database=Depends(get_auth_db)):
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    user = database['users'].find_one({'mobile': payload.mobile, 'status': 'pending_phone'})
    if user:
        _issue_otp(database, payload.mobile, 'registration')
    return {'message': 'If eligible, the verification code request was accepted'}


@router.post('/otp/verify')
def verify_otp(payload: VerifyOtp, request: Request, database=Depends(get_auth_db)):
    _enforce_otp_rate_limits(
        database, action='verify', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    if payload.purpose == 'registration':
        user = database['users'].find_one({'mobile': payload.mobile, 'status': 'pending_phone'})
        if not user:
            raise HTTPException(status_code=400, detail='Account is not awaiting verification')
        _consume_otp(database, payload.mobile, 'registration', payload.code)
        next_status = 'pending_approval' if user['role'] == 'trader' else 'active'
        activation_changes = {'phone_verified': True, 'status': next_status, 'updated_at': now_utc()}
        if user['role'] == 'household' and next_status == 'active':
            now = now_utc()
            welcome = database['reward_campaigns'].find_one({'campaign_key': 'welcome_reward'})
            rollout_start = welcome.get('starts_at') if welcome else None
            eligible = False
            if isinstance(rollout_start, datetime):
                if rollout_start.tzinfo is None:
                    rollout_start = rollout_start.replace(tzinfo=timezone.utc)
                eligible = now >= rollout_start
            activation_changes.update({
                'welcome_reward_rollout_eligible': eligible,
                'welcome_reward_activation_checked_at': now,
                'updated_at': now,
            })
        result = database['users'].update_one({'user_id': user['user_id'], 'status': 'pending_phone'}, {
            '$set': activation_changes,
        })
        if not result.matched_count:
            raise HTTPException(status_code=409, detail='Account status changed during verification')
        return {'message': 'Mobile verified', 'account_status': next_status}
    user = database['users'].find_one({
        'mobile': payload.mobile, 'phone_verified': True,
    })
    if not user or not user.get('password_hash'):
        raise HTTPException(status_code=400, detail='Invalid verification request')
    _consume_otp(database, payload.mobile, 'password_reset', payload.code)
    token = random_secret()
    now = now_utc()
    database['auth_reset_grants'].insert_one({
        'user_id': user['user_id'], 'mobile': user['mobile'],
        'token_hash': token_digest(token),
        'created_at': now, 'expires_at': now + RESET_EXPIRY,
    })
    return {'reset_token': token, 'expires_in': 600}


def _increment_rate_counter(collection, key: dict, expires_at: datetime) -> dict | None:
    increment = {'$inc': {'count': 1}}
    try:
        return collection.find_one_and_update(
            key,
            {**increment, '$setOnInsert': {'expires_at': expires_at}},
            upsert=True,
            return_document=ReturnDocument.AFTER,
        )
    except DuplicateKeyError:
        return collection.find_one_and_update(
            key, increment, return_document=ReturnDocument.AFTER,
        )


def _enforce_login_rate_limits(database, request: Request, mobile: str) -> None:
    now = now_utc()
    bucket, elapsed = divmod(int(now.timestamp()), LOGIN_RATE_WINDOW_SECONDS)
    retry_after = LOGIN_RATE_WINDOW_SECONDS - elapsed
    expires_at = now + timedelta(seconds=retry_after + 60)
    client_ip = request.client.host if request.client else 'unknown'
    collection = database['auth_login_attempts']

    # Check the client first so a blocked client cannot create account counters.
    for scope, value, limit in (
        ('client', client_ip, LOGIN_CLIENT_LIMIT),
        ('account', mobile, LOGIN_ACCOUNT_LIMIT),
    ):
        key = {'_id': token_digest(f'login|{scope}|{bucket}|{value}')}
        try:
            record = _increment_rate_counter(collection, key, expires_at)
        except PyMongoError:
            record = None
        if record is None:
            raise HTTPException(
                status_code=503, detail='Login temporarily unavailable',
                headers={'Retry-After': '1'},
            )
        if record['count'] > limit:
            raise HTTPException(
                status_code=429, detail='Too many login attempts. Please try again later',
                headers={'Retry-After': str(retry_after)},
            )


@router.post('/login', response_model=LoginResponse)
def login(payload: LoginRequest, request: Request, response: Response,
          database=Depends(get_auth_db)):
    _enforce_login_rate_limits(database, request, payload.mobile)
    user = database['users'].find_one({'mobile': payload.mobile})
    if not PASSWORD_VERIFICATION_SLOTS.acquire(blocking=False):
        raise HTTPException(
            status_code=429, detail='Login is busy. Please try again shortly',
            headers={'Retry-After': '1'},
        )
    try:
        # The verifier performs dummy work for missing accounts and hashes.
        verified = verify_password(payload.password, user.get('password_hash') if user else None)
    finally:
        PASSWORD_VERIFICATION_SLOTS.release()
    if not verified:
        raise HTTPException(status_code=401, detail='Invalid mobile number or password')
    if not user or user.get('status') != 'active' or not user.get('phone_verified'):
        raise HTTPException(status_code=403, detail='Account is not eligible to sign in')
    response.headers['Cache-Control'] = 'no-store'
    return _make_session(database, user)


@router.post('/google/login', response_model=LoginResponse)
def login_with_google(
    payload: GoogleTokenRequest,
    response: Response,
    database=Depends(get_auth_db),
):
    claims = _verify_google_id_token(payload.id_token)
    user = database['users'].find_one({'google_sub': claims['sub']})
    if not user:
        raise HTTPException(status_code=404, detail='Google identity is not linked')
    if user.get('status') != 'active' or not user.get('phone_verified'):
        raise HTTPException(status_code=403, detail='Account is not active or verified')
    response.headers['Cache-Control'] = 'no-store'
    return _make_session(database, user)


@router.post('/refresh', response_model=LoginResponse)
def refresh_session(payload: RefreshRequest, database=Depends(get_auth_db)):
    now = now_utc()
    old_digest = token_digest(payload.refresh_token)
    access_token = random_secret()
    refresh_token = random_secret()
    session = database['auth_sessions'].find_one_and_update(
        {
            'refresh_token_hash': old_digest,
            'expires_at': {'$gt': now},
            'revoked': False,
        },
        {
            '$set': {
                'token_hash': token_digest(access_token),
                'access_expires_at': now + SESSION_EXPIRY,
                'refresh_token_hash': token_digest(refresh_token),
                'rotated_at': now,
            },
            '$push': {'used_refresh_token_hashes': old_digest},
        },
        return_document=ReturnDocument.AFTER,
    )
    if session is None:
        reused = database['auth_sessions'].find_one({
            'used_refresh_token_hashes': old_digest,
            'expires_at': {'$gt': now},
            'revoked': False,
        })
        if reused:
            database['auth_sessions'].update_one(
                {'session_id': reused['session_id'], 'revoked': False},
                {'$set': {'revoked': True}},
            )
        raise HTTPException(status_code=401, detail='Invalid or expired refresh token')

    user = database['users'].find_one({'user_id': session['user_id']})
    if not session_account_is_active(session, user):
        database['auth_sessions'].update_one(
            {'session_id': session['session_id']},
            {'$set': {'revoked': True}},
        )
        raise HTTPException(status_code=401, detail='Invalid or expired refresh token')

    return LoginResponse(
        access_token=access_token,
        refresh_token=refresh_token,
        expires_in=int(SESSION_EXPIRY.total_seconds()),
        refresh_expires_in=max(
            0, int((aware_utc(session['expires_at']) - now).total_seconds()),
        ),
        user=_public_user(user),
    )


@router.post('/google/link')
def link_google_identity(
    payload: GoogleLinkRequest,
    database=Depends(get_auth_db),
    user=Depends(current_user),
):
    if user.get('status') != 'active' or not user.get('phone_verified'):
        raise HTTPException(status_code=403, detail='Account is not active or verified')
    if not verify_password(payload.password, user.get('password_hash')):
        raise HTTPException(status_code=401, detail='Reauthentication failed')

    subject = _verify_google_id_token(payload.id_token)['sub']
    linked_user = database['users'].find_one({'google_sub': subject})
    if linked_user and linked_user['user_id'] != user['user_id']:
        raise HTTPException(status_code=409, detail='Google identity is already linked')
    if user.get('google_sub'):
        if user['google_sub'] == subject:
            return {'message': 'Google identity already linked'}
        raise HTTPException(status_code=409, detail='Another Google identity is already linked')

    try:
        result = database['users'].update_one(
            {
                'user_id': user['user_id'],
                'status': 'active',
                'phone_verified': True,
                'google_sub': {'$exists': False},
            },
            {'$set': {'google_sub': subject, 'updated_at': now_utc()}},
        )
    except DuplicateKeyError as exc:
        raise HTTPException(status_code=409, detail='Google identity is already linked') from exc

    if not result.matched_count:
        latest = database['users'].find_one({'user_id': user['user_id']})
        if latest and latest.get('google_sub') == subject:
            return {'message': 'Google identity already linked'}
        raise HTTPException(status_code=409, detail='Account changed; sign in again')
    return {'message': 'Google identity linked'}


@router.get('/me', response_model=UserResponse)
def me(user=Depends(current_user)):
    return _public_user(user)


@router.post('/logout')
def logout(
    payload: LogoutRequest | None = None,
    credentials=Depends(bearer),
    database=Depends(get_auth_db),
):
    session_filters = []
    if credentials and credentials.scheme.lower() == 'bearer':
        session_filters.append({
            'token_hash': token_digest(credentials.credentials),
        })
    if payload and payload.refresh_token:
        refresh_digest = token_digest(payload.refresh_token)
        session_filters.append({
            '$or': [
                {'refresh_token_hash': refresh_digest},
                {'used_refresh_token_hashes': refresh_digest},
            ],
        })
    if session_filters:
        database['auth_sessions'].update_many(
            {'$or': session_filters, 'revoked': False},
            {'$set': {'revoked': True}},
        )
    return {'message': 'Signed out'}


@router.post('/password/forgot', status_code=202)
def forgot_password(payload: MobileRequest, request: Request,
                    database=Depends(get_auth_db)):
    _auth_development_diagnostic(
        'forgot_password_received',
        auth_source=__file__,
        local_console_enabled=local_otp.console_output_enabled(),
        database_name=getattr(database, 'name', 'test_double'),
    )
    sms.require_sms_provider()
    _auth_development_diagnostic('forgot_password_provider_guard_passed')
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    _auth_development_diagnostic('forgot_password_rate_limit_passed')

    # MobileRequest has already normalized the supplied number to E.164.
    user = database['users'].find_one({'mobile': payload.mobile})
    phone_verified = bool(user and user.get('phone_verified') is True)
    password_configured = bool(user and user.get('password_hash'))
    eligible = bool(user and phone_verified and password_configured)
    _auth_development_diagnostic(
        'forgot_password_account_lookup',
        collection='users',
        normalized_e164=True,
        account_found=bool(user),
        phone_verified=phone_verified,
        password_configured=password_configured,
        eligible=eligible,
    )
    if not eligible:
        reason = (
            'account_not_found' if user is None else
            'phone_not_verified' if not phone_verified else
            'password_not_configured'
        )
        _auth_development_diagnostic('forgot_password_otp_skipped', reason=reason)
        return {'message': 'If the account exists, recovery instructions will be sent'}

    _auth_development_diagnostic('forgot_password_otp_issue_started')
    _issue_otp(database, payload.mobile, 'password_reset')
    _auth_development_diagnostic('forgot_password_otp_issue_completed')
    return {'message': 'If the account exists, recovery instructions will be sent'}


@router.post('/password/reset')
def reset_password(
    payload: PasswordReset,
    request: Request,
    database=Depends(get_auth_db),
):
    _enforce_otp_rate_limits(
        database, action='reset', mobile=payload.mobile,
        client_ip=_client_ip(request),
    )
    grant = database['auth_reset_grants'].find_one_and_delete({
        'token_hash': token_digest(payload.reset_token),
        'mobile': payload.mobile,
        'expires_at': {'$gt': now_utc()},
    })
    if not grant:
        raise HTTPException(status_code=400, detail='Invalid or expired reset token')
    result = database['users'].update_one({
        'user_id': grant['user_id'],
        'mobile': grant['mobile'],
        'phone_verified': True,
        'password_hash': {'$exists': True},
    }, {
        '$set': {'password_hash': hash_password(payload.new_password), 'updated_at': now_utc()},
        '$inc': {'auth_version': 1},
    })
    if not result.matched_count:
        raise HTTPException(status_code=400, detail='Invalid or expired reset token')
    # Invalidate every other outstanding password-reset grant for this account.
    database['auth_reset_grants'].delete_many({'user_id': grant['user_id']})
    database['auth_sessions'].update_many({'user_id': grant['user_id']}, {'$set': {'revoked': True}})
    return {'message': 'Password changed. Sign in again'}


def _eligible_trader(database, trader_id):
    trader = database['users'].find_one({
        'user_id': trader_id, 'role': 'trader', 'status': 'active',
        'phone_verified': True,
    })
    if not trader:
        raise HTTPException(status_code=409, detail='Select an active, verified Trader')
    return trader


def _managed_invitation(database, payload, response, actor, role, *, trader_id=None, approved_service=None):
    if database['users'].find_one({'mobile': payload.mobile}):
        raise HTTPException(status_code=409, detail='Mobile number already registered')
    invites = database['auth_collector_invitations']
    now = now_utc()
    invites.update_many(
        {'pending_mobile': payload.mobile, 'valid_until': {'$lte': now}},
        {'$unset': {'pending_mobile': ''}},
    )
    if invites.find_one({
        'mobile': payload.mobile, 'activated_at': {'$exists': False},
        '$or': [{'valid_until': {'$gt': now}}, {'expires_at': {'$gt': now}}],
    }):
        raise HTTPException(status_code=409, detail='A pending invitation already exists')
    token = random_secret()
    invitation_id = str(uuid4())
    invite = {
        'invitation_id': invitation_id, 'token_hash': token_digest(token),
        'mobile': payload.mobile, 'pending_mobile': payload.mobile,
        'full_name': payload.full_name.strip(), 'role': role,
        'initiated_by_user_id': actor['user_id'],
        'created_at': now, 'valid_until': now + INVITATION_EXPIRY,
    }
    if trader_id is not None:
        invite['invited_by_user_id'] = trader_id
    if role == 'trader':
        invite.update(business_name=payload.business_name.strip(),
                      business_address=payload.business_address.strip(),
                      approved_service=approved_service)
    try:
        invites.insert_one(invite)
    except DuplicateKeyError as exc:
        raise HTTPException(status_code=409, detail='A pending invitation already exists') from exc
    response.headers['Cache-Control'] = 'no-store'
    return {'invitation_id': invitation_id, 'invitation_token': token,
            'expires_in': int(INVITATION_EXPIRY.total_seconds()),
            'delivery_status': 'manual_delivery_required',
            'note': 'Deliver this one-time invitation through a trusted channel'}


def _account_admin(admin=Depends(require_roles('admin'))):
    if not has_permissions(admin, 'accounts:manage'):
        raise HTTPException(status_code=403, detail='Insufficient permissions')
    return admin


@router.post('/collector/invitations', status_code=201)
def invite_collector(payload: InviteCollector, response: Response, database=Depends(get_auth_db),
                     trader=Depends(require_roles('trader'))):
    return _managed_invitation(database, payload, response, trader, 'collector',
                               trader_id=trader['user_id'])


@router.post('/admin/collector/invitations', status_code=201)
def admin_invite_collector(payload: AdminCollectorInvitation, response: Response,
                           database=Depends(get_auth_db), admin=Depends(_account_admin)):
    trader = _eligible_trader(database, payload.trader_id)
    return _managed_invitation(database, payload, response, admin, 'collector',
                               trader_id=trader['user_id'])


@router.post('/admin/trader/invitations', status_code=201)
def admin_invite_trader(payload: AdminTraderInvitation, response: Response,
                        database=Depends(get_auth_db), admin=Depends(_account_admin)):
    from .platform import _service_fields

    approved_service = _service_fields(database, payload)
    return _managed_invitation(database, payload, response, admin, 'trader',
                               approved_service=approved_service)


def _validate_invitation(database, mobile, token, role):
    now = now_utc()
    invite = database['auth_collector_invitations'].find_one({
        'mobile': mobile, 'token_hash': token_digest(token),
        'activated_at': {'$exists': False},
        '$or': [{'valid_until': {'$gt': now}}, {'expires_at': {'$gt': now}}],
    })
    if (
        not invite or invite.get('role', 'collector') != role
        or database['users'].find_one({'activation_invitation_id': invite['invitation_id']})
    ):
        raise HTTPException(status_code=400, detail='Invalid or expired invitation')
    if role == 'collector':
        _eligible_trader(database, invite['invited_by_user_id'])
    if database['users'].find_one({'mobile': mobile}):
        raise HTTPException(status_code=409, detail='Mobile number already registered')
    return invite


def _invitation_otp(payload, request, database, role):
    sms.require_sms_provider()
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    invite = _validate_invitation(database, payload.mobile, payload.invitation_token, role)
    _issue_otp(database, payload.mobile, f'{role}_activate', subject=invite['token_hash'])
    return {'message': 'Verification code request accepted'}


def _activate_invitation(payload, request, database, role):
    _enforce_otp_rate_limits(
        database, action='verify', mobile=payload.mobile, client_ip=_client_ip(request),
    )
    invite = _validate_invitation(database, payload.mobile, payload.invitation_token, role)
    _consume_otp(database, payload.mobile, f'{role}_activate', payload.code,
                 subject=invite['token_hash'])
    now = now_utc()
    extra = {
        'status': 'active', 'phone_verified': True,
        'activation_invitation_id': invite['invitation_id'],
    }
    if role == 'collector':
        extra['invited_by_user_id'] = invite['invited_by_user_id']
    else:
        extra.update(business_name=invite['business_name'],
                     business_address=invite['business_address'],
                     approved_by_user_id=invite['initiated_by_user_id'], approved_at=now)
        coverage = invite.get('approved_service')
        if coverage and coverage.get('service_localities') and coverage.get('supported_materials'):
            extra.update(service_localities=coverage['service_localities'],
                         supported_materials=coverage['supported_materials'],
                         service_profile_verified=True)
    user = _create_pending_user(
        database, mobile=payload.mobile, name=invite['full_name'],
        password=payload.password, role=role, extra=extra,
    )
    database['auth_collector_invitations'].update_one(
        {'invitation_id': invite['invitation_id']},
        {'$set': {'activated_at': now, 'activated_user_id': user['user_id']},
         '$unset': {'pending_mobile': '', 'expires_at': ''}},
    )
    return {'message': f'{role.title()} account activated'}


@router.post('/collector/activate/request-otp', status_code=202)
def collector_activation_otp(payload: InvitationOtpRequest, request: Request,
                             database=Depends(get_auth_db)):
    return _invitation_otp(payload, request, database, 'collector')


@router.post('/collector/activate', status_code=201)
def activate_collector(payload: CollectorActivation, request: Request, database=Depends(get_auth_db)):
    return _activate_invitation(payload, request, database, 'collector')


@router.post('/trader/activate/request-otp', status_code=202)
def trader_activation_otp(payload: InvitationOtpRequest, request: Request,
                          database=Depends(get_auth_db)):
    return _invitation_otp(payload, request, database, 'trader')


@router.post('/trader/activate', status_code=201)
def activate_trader(payload: CollectorActivation, request: Request, database=Depends(get_auth_db)):
    return _activate_invitation(payload, request, database, 'trader')


@router.post('/mobile/change/request', status_code=202)
def request_mobile_change(payload: ChangeMobileRequest, request: Request,
                          database=Depends(get_auth_db),
                          user=Depends(current_user)):
    sms.require_sms_provider()
    _enforce_otp_rate_limits(
        database, action='send', mobile=payload.new_mobile, client_ip=_client_ip(request),
    )
    if payload.current_password is not None:
        if not user.get('password_hash') or not verify_password(
            payload.current_password, user.get('password_hash'),
        ):
            raise HTTPException(status_code=401, detail='Reauthentication failed')
    else:
        if not payload.google_id_token:
            raise HTTPException(status_code=401, detail='Reauthentication failed')
        claims = _verify_google_id_token(payload.google_id_token)
        issued_at = claims.get('iat')
        now_seconds = int(now_utc().timestamp())
        if (claims.get('sub') != user.get('google_sub')
                or not isinstance(issued_at, (int, float))
                or issued_at > now_seconds + 60
                or now_seconds - issued_at > 300):
            raise HTTPException(status_code=401, detail='Reauthentication failed')

    if payload.new_mobile == user['mobile'] or database['users'].find_one({
        'mobile': payload.new_mobile,
    }):
        raise HTTPException(status_code=409, detail='Mobile number already registered')

    now = now_utc()
    pending = database['auth_mobile_changes'].find_one({
        'user_id': user['user_id'], 'expires_at': {'$gt': now},
    })
    if pending and pending['new_mobile'] != payload.new_mobile:
        raise HTTPException(status_code=409, detail='A mobile change is already pending')
    if pending is None:
        change_id = str(uuid4())
        change = {
            'change_id': change_id,
            'user_id': user['user_id'],
            'old_mobile': user['mobile'],
            'new_mobile': payload.new_mobile,
            'created_at': now,
            'expires_at': now + OTP_EXPIRY,
        }
        try:
            pending = database['auth_mobile_changes'].find_one_and_update(
                {
                    'user_id': user['user_id'],
                    'expires_at': {'$lte': now},
                },
                {'$set': change},
                upsert=True,
                return_document=ReturnDocument.AFTER,
            )
        except DuplicateKeyError:
            pending = database['auth_mobile_changes'].find_one({
                'user_id': user['user_id'], 'expires_at': {'$gt': now},
            })
            if not pending or pending['new_mobile'] != payload.new_mobile:
                raise HTTPException(
                    status_code=409,
                    detail='A mobile change is already pending',
                ) from None
    if pending is None:
        raise HTTPException(status_code=503, detail='Mobile change could not be reserved')
    _issue_otp(
        database, payload.new_mobile, 'mobile_change',
        subject=pending['change_id'],
    )
    return {'message': 'Verification code request accepted for the new mobile number'}


@router.post('/mobile/change/resend', status_code=202)
def resend_mobile_change(request: Request, database=Depends(get_auth_db),
                         user=Depends(current_user)):
    pending = database['auth_mobile_changes'].find_one({
        'user_id': user['user_id'], 'expires_at': {'$gt': now_utc()},
    })
    if not pending:
        raise HTTPException(status_code=400, detail='No active mobile change')
    _enforce_otp_rate_limits(
        database, action='send', mobile=pending['new_mobile'],
        client_ip=_client_ip(request),
    )
    _issue_otp(
        database, pending['new_mobile'], 'mobile_change',
        subject=pending['change_id'],
    )
    return {'message': 'Verification code request accepted'}


@router.post('/mobile/change/confirm')
def confirm_mobile_change(payload: ChangeMobileConfirm, request: Request,
                          database=Depends(get_auth_db),
                          user=Depends(current_user)):
    _enforce_otp_rate_limits(
        database, action='verify', mobile=payload.new_mobile, client_ip=_client_ip(request),
    )
    pending = database['auth_mobile_changes'].find_one({
        'user_id': user['user_id'],
        'new_mobile': payload.new_mobile,
        'expires_at': {'$gt': now_utc()},
    })
    if not pending:
        raise HTTPException(status_code=400, detail='Invalid or expired verification code')
    _consume_otp(
        database, payload.new_mobile, 'mobile_change', payload.code,
        subject=pending['change_id'],
    )
    try:
        result = database['users'].update_one({
            'user_id': user['user_id'],
            'mobile': pending['old_mobile'],
            'status': 'active',
            'phone_verified': True,
        }, {'$set': {
            'mobile': payload.new_mobile,
            'updated_at': now_utc(),
        }, '$inc': {'auth_version': 1}})
    except DuplicateKeyError as exc:
        database['auth_mobile_changes'].delete_one({
            'change_id': pending['change_id'],
        })
        raise HTTPException(status_code=409, detail='Mobile number already registered') from exc
    if not result.matched_count:
        database['auth_mobile_changes'].delete_one({
            'change_id': pending['change_id'],
        })
        raise HTTPException(status_code=409, detail='Account status changed')
    database['auth_mobile_changes'].delete_one({
        'change_id': pending['change_id'],
    })
    database['auth_sessions'].update_many({'user_id': user['user_id']}, {'$set': {'revoked': True}})
    return {'message': 'Mobile number updated. Sign in again'}


@router.post('/admin/traders/{user_id}/approve')
def approve_trader(user_id: str, database=Depends(get_auth_db),
                   admin=Depends(_account_admin)):
    result = database['users'].update_one({
        'user_id': user_id, 'role': 'trader', 'status': 'pending_approval',
        'phone_verified': True,
    }, {'$set': {'status': 'active', 'approved_by_user_id': admin['user_id'],
                'approved_at': now_utc(), 'updated_at': now_utc()}})
    if not result.matched_count:
        raise HTTPException(status_code=409, detail='Trader not eligible for approval')
    return {'message': 'Trader approved'}


@router.post('/admin/traders/{user_id}/reject')
def reject_trader(user_id: str, payload: TraderRejection | None = None, database=Depends(get_auth_db),
                  admin=Depends(_account_admin)):
    result = database['users'].update_one({
        'user_id': user_id, 'role': 'trader', 'status': 'pending_approval',
    }, {'$set': {'status': 'rejected', 'reviewed_by_user_id': admin['user_id'],
                'rejection_reason': payload.reason.strip() if payload else None,
                'updated_at': now_utc()}})
    if not result.matched_count:
        raise HTTPException(status_code=409, detail='Trader not eligible for rejection')
    return {'message': 'Trader application rejected'}

def _admin_page(collection, filters, fields, offset, limit):
    projection = {field: 1 for field in fields}
    projection['_id'] = 0
    rows = list(collection.find(filters, projection).sort('_id', -1).skip(offset).limit(limit + 1))
    return {'items': rows[:limit], 'has_more': len(rows) > limit}


@router.get('/admin/overview')
def admin_overview(database=Depends(get_auth_db), admin=Depends(_account_admin)):
    users = database['users']
    counts = {
        'households': users.count_documents({'role': 'household'}),
        'traders': users.count_documents({'role': 'trader', 'status': 'active', 'phone_verified': True}),
        'collectors': users.count_documents({'role': 'collector', 'status': 'active', 'phone_verified': True}),
        'applications': users.count_documents({'role': 'trader', 'status': 'pending_approval'}),
        'transactions': database['collection_transactions'].count_documents({
            'transaction_status': 'awaiting_household_confirmation',
        }),
    }
    if has_permissions(admin, 'pickups:read_all'):
        pending = {'status': 'pending', 'collection_transaction_id': {'$exists': False}}
        counts['pickups'] = database['pickup_requests'].count_documents({
            **pending, 'assigned_collector_id': None,
        })
        counts['assigned_pickups'] = database['pickup_requests'].count_documents({
            **pending, 'assigned_collector_id': {'$type': 'string', '$ne': ''},
        })
    for state in ('confirmed', 'disputed'):
        counts[state] = database['collection_transactions'].count_documents({
            'transaction_status': state,
        })
    counts['recent_activity'] = list(
        database['admin_audit_logs']
        .find({}, {'_id': 0, 'action': 1, 'target_id': 1, 'created_at': 1})
        .sort('created_at', -1).limit(8)
    )
    return counts


@router.get('/admin/users')
def admin_users(
    role: Literal['household', 'collector', 'trader', 'admin'] | None = None,
    status: Literal['pending_phone', 'pending_approval', 'active', 'suspended', 'rejected'] | None = None,
    trader_id: str | None = Query(None, max_length=128),
    search: str = Query('', max_length=100),
    offset: int = Query(0, ge=0),
    limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db), admin=Depends(_account_admin),
):
    filters = {}
    if role:
        filters['role'] = role
    if status:
        filters['status'] = status
    if trader_id:
        filters.update(role='collector', invited_by_user_id=trader_id)
    if search.strip():
        pattern = re.compile(re.escape(search.strip()), re.IGNORECASE)
        filters['$or'] = [{'full_name': pattern}, {'mobile': pattern}]
    page = _admin_page(database['users'], filters, (
        'user_id', 'full_name', 'mobile', 'role', 'status', 'created_at', 'phone_verified',
        'business_name', 'business_address', 'rejection_reason', 'invited_by_user_id',
        'service_localities', 'supported_materials', 'service_profile_verified', 'activated_at',
    ), offset, limit)
    _add_team_names(database, page['items'])
    return page


def _add_team_names(database, items):
    ids = list({row['invited_by_user_id'] for row in items if row.get('invited_by_user_id')})
    if not ids:
        return
    traders = {
        row['user_id']: row.get('full_name')
        for row in database['users'].find(
            {'user_id': {'$in': ids}, 'role': 'trader'},
            {'_id': 0, 'user_id': 1, 'full_name': 1},
        )
    }
    for item in items:
        if item.get('invited_by_user_id') in traders:
            item['trader_name'] = traders[item['invited_by_user_id']]


@router.get('/admin/invitations')
def admin_invitations(
    offset: int = Query(0, ge=0), limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db), admin=Depends(_account_admin),
):
    page = _admin_page(database['auth_collector_invitations'], {}, (
        'invitation_id', 'full_name', 'mobile', 'role', 'created_at', 'valid_until',
        'expires_at', 'activated_at', 'invited_by_user_id', 'initiated_by_user_id',
    ), offset, limit)
    _add_team_names(database, page['items'])
    for item in page['items']:
        item.setdefault('role', 'collector')
        expiry = item.get('valid_until', item.get('expires_at'))
        item['status'] = (
            'activated' if item.get('activated_at') or database['users'].find_one({
                'activation_invitation_id': item['invitation_id'],
            }) else 'pending' if expiry and aware_utc(expiry) > now_utc() else 'expired'
        )
    return page


@router.get('/admin/pickups')
def admin_pickups(
    offset: int = Query(0, ge=0), limit: int = Query(25, ge=1, le=100),
    database=Depends(get_auth_db), admin=Depends(require_roles('admin')),
):
    if not has_permissions(admin, 'pickups:read_all'):
        raise HTTPException(status_code=403, detail='Insufficient permissions')
    return _admin_page(database['pickup_requests'], {}, (
        'request_id', 'locality_id', 'materials', 'preferred_date', 'status',
        'assigned_collector_id', 'assigned_by_user_id', 'assigned_at',
    ), offset, limit)

@router.get('/admin/capabilities')
def admin_capabilities(admin=Depends(require_roles('admin'))):
    return {
        'accounts': has_permissions(admin, 'accounts:manage'),
        'pickups': has_permissions(admin, 'pickups:read_all'),
        'prices': has_permissions(admin, 'prices:manage'),
        'clusters': has_permissions(admin, 'pickups:cluster'),
        'reports': has_permissions(admin, 'transactions:read_all'),
        'revenue': has_permissions(admin, 'revenue:read_all'),
        'revenueManage': has_permissions(admin, 'revenue:manage'),
        'rewards': has_permissions(admin, 'rewards:read_all'),
        'rewardsManage': has_permissions(admin, 'rewards:manage'),
    }
