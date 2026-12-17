from pathlib import Path
from uuid import uuid4

from flask import Blueprint, current_app, jsonify, request
from werkzeug.utils import secure_filename

import config
from database.db import DuplicatePhoneError
from services import dev_otp_service
from services.auth_service import (
    InvalidOtpError,
    OtpConfigurationError,
    OtpProviderError,
    OtpRateLimitError,
    check_send_rate_limit,
    check_verify_rate_limit,
    is_configured,
    is_valid_otp,
    is_valid_phone_number,
    resend_otp,
    send_otp,
    verify_otp,
)
from services.user_service import add_user, get_users

user_routes = Blueprint("user_routes", __name__)


def _error(message, status_code, headers=None):
    response = jsonify({"success": False, "message": message})
    response.status_code = status_code
    if headers:
        response.headers.update(headers)
    return response


def _json_body():
    data = request.get_json(silent=True)
    return data if isinstance(data, dict) else {}


def _validate_user_fields(name, phone_number, age_text):
    if not name or not phone_number or not age_text:
        return _error("Name, phone number and age are required.", 400), None

    if not is_valid_phone_number(phone_number):
        return _error(config.INVALID_PHONE_MESSAGE, 400), None

    try:
        age = int(age_text)
        if age < 1 or age > 120:
            raise ValueError
    except ValueError:
        return _error("Enter a valid age.", 400), None

    return None, age


def _detect_image_suffix(image):
    try:
        header = image.read(16)
    except (OSError, ValueError):
        return None
    finally:
        try:
            image.seek(0)
        except (OSError, ValueError):
            pass

    if header.startswith(b"\xff\xd8\xff"):
        return ".jpg"

    if header.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png"

    if len(header) >= 12 and header[:4] == b"RIFF" and header[8:12] == b"WEBP":
        return ".webp"

    return None


def _mime_matches_suffix(image, suffix):
    mime_type = (image.mimetype or "").lower()
    if not mime_type or mime_type in ("application/octet-stream", "binary/octet-stream"):
        return True

    allowed_mime_types = {
        ".jpg": {"image/jpeg", "image/jpg"},
        ".png": {"image/png"},
        ".webp": {"image/webp"},
    }
    return mime_type in allowed_mime_types.get(suffix, set())


def _save_image(image):
    if not image or not image.filename:
        return None, None

    declared_suffix = Path(secure_filename(image.filename)).suffix.lower()
    if declared_suffix and declared_suffix not in config.ALLOWED_IMAGE_EXTENSIONS:
        return None, _error("Only PNG, JPG, JPEG and WEBP images are allowed.", 400)

    detected_suffix = _detect_image_suffix(image)
    if not detected_suffix:
        return None, _error("Uploaded file is not a valid image.", 400)

    if declared_suffix in (".jpg", ".jpeg") and detected_suffix != ".jpg":
        return None, _error("Image extension does not match the uploaded image.", 400)

    if declared_suffix and declared_suffix not in (".jpg", ".jpeg") and declared_suffix != detected_suffix:
        return None, _error("Image extension does not match the uploaded image.", 400)

    if not _mime_matches_suffix(image, detected_suffix):
        return None, _error("Image content type does not match the uploaded image.", 400)

    unique_filename = f"{uuid4().hex}{detected_suffix}"
    destination = config.UPLOAD_FOLDER / unique_filename

    try:
        image.save(destination)
    except OSError:
        _remove_image(f"/uploads/{unique_filename}")
        current_app.logger.exception("Failed to save uploaded image")
        return None, _error("Unable to save image. Please try again.", 500)

    return f"/uploads/{unique_filename}", None


def _remove_image(image_path):
    if image_path:
        (config.UPLOAD_FOLDER / Path(image_path).name).unlink(missing_ok=True)


@user_routes.route("/api/users", methods=["POST"])
def create_user():
    name = request.form.get("name", "").strip()
    phone_number = request.form.get("phone_number", "")
    age_text = request.form.get("age", "").strip()
    image = request.files.get("image")

    error, age = _validate_user_fields(name, phone_number, age_text)
    if error:
        return error

    image_path = None

    try:
        image_path, error = _save_image(image)
        if error:
            return error

        user_id = add_user(name, phone_number, age, image_path)
    except DuplicatePhoneError as error:
        _remove_image(image_path)
        return _error(str(error), 409)
    except OSError:
        _remove_image(image_path)
        current_app.logger.exception("Unable to add user")
        return _error("Unable to save image. Please try again.", 500)
    except Exception:
        _remove_image(image_path)
        current_app.logger.exception("Unable to add user")
        return _error("Unable to add user.", 500)

    return jsonify({
        "success": True,
        "message": "User added successfully.",
        "user_id": user_id,
    }), 201


@user_routes.route("/api/users", methods=["GET"])
def fetch_users():
    try:
        page = int(request.args.get("page", 1))
        limit = int(request.args.get("limit", 10))
        if page < 1 or limit < 1 or limit > 100:
            raise ValueError
    except ValueError:
        return _error("Invalid page or limit.", 400)

    search = request.args.get("search", "").strip()
    age_category = request.args.get("age_category")

    if age_category not in (None, "", "older", "younger"):
        return _error("Invalid age category.", 400)

    try:
        result = get_users(
            page=page,
            limit=limit,
            search=search,
            age_category=age_category or None,
        )
    except Exception:
        current_app.logger.exception("Unable to fetch users")
        return _error("Unable to fetch users.", 500)

    return jsonify({"success": True, **result})


def _auth_config_error():
    return _error("OTP service is not configured on the server.", 503)


def _rate_limit_error(error):
    return _error(
        "Too many OTP requests. Please try again later.",
        429,
        {"Retry-After": str(error.retry_after)},
    )


def _request_phone_number(data):
    phone_number = str(data.get("phone_number", ""))
    if not is_valid_phone_number(phone_number):
        return None, _error(config.INVALID_PHONE_MESSAGE, 400)
    return phone_number, None


def _client_ip():
    return request.remote_addr or "unknown"


def _use_dev_otp():
    return config.ENABLE_DEV_OTP


def _is_otp_configured():
    return _use_dev_otp() or is_configured()


def _send_otp(phone_number):
    if _use_dev_otp():
        return dev_otp_service.send_otp(phone_number)
    return send_otp(phone_number)


def _verify_otp(phone_number, otp):
    if _use_dev_otp():
        return dev_otp_service.verify_otp(phone_number, otp)
    return verify_otp(phone_number, otp)


def _resend_otp(phone_number):
    if _use_dev_otp():
        return dev_otp_service.resend_otp(phone_number)
    return resend_otp(phone_number)


@user_routes.route("/api/auth/send-otp", methods=["POST"])
def request_otp():
    data = _json_body()
    phone_number, error = _request_phone_number(data)
    if error:
        return error

    if not _is_otp_configured():
        return _auth_config_error()

    try:
        check_send_rate_limit(phone_number, _client_ip())
    except OtpRateLimitError as error:
        return _rate_limit_error(error)

    try:
        request_id = _send_otp(phone_number)
    except OtpConfigurationError:
        return _auth_config_error()
    except OtpProviderError:
        return _error("Unable to send OTP. Please try again.", 502)
    except ValueError as error:
        return _error(str(error), 400)

    return jsonify({
        "success": True,
        "message": "OTP sent successfully.",
        "request_id": request_id,
    })


@user_routes.route("/api/auth/verify-otp", methods=["POST"])
def confirm_otp():
    data = _json_body()
    phone_number, error = _request_phone_number(data)
    if error:
        return error

    otp = str(data.get("otp", "")).strip()
    if not is_valid_otp(otp):
        return _error("Enter a valid 4 to 9 digit OTP.", 400)

    if not _is_otp_configured():
        return _auth_config_error()

    try:
        check_verify_rate_limit(phone_number, _client_ip())
    except OtpRateLimitError as error:
        return _rate_limit_error(error)

    try:
        _verify_otp(phone_number, otp)
    except InvalidOtpError:
        return _error("Invalid or expired OTP.", 400)
    except OtpConfigurationError:
        return _auth_config_error()
    except OtpProviderError:
        return _error("Unable to verify OTP. Please try again.", 502)
    except ValueError as error:
        return _error(str(error), 400)

    return jsonify({"success": True, "message": "OTP verified successfully."})


@user_routes.route("/api/auth/resend-otp", methods=["POST"])
def repeat_otp():
    data = _json_body()
    phone_number, error = _request_phone_number(data)
    if error:
        return error

    if not _is_otp_configured():
        return _auth_config_error()

    try:
        check_send_rate_limit(phone_number, _client_ip())
    except OtpRateLimitError as error:
        return _rate_limit_error(error)

    try:
        _resend_otp(phone_number)
    except OtpConfigurationError:
        return _auth_config_error()
    except OtpProviderError:
        return _error("Unable to resend OTP. Please try again.", 502)
    except ValueError as error:
        return _error(str(error), 400)

    return jsonify({"success": True, "message": "OTP resent successfully."})
