import os
import re
import sqlite3
from pathlib import Path

from dotenv import load_dotenv

BASE_DIR = Path(__file__).resolve().parent
DATABASE_PATH = BASE_DIR / "database" / "totalx.db"
UPLOAD_FOLDER = BASE_DIR / "uploads"

load_dotenv(BASE_DIR / ".env")


def _int_env(name, default, minimum=1):
    try:
        value = int(os.getenv(name, str(default)))
    except ValueError:
        return default

    return value if value >= minimum else default


def _positive_float_env(name, default):
    try:
        value = float(os.getenv(name, str(default)))
    except ValueError:
        return default

    return value if value > 0 else default


def _bool_env(name, default=False):
    value = os.getenv(name, str(default)).strip().lower()
    return value in {"1", "true", "yes", "on"}


MAX_CONTENT_LENGTH = 5 * 1024 * 1024
ALLOWED_IMAGE_EXTENSIONS = {".png", ".jpg", ".jpeg", ".webp"}

PHONE_PATTERN = re.compile(r"^[6-9][0-9]{9}$")
INVALID_PHONE_MESSAGE = "Mobile number must be 10 digits and start with 6, 7, 8 or 9."
OTP_PATTERN = re.compile(r"^[0-9]{4,9}$")
COUNTRY_CODE_PATTERN = re.compile(r"^[0-9]{1,3}$")

MSG91_AUTH_KEY = os.getenv("MSG91_AUTH_KEY", "").strip()
MSG91_TEMPLATE_ID = os.getenv("MSG91_TEMPLATE_ID", "").strip()
MSG91_COUNTRY_CODE = os.getenv("MSG91_COUNTRY_CODE", "91").strip()

ENABLE_DEV_OTP = _bool_env("ENABLE_DEV_OTP", False)

CORS_ALLOWED_ORIGINS = [
    origin.strip()
    for origin in os.getenv("CORS_ALLOWED_ORIGINS", "").split(",")
    if origin.strip()
]
LOG_LEVEL = os.getenv("LOG_LEVEL", "INFO").upper()
SQLITE_TIMEOUT_SECONDS = _positive_float_env("SQLITE_TIMEOUT_SECONDS", 10)
OTP_SEND_LIMIT_PER_PHONE = _int_env("OTP_SEND_LIMIT_PER_PHONE", 5)
OTP_SEND_LIMIT_PER_IP = _int_env("OTP_SEND_LIMIT_PER_IP", 20)
OTP_VERIFY_LIMIT = _int_env("OTP_VERIFY_LIMIT", 10)
OTP_RATE_WINDOW_SECONDS = _int_env("OTP_RATE_WINDOW_SECONDS", 300)


def get_db_connection():
    connection = sqlite3.connect(
        DATABASE_PATH,
        timeout=SQLITE_TIMEOUT_SECONDS,
    )
    connection.row_factory = sqlite3.Row
    return connection
