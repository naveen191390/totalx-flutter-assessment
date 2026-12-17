import sqlite3

import config
from database.db import raise_for_duplicate_phone


def get_db_connection():
    return config.get_db_connection()


def add_user(name, phone_number, age, image_path=None):
    connection = get_db_connection()

    try:
        cursor = connection.execute(
            """
            INSERT INTO users (name, phone_number, age, image_path)
            VALUES (?, ?, ?, ?)
            """,
            (name, phone_number, age, image_path),
        )
        connection.commit()
        return cursor.lastrowid
    except sqlite3.Error as error:
        connection.rollback()
        raise_for_duplicate_phone(error)
        raise
    finally:
        connection.close()


def get_users(page=1, limit=10, search="", age_category=None):
    connection = get_db_connection()

    try:
        offset = (page - 1) * limit

        conditions = []
        params = []

        if search:
            escaped_search = (
                search.replace("\\", "\\\\")
                .replace("%", "\\%")
                .replace("_", "\\_")
            )
            like_value = f"%{escaped_search}%"
            conditions.append(
                "(name LIKE ? ESCAPE '\\' OR phone_number LIKE ? ESCAPE '\\')"
            )
            params.extend([like_value, like_value])

        if age_category == "older":
            conditions.append("age > 60")
        elif age_category == "younger":
            conditions.append("age < 60")

        where_clause = ""
        if conditions:
            where_clause = " WHERE " + " AND ".join(conditions)

        total = connection.execute(
            "SELECT COUNT(*) FROM users" + where_clause, params
        ).fetchone()[0]

        users = connection.execute(
            "SELECT * FROM users"
            + where_clause
            + " ORDER BY id DESC LIMIT ? OFFSET ?",
            params + [limit, offset],
        ).fetchall()

        has_more = offset + len(users) < total

        return {
            "users": [dict(user) for user in users],
            "total": total,
            "page": page,
            "limit": limit,
            "has_more": has_more,
            "next_page": page + 1 if has_more else None,
        }
    finally:
        connection.close()
