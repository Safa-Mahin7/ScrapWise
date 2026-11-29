import os
from pathlib import Path

from dotenv import load_dotenv
from pymongo import MongoClient
from pymongo.errors import PyMongoError

from backend.app.auth import local_otp


# Load environment variables from ScrapWise root folder
PROJECT_ROOT = Path(__file__).resolve().parents[2]
_local_otp_requested = os.getenv('AUTH_SMS_PROVIDER') == local_otp.PROVIDER
if _local_otp_requested and not local_otp.enabled_for(
    os.getenv('MONGODB_URI', ''), os.getenv('DATABASE_NAME', ''),
):
    raise RuntimeError('Local OTP delivery requires explicit Windows development database settings')

load_dotenv(PROJECT_ROOT / ".env")

MONGODB_URI = os.getenv(
    "MONGODB_URI",
    "mongodb://localhost:27017"
)

DATABASE_NAME = os.getenv(
    "DATABASE_NAME",
    "scrapwise"
)

LOCAL_OTP_CONFIGURED = _local_otp_requested and local_otp.enabled_for(MONGODB_URI, DATABASE_NAME)
if os.getenv('AUTH_SMS_PROVIDER') == local_otp.PROVIDER and not LOCAL_OTP_CONFIGURED:
    raise RuntimeError('Local OTP delivery cannot be configured through the project .env')

# Create MongoDB client
client = MongoClient(
    MONGODB_URI,
    serverSelectionTimeoutMS=5000
)

# Select database and collection
db = client[DATABASE_NAME]

collection_transactions = db["collection_transactions"]


def check_database_connection():

    try:
        client.admin.command("ping")
        print("MongoDB connected successfully!")
        print(f"Database: {DATABASE_NAME}")

        return True

    except PyMongoError as error:
        print("MongoDB connection failed!")
        print(f"Reason: {error}")

        return False


def get_collection_transactions():
    return collection_transactions
