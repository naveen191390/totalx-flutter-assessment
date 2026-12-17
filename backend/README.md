# TotalX Software Backend

Small Flask API backed by SQLite. User images are stored in `backend/uploads` and served from `/uploads/<filename>`.

## Setup

```bash
cd backend
python -m venv venv
venv\Scripts\activate
pip install -r requirements.txt
copy .env.example .env
```

Fill `.env` with your real MSG91 credentials:

```env
MSG91_AUTH_KEY=your_auth_key
MSG91_TEMPLATE_ID=your_otp_template_id
MSG91_COUNTRY_CODE=91
```

Real MSG91 SMS delivery requires a valid approved DLT configuration for your MSG91 account: the entity, sender ID, and OTP template must be registered and approved as required by your account/carrier rules. Valid credentials and a template ID alone do not guarantee delivery; unapproved or mismatched DLT configuration can cause MSG91 send/verify failures.

Optional settings:

```env
ENABLE_DEV_OTP=false
CORS_ALLOWED_ORIGINS=http://localhost:5173,https://example.com
LOG_LEVEL=INFO
SQLITE_TIMEOUT_SECONDS=10
OTP_SEND_LIMIT_PER_PHONE=5
OTP_SEND_LIMIT_PER_IP=20
OTP_VERIFY_LIMIT=10
OTP_RATE_WINDOW_SECONDS=300
```

CORS allows all origins unless `CORS_ALLOWED_ORIGINS` is set. Do not commit `.env`. In normal mode, OTP APIs return `503` until MSG91 credentials are configured.

OTP rate limits are in-memory, per running process, and reset when the server restarts.

### Development-only OTP mode

Set `ENABLE_DEV_OTP=true` in `backend/.env` only for local development:

```env
ENABLE_DEV_OTP=true
```

In this explicit mode, the Flask backend generates a 6-digit OTP and prints it only in the backend development terminal. The OTP is never returned by the API and is not sent by SMS. Verification and resend still use the existing `/api/auth/verify-otp` and `/api/auth/resend-otp` endpoints.

This mode is controlled only by `ENABLE_DEV_OTP`; it is never enabled automatically when MSG91 fails. Keep `ENABLE_DEV_OTP=false` (or unset) in production so MSG91 remains the OTP provider. Generated development OTPs are stored in memory and reset when the server restarts.

## Run

```bash
python app.py
```

The server listens on `http://localhost:5000`.

## APIs

### `GET /`
Returns a simple running-status response.

### `GET /api/health`
Checks that the Flask app and SQLite database are reachable.

### `POST /api/users`
Creates a user as `multipart/form-data`.

- `name` (required, text)
- `phone_number` (required, exactly 10 ASCII digits starting with 6, 7, 8 or 9)
- `age` (required, 1-120)
- `image` (optional, PNG/JPG/JPEG/WEBP content and extension, max 5 MB)

Example:

```bash
curl -X POST http://localhost:5000/api/users \
  -F "name=Rahul" \
  -F "phone_number=9876543210" \
  -F "age=25" \
  -F "image=@photo.jpg"
```

Duplicate phone numbers return `409`. Invalid uploads return `400`; oversized uploads return `413`; unexpected server errors are logged and return a generic `500`.

### `GET /api/users`
Lists users with optional search, age filtering and pagination.

Query parameters:

- `page` (default `1`)
- `limit` (default `10`, maximum `100`)
- `search` (optional; matches name or phone number; `%` and `_` are treated literally)
- `age_category` (optional: `older` for age `> 60`, `younger` for age `< 60`)

Example:

```bash
curl "http://localhost:5000/api/users?page=1&limit=10&search=rahul&age_category=younger"
```

Search, age filtering and pagination are applied together.

### `GET /uploads/<filename>`
Serves an uploaded image with `nosniff` and content-security headers.

### `POST /api/auth/send-otp`
Sends an OTP through MSG91, unless `ENABLE_DEV_OTP=true` is explicitly set for local development.

```json
{"phone_number": "9876543210"}
```

The backend adds the configured country code before calling MSG91. In development-only OTP mode, the OTP is generated locally and printed in the backend terminal instead.

### `POST /api/auth/verify-otp`
Verifies the OTP with MSG91, or against the locally generated OTP when development-only OTP mode is explicitly enabled.

```json
{"phone_number": "9876543210", "otp": "1234"}
```

### `POST /api/auth/resend-otp`
Resends the same OTP through MSG91, or prints the active development OTP again in the backend terminal when development-only OTP mode is explicitly enabled.

```json
{"phone_number": "9876543210"}
```

OTP request and verification attempts are rate limited with generic `429` responses. MSG91 failures are logged server-side and returned as generic `502`/`503` responses; raw provider messages are never returned to clients.
