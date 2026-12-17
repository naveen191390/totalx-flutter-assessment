import secrets
import threading
import time

from services.auth_service import InvalidOtpError

DEV_OTP_LENGTH = 6
DEV_OTP_EXPIRY_SECONDS = 300

_stored_otps = {}
_lock = threading.Lock()


def _generate_otp():
    return f"{secrets.randbelow(10 ** DEV_OTP_LENGTH):0{DEV_OTP_LENGTH}d}"


def _store_otp(phone_number, otp):
    expires_at = time.monotonic() + DEV_OTP_EXPIRY_SECONDS
    with _lock:
        _stored_otps[phone_number] = (otp, expires_at)


def _print_development_otp(phone_number, otp):
    print(
        f"[DEV OTP] phone={phone_number} otp={otp} "
        f"expires_in={DEV_OTP_EXPIRY_SECONDS}s",
        flush=True,
    )


def send_otp(phone_number):
    otp = _generate_otp()
    _store_otp(phone_number, otp)
    _print_development_otp(phone_number, otp)
    return "dev-otp"


def verify_otp(phone_number, otp):
    with _lock:
        stored = _stored_otps.get(phone_number)
        if stored is None:
            raise InvalidOtpError()

        stored_otp, expires_at = stored
        if time.monotonic() > expires_at:
            _stored_otps.pop(phone_number, None)
            raise InvalidOtpError()

        if not secrets.compare_digest(stored_otp, otp):
            raise InvalidOtpError()

        _stored_otps.pop(phone_number, None)

    return True


def resend_otp(phone_number):
    with _lock:
        stored = _stored_otps.get(phone_number)
        if stored is not None and time.monotonic() <= stored[1]:
            otp = stored[0]
        else:
            otp = _generate_otp()

    _store_otp(phone_number, otp)
    _print_development_otp(phone_number, otp)
    return True
