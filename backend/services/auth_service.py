import logging
import math
import threading
import time
from collections import defaultdict, deque

import requests

import config

logger = logging.getLogger(__name__)

MSG91_SEND_URL = "https://control.msg91.com/api/v5/otp"
MSG91_VERIFY_URL = "https://control.msg91.com/api/v5/otp/verify"
MSG91_RESEND_URL = "https://control.msg91.com/api/v5/otp/retry"

CONFIGURATION_ERROR_MESSAGE = "OTP service is not configured on the server."


class OtpConfigurationError(Exception):
    pass


class OtpProviderError(Exception):
    pass


class InvalidOtpError(Exception):
    pass


class OtpRateLimitError(Exception):
    def __init__(self, retry_after):
        self.retry_after = retry_after
        super().__init__("OTP rate limit exceeded.")


class _RateLimiter:
    def __init__(self):
        self._events = defaultdict(deque)
        self._lock = threading.Lock()

    def check_and_record(self, key, limit, window_seconds):
        now = time.monotonic()

        with self._lock:
            events = self._events[key]
            cutoff = now - window_seconds

            while events and events[0] <= cutoff:
                events.popleft()

            if len(events) >= limit:
                retry_after = max(1, math.ceil(window_seconds - (now - events[0])))
                raise OtpRateLimitError(retry_after)

            events.append(now)


otp_rate_limiter = _RateLimiter()


def is_valid_phone_number(phone_number):
    return config.PHONE_PATTERN.fullmatch(phone_number) is not None


def is_valid_otp(otp):
    return config.OTP_PATTERN.fullmatch(otp) is not None


def is_configured():
    return bool(
        config.MSG91_AUTH_KEY
        and config.MSG91_TEMPLATE_ID
        and config.COUNTRY_CODE_PATTERN.fullmatch(config.MSG91_COUNTRY_CODE)
    )


def normalize_phone_number(phone_number):
    if not is_valid_phone_number(phone_number):
        raise ValueError("Enter a valid 10-digit mobile number.")

    if not config.COUNTRY_CODE_PATTERN.fullmatch(config.MSG91_COUNTRY_CODE):
        raise OtpConfigurationError(CONFIGURATION_ERROR_MESSAGE)

    return f"{config.MSG91_COUNTRY_CODE}{phone_number}"


def check_send_rate_limit(phone_number, ip_address):
    otp_rate_limiter.check_and_record(
        f"send:phone:{phone_number}",
        config.OTP_SEND_LIMIT_PER_PHONE,
        config.OTP_RATE_WINDOW_SECONDS,
    )
    otp_rate_limiter.check_and_record(
        f"send:ip:{ip_address}",
        config.OTP_SEND_LIMIT_PER_IP,
        config.OTP_RATE_WINDOW_SECONDS,
    )


def check_verify_rate_limit(phone_number, ip_address):
    otp_rate_limiter.check_and_record(
        f"verify:{phone_number}:{ip_address}",
        config.OTP_VERIFY_LIMIT,
        config.OTP_RATE_WINDOW_SECONDS,
    )


def _ensure_configured():
    if not is_configured():
        raise OtpConfigurationError(CONFIGURATION_ERROR_MESSAGE)


def _headers():
    return {
        "authkey": config.MSG91_AUTH_KEY,
        "Content-Type": "application/json",
    }


def _log_request_exception(context, error):
    logger.error("MSG91 %s request failed: %s", context, type(error).__name__)
    raise OtpProviderError() from error


def _parse_payload(context, response):
    try:
        payload = response.json()
    except ValueError:
        logger.error(
            "MSG91 %s returned a non-JSON response: status=%s",
            context,
            response.status_code,
        )
        raise OtpProviderError()

    if not isinstance(payload, dict):
        logger.error(
            "MSG91 %s returned an unexpected payload: status=%s",
            context,
            response.status_code,
        )
        raise OtpProviderError()

    return payload


def _is_configuration_message(message):
    if not isinstance(message, str):
        return False

    normalized = message.lower()
    return any(
        token in normalized
        for token in ("authkey", "auth key", "template", "credential", "api key", "flow id")
    )


def _raise_provider_error(context, response, payload):
    logger.warning(
        "MSG91 %s failed: status=%s type=%s message=%s",
        context,
        response.status_code,
        payload.get("type"),
        payload.get("message"),
    )

    if response.status_code in (401, 403) or _is_configuration_message(
        payload.get("message")
    ):
        raise OtpConfigurationError(CONFIGURATION_ERROR_MESSAGE)

    raise OtpProviderError()


def _check_success(context, response):
    payload = _parse_payload(context, response)

    if response.status_code != 200 or payload.get("type") != "success":
        _raise_provider_error(context, response, payload)

    return payload


def _is_invalid_otp_message(message):
    if not isinstance(message, str):
        return False

    normalized = message.lower()
    return any(
        phrase in normalized
        for phrase in ("otp not matched", "invalid otp", "otp expired", "otp is expired", "otp mismatch")
    )


def _handle_verify_failure(response, payload):
    message = payload.get("message")
    logger.info(
        "MSG91 verify failed: status=%s type=%s message=%s",
        response.status_code,
        payload.get("type"),
        message,
    )

    if _is_invalid_otp_message(message):
        raise InvalidOtpError()

    _raise_provider_error("verify", response, payload)


def send_otp(phone_number):
    _ensure_configured()
    mobile = normalize_phone_number(phone_number)

    try:
        response = requests.post(
            MSG91_SEND_URL,
            params={
                "template_id": config.MSG91_TEMPLATE_ID,
                "mobile": mobile,
                "realTimeResponse": "1",
            },
            headers=_headers(),
            json={},
            timeout=10,
        )
    except requests.RequestException as error:
        _log_request_exception("send", error)

    payload = _check_success("send", response)
    return payload.get("request_id")


def verify_otp(phone_number, otp):
    if not is_valid_otp(otp):
        raise ValueError("Enter a valid 4 to 9 digit OTP.")

    _ensure_configured()
    mobile = normalize_phone_number(phone_number)

    try:
        response = requests.get(
            MSG91_VERIFY_URL,
            params={
                "mobile": mobile,
                "otp": otp,
            },
            headers=_headers(),
            timeout=10,
        )
    except requests.RequestException as error:
        _log_request_exception("verify", error)

    payload = _parse_payload("verify", response)

    if response.status_code != 200 or payload.get("type") != "success":
        _handle_verify_failure(response, payload)

    return True


def resend_otp(phone_number):
    _ensure_configured()
    mobile = normalize_phone_number(phone_number)

    try:
        response = requests.get(
            MSG91_RESEND_URL,
            params={
                "mobile": mobile,
                "authkey": config.MSG91_AUTH_KEY,
                "retrytype": "text",
            },
            timeout=10,
        )
    except requests.RequestException as error:
        _log_request_exception("resend", error)

    _check_success("resend", response)
    return True
