import sqlite3

from config import get_db_connection


class DuplicatePhoneError(Exception):
    pass


def is_duplicate_phone_error(error):
    if not isinstance(error, sqlite3.IntegrityError):
        return False

    return (
        getattr(error, "sqlite_errorname", None) == "SQLITE_CONSTRAINT_UNIQUE"
        or getattr(error, "sqlite_errorcode", None) == sqlite3.SQLITE_CONSTRAINT_UNIQUE
    )


def raise_for_duplicate_phone(error):
    if is_duplicate_phone_error(error):
        raise DuplicatePhoneError("Phone number already exists.") from error


def initialize_database():
    connection = get_db_connection()
    try:
        connection.execute("""
            CREATE TABLE IF NOT EXISTS users (
                id INTEGER PRIMARY KEY AUTOINCREMENT,
                name TEXT NOT NULL,
                phone_number TEXT NOT NULL UNIQUE,
                age INTEGER NOT NULL,
                image_path TEXT,
                created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
            )
        """)
        connection.commit()
    finally:
        connection.close()
