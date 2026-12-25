"""Provision the first admin via an interactive local test operator session."""
import getpass
import os
import sys
import warnings

from fastapi import HTTPException
from pymongo.errors import PyMongoError

from backend.app.auth.local_otp import DATABASE_NAME, enabled_for
from backend.app.auth.schemas import normalize_mobile
from backend.app.auth.security import hash_password, now_utc

PERMISSIONS = [
    'accounts:manage',
    'pickups:read_all',
    'revenue:read_all',
    'revenue:manage',
    'rewards:read_all',
    'rewards:manage',
    'rewards:redeem',
]
BOOTSTRAP_ID = 'local-bootstrap-admin'


def verify_local_database(database):
    if database.name != DATABASE_NAME:
        raise ValueError('Incorrect database')
    hello = database.client.admin.command('hello')
    if (
        hello.get('setName') != 'scrapwiseTestRs'
        or hello.get('me') != '127.0.0.1:27028'
        or not hello.get('isWritablePrimary')
    ):
        raise ValueError('Expected the authorized local replica-set primary')


def provision(database, name, mobile, password, operator, read_code):
    verify_local_database(database)
    name = name.strip()
    mobile = normalize_mobile(mobile)
    if not 2 <= len(name) <= 120 or not 16 <= len(password) <= 128:
        raise ValueError('Enter a valid name and a 16-128 character password')
    if not (any(c.isalpha() for c in password) and any(c.isdigit() for c in password)
            and any(not c.isalnum() and not c.isspace() for c in password)):
        raise ValueError('Use letters, numbers and a symbol in the password')
    users = database['users']
    if users.find_one({'$or': [{'mobile': mobile}, {'role': 'admin'}]}):
        raise ValueError('An admin or the requested account already exists')
    # Reuse the authentication challenge and unique indexes on the verified database.
    from backend.app.routers.auth import _consume_otp, _issue_otp, initialize_auth_indexes

    initialize_auth_indexes(database)
    _issue_otp(database, mobile, 'admin_bootstrap')
    _consume_otp(database, mobile, 'admin_bootstrap', read_code())
    now = now_utc()
    users.insert_one({
        'user_id': BOOTSTRAP_ID, 'full_name': name, 'mobile': mobile,
        'password_hash': hash_password(password), 'role': 'admin',
        'permissions': PERMISSIONS.copy(), 'status': 'active',
        'phone_verified': True, 'created_at': now, 'updated_at': now,
        'provisioning_audit': {
            'method': 'confirmed_local_operator', 'operator': operator,
            'authorized_at': now, 'mobile_verified_at': now,
        },
    })


def main():
    if len(sys.argv) != 1 or not sys.stdin.isatty() or not sys.stderr.isatty():
        sys.exit('Run interactively without arguments.')
    if not enabled_for(os.getenv('MONGODB_URI', ''), os.getenv('DATABASE_NAME', '')):
        sys.exit('Explicit isolated development and local OTP settings are required.')
    try:
        from backend.app.database import db

        verify_local_database(db)
        name = input('Admin full name: ')
        mobile = normalize_mobile(input('Operator-verified Admin mobile: '))
        if input(f'Type CREATE LOCAL ADMIN to authorize {mobile}: ') != 'CREATE LOCAL ADMIN':
            sys.exit('Provisioning cancelled.')
        with warnings.catch_warnings():
            warnings.simplefilter('error', getpass.GetPassWarning)
            password = getpass.getpass('Admin password: ')
            if password != getpass.getpass('Repeat password: '):
                sys.exit('Passwords differ.')
            provision(
                db, name, mobile, password, getpass.getuser(),
                lambda: getpass.getpass('Mobile verification code: ').strip(),
            )
    except (HTTPException, PyMongoError, ValueError, getpass.GetPassWarning, EOFError, KeyboardInterrupt):
        sys.exit('Provisioning refused or failed. Check the target, inputs and account conflicts.')
    print('Local Admin provisioned. Use universal sign-in.')


if __name__ == '__main__':
    main()
