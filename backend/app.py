import logging
import sqlite3
from pathlib import Path

from flask import Flask, jsonify, send_from_directory
from flask_cors import CORS
from werkzeug.exceptions import HTTPException, RequestEntityTooLarge
from werkzeug.utils import secure_filename

import config
from database.db import initialize_database
from routes.user_routes import user_routes

logging.basicConfig(
    level=getattr(logging, config.LOG_LEVEL, logging.INFO),
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)

app = Flask(__name__)
if config.CORS_ALLOWED_ORIGINS:
    CORS(app, origins=config.CORS_ALLOWED_ORIGINS)
else:
    CORS(app)

app.config["MAX_CONTENT_LENGTH"] = config.MAX_CONTENT_LENGTH

config.UPLOAD_FOLDER.mkdir(parents=True, exist_ok=True)
app.register_blueprint(user_routes)

initialize_database()


@app.errorhandler(RequestEntityTooLarge)
def handle_large_upload(error):
    return jsonify({
        "success": False,
        "message": "Image must be 5 MB or smaller.",
    }), 413


@app.errorhandler(Exception)
def handle_unexpected_error(error):
    if isinstance(error, HTTPException):
        return error

    app.logger.exception("Unhandled server error")
    return jsonify({
        "success": False,
        "message": "Unable to complete the request.",
    }), 500


@app.route("/", methods=["GET"])
def home():
    return jsonify({
        "success": True,
        "message": "TotalX Software API is running!",
    })


@app.route("/api/health", methods=["GET"])
def health_check():
    try:
        connection = config.get_db_connection()
        try:
            connection.execute("SELECT 1 FROM users LIMIT 1").fetchone()
        finally:
            connection.close()
    except sqlite3.Error:
        app.logger.exception("Health check database query failed")
        return jsonify({
            "success": False,
            "status": "unhealthy",
            "message": "Database is unavailable.",
        }), 503

    return jsonify({
        "success": True,
        "message": "Backend and database are working!",
        "status": "healthy",
    })


@app.route("/uploads/<path:filename>", methods=["GET"])
def uploaded_file(filename):
    safe_filename = secure_filename(Path(filename).name)
    if not safe_filename:
        return jsonify({
            "success": False,
            "message": "Invalid file name.",
        }), 400

    response = send_from_directory(config.UPLOAD_FOLDER, safe_filename)
    response.headers["Content-Disposition"] = f'inline; filename="{safe_filename}"'
    response.headers["Content-Security-Policy"] = "default-src 'none'; sandbox"
    response.headers["X-Content-Type-Options"] = "nosniff"
    return response


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000)
