# StopMate

**Tagline:** *Sleep. Relax. We'll wake you.*

StopMate helps bus, metro, and train commuters rest on their journey without missing their stop. Select a destination, start tracking, and StopMate monitors GPS progress in an Android foreground service to deliver wake-up alerts at approximately 10 minutes, 5 minutes, and 2 minutes before arrival, plus a multi-fix verified arrival alert.

Built first for commuters in **Hyderabad, Telangana, India**, with modular support for any city covered by OpenStreetMap.

---

## Project Structure

```
StopMate/
├── backend/                  # Python FastAPI + SQLAlchemy + SQLite REST API
│   ├── app/
│   │   ├── config.py         # Environment config & production secret guard
│   │   ├── database.py       # Modular SQLAlchemy engine (SQLite -> PostgreSQL/PostGIS ready)
│   │   ├── models.py         # User, RevokedToken, PasswordResetToken, SavedDestination, Journey
│   │   ├── schemas.py        # Pydantic v2 validated request/response models
│   │   ├── security.py       # Argon2id password hashing + PyJWT HS256 + SHA-256 reset tokens
│   │   ├── rate_limit.py     # Sliding-window rate limiter for auth endpoints
│   │   ├── dependencies.py   # Bearer token validation & revocation checks
│   │   ├── routers/          # auth, destinations, journeys
│   │   └── main.py           # FastAPI app, CORS, security headers
│   ├── scripts/
│   │   └── issue_reset_token.py  # Local CLI tool to issue a single-use password reset token
│   ├── tests/                # Pytest suite (auth, destinations, journeys, security)
│   └── requirements.txt
├── mobile/                   # Flutter Android application (Material 3 / material_ui)
│   ├── android/              # AndroidManifest permissions, foreground service, network security config
│   ├── lib/
│   │   ├── core/             # AppConfig, theme, geo math, validators, formatters
│   │   ├── models/           # User, SavedDestination, PlaceResult, RouteInfo, Journey, Preferences
│   │   ├── services/         # ApiClient, SecureStorage, LocalStorage, Geocoding, Routing, GPS, Notifications, EtaAlertEngine
│   │   ├── repositories/     # AuthRepository, DestinationRepository, JourneyRepository
│   │   ├── providers/        # ChangeNotifier state management
│   │   ├── widgets/          # Logo, MapView, StatusBanner, DestinationTile, EmptyStateView
│   │   └── screens/          # Auth, Home, Search, Map Picker, Active Journey, Saved, History, Profile, Settings
│   └── test/                 # Flutter unit and widget tests
├── .env.example              # Safe placeholder environment variables
└── .gitignore
```

---

## Running Locally (₹0 Budget Setup)

### 1. Start the Backend (FastAPI + SQLite)

```bash
cd ~/Developer/StopMate/backend
python3 -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
uvicorn app.main:app --host 0.0.0.0 --port 8000
```

The API will be available at `http://localhost:8000` (and `http://10.0.2.2:8000` from the Android emulator).

To run backend tests:

```bash
cd ~/Developer/StopMate/backend
.venv/bin/pytest -v
```

### 2. Run the Flutter Android App

```bash
cd ~/Developer/StopMate/mobile
flutter pub get
flutter run
```

To point the mobile app at a different backend URL (e.g., a physical device on your LAN or a deployed HTTPS server):

```bash
flutter run --dart-define=STOPMATE_API_URL=http://<your-lan-ip>:8000
```

To run Flutter static analysis and tests:

```bash
cd ~/Developer/StopMate/mobile
flutter analyze
flutter test
```

### 3. Password Reset in Local ₹0 Mode

Because no paid email/SMTP provider is configured, automated password-reset emails are not sent (and the UI never claims an email was sent). To issue a single-use reset token locally for a registered user:

```bash
cd ~/Developer/StopMate/backend
.venv/bin/python scripts/issue_reset_token.py user@example.com
```

Paste the printed token into **Forgot password? → I have a server-issued reset token** inside the app.

---

## Free Data Sources & Usage Limits

StopMate uses zero paid APIs or keys:

1. **OpenStreetMap Standard Tiles** (`tile.openstreetmap.org`): Free volunteer-run tile servers. Usage must remain reasonable with an identifying `User-Agent` (`com.stopmate.stopmate`). High-volume commercial traffic requires self-hosting tiles or a dedicated provider.
2. **Nominatim Geocoding** (`nominatim.openstreetmap.org`): Enforces a strict maximum of **1 request/second** and an identifying `User-Agent`. StopMate debounces search input and enforces client-side request pacing. Free public availability is not guaranteed for heavy production volume.
3. **OSRM Public Demo Server** (`router.project-osrm.org`): Best-effort public routing API without SLA. When OSRM is unavailable, StopMate falls back honestly to straight-line geodesic distance and clearly labels the estimate as an approximation.

---

## Honest Limitations & Android Background Behavior

- **No Live Transit Feeds:** OpenStreetMap and OSRM do not provide live TSRTC bus positions, Hyderabad Metro train schedules, or live traffic feeds. Remaining time is calculated from observed GPS travel speed combined with road distance where available. When speed confidence is low (e.g., stationary or weak GPS), StopMate switches to distance-based proximity alerts and informs the user.
- **Android OEM Battery Restrictions:** StopMate runs an Android Foreground Service (`foregroundServiceType="location"`) with a persistent notification while a journey is active. However, aggressive OEM power managers (Xiaomi/MIUI, Oppo/ColorOS, Vivo, Realme, OnePlus, Samsung) may still throttle background GPS when the screen is off unless battery optimization is disabled for StopMate in Android App Settings.
- **Cleartext Localhost Only:** `network_security_config.xml` restricts HTTP cleartext traffic strictly to `10.0.2.2`, `127.0.0.1`, and `localhost`. Deployed production servers must use HTTPS.

---

## Deployment (Docker, Free-Tier Cloud, & Signed Android APK)

### 1. Backend Container / Render / Koyeb

The repository includes [backend/Dockerfile](backend/Dockerfile) and [render.yaml](render.yaml) (Blueprint for Render free web service + PostgreSQL), with `psycopg[binary]` and automatic `postgres://` → `postgresql+psycopg://` URL normalization.

**Important ₹0 free-tier caveats:**
- **Render Free Web Service** spins down after 15 minutes of inactivity (first request after idle takes ~30–50 seconds).
- **Render Free PostgreSQL** expires after 30 days on the free plan; for longer-lived free PostgreSQL, pair the web service with an external free-tier Postgres URL (`STOPMATE_DATABASE_URL`) and keep backups.
- For multi-worker production scaling, replace the in-memory limiter in `backend/app/rate_limit.py` with Redis.

Deploy via Docker anywhere:

```bash
cd ~/Developer/StopMate/backend
docker build -t stopmate-api .
docker run -p 8000:8000 \
  -e STOPMATE_ENV=production \
  -e STOPMATE_SECRET_KEY="$(openssl rand -hex 32)" \
  -e STOPMATE_DATABASE_URL="postgresql+psycopg://user:pass@host:5432/stopmate" \
  stopmate-api
```

### 2. Signed Android Release APK

`mobile/android/app/build.gradle.kts` reads signing credentials from `mobile/android/key.properties` (gitignored; see `mobile/android/key.properties.example`).

Build a signed release APK pointing to your deployed HTTPS backend:

```bash
cd ~/Developer/StopMate/mobile
flutter build apk --release --dart-define=STOPMATE_API_URL=https://your-stopmate-api.onrender.com
```

The output APK is written to `mobile/build/app/outputs/flutter-apk/app-release.apk`.

---

## Security & Production Readiness Checklist

- Passwords hashed with **Argon2id** (`argon2-cffi`); never stored or logged in plaintext.
- JWT access tokens (`HS256`) include `jti` identifiers checked against a persistent `revoked_tokens` table on logout and account deletion.
- Mobile tokens stored in **Android KeyStore** via `flutter_secure_storage`.
- All saved destinations and journey records are strictly filtered by authenticated `user_id`.
- Sliding-window rate limiting protects `/auth/*` endpoints from brute-force attempts.
- Before deploying to production:
  1. Set `STOPMATE_ENV=production` and a strong 32+ character `STOPMATE_SECRET_KEY`.
  2. Switch `STOPMATE_DATABASE_URL` to PostgreSQL/PostGIS behind HTTPS/TLS.
  3. Configure release Android signing (`key.properties`) and self-host or contract OSM/Nominatim/OSRM capacity.
