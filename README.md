<div align="center">
  <img src="docs/screenshots/app_icon.png" alt="Roamly App Icon" width="116" />

  <h1>Roamly</h1>

  <p><strong>Apple-Inspired AI Travel Planner · Offline-First Flutter + FastAPI Monorepo</strong></p>

  <p>
    Plan grounded multi-day itineraries in seconds with streaming AI, explore custom Apple Maps-inspired vector maps with real road routing, split group expenses, scan booking confirmations, and travel 100% offline.
  </p>

  <p>
    <img src="https://img.shields.io/badge/Flutter-3.x%20%7C%20Dart-02569B?style=flat-square&logo=flutter&logoColor=white" alt="Flutter" />
    <img src="https://img.shields.io/badge/FastAPI-Python%203.12+-009688?style=flat-square&logo=fastapi&logoColor=white" alt="FastAPI" />
    <img src="https://img.shields.io/badge/PostgreSQL-PostGIS%20%2B%20SQLite-336791?style=flat-square&logo=postgresql&logoColor=white" alt="PostGIS" />
    <img src="https://img.shields.io/badge/MapLibre%20GL-PMTiles%20Offline-396CB2?style=flat-square&logo=mapbox&logoColor=white" alt="MapLibre" />
    <img src="https://img.shields.io/badge/i18n-VI%20%7C%20EN-DCF95C?style=flat-square&labelColor=141518" alt="VI/EN" />
  </p>

  <p>
    <a href="#product-showcase">Showcase</a> •
    <a href="#highlights--features">Features</a> •
    <a href="#system-architecture">Architecture</a> •
    <a href="#tech-stack">Tech Stack</a> •
    <a href="#key-api-endpoints">API</a> •
    <a href="#quick-start">Quick Start</a>
  </p>

  <br />

  <img src="docs/screenshots/showcase-hero.png" alt="Roamly Travel OS — Hero Showcase" width="100%" />
</div>

---

## Product Showcase

### Grounded AI Planning & Command Center

<p align="center">
  <img src="docs/screenshots/showcase-discovery-ai.png" alt="Roamly — Discovery, AI Trip Wizard, Command Center & Co-pilot" width="100%" />
</p>

### Custom Apple-Style Vector Maps, Offline `.pmtiles` & Roamly Pro

<p align="center">
  <img src="docs/screenshots/showcase-maps-offline.png" alt="Roamly — Vector Maps, OSRM Routing, Offline PMTiles & Pro Preferences" width="100%" />
</p>

<details>
<summary><b>Inspect Individual Full-Resolution Screenshots (10 Captures)</b></summary>
<br />

**Discovery & AI Planning:**
[01. Home Explore (VI · Light)](docs/screenshots/01_home_explore.png) ·
[02. Home Explore (EN · Dark)](docs/screenshots/08_home_dark_en.png) ·
[03. AI Trip Wizard](docs/screenshots/07_ai_wizard.png) ·
[04. Trip Command Center (Dark)](docs/screenshots/04_trip_detail_dark.png) ·
[05. AI Co-pilot Stop Swap](docs/screenshots/10_ai_copilot.png) ·
[06. Trips Library (Dark)](docs/screenshots/05_trips_library_dark.png)

**Vector Maps, Offline & Pro:**
[07. Phú Quốc OSRM Map](docs/screenshots/02_custom_map_phuquoc.png) ·
[08. Hội An Command Dock](docs/screenshots/03_map_hoian_controls.png) ·
[09. Offline Pack `.pmtiles` (Night)](docs/screenshots/09_offline_map_dark.png) ·
[10. Roamly Pro & FX](docs/screenshots/06_settings_pro_light.png)

</details>

---

## Highlights & Features

### 1. Grounded AI Travel Planning & Co-pilot
- **Real-Time SSE Itinerary Generation:** Streams day-by-day plans backed by verified PostGIS places (real coordinates, opening hours, categories, and cost estimates) instead of hallucinated stops.
- **Conversational AI Co-pilot:** Chat directly inside any trip day to adapt to rain, swap an individual stop (`Đổi AI`), add local dining spots, or optimize the day's travel order.
- **Travel DNA Onboarding:** 3-step visual onboarding capturing preferred travel pace, interests, and default currency.

### 2. Custom 2D Apple Maps-Style Vector Map & True Offline
- **Handcrafted Day & Obsidian Night Vector Styles:** Built on `maplibre_gl` + OpenFreeMap vector tiles with Apple-inspired warm alabaster/obsidian land palettes, crisp roads, and Vietnamese typography.
- **Real Road Routing & ETA:** Powered by OSRM driving geometry with 3-layer glowing polylines, `@3x` custom numbered stop pins, live pixel-anchored floating callout pills, and a Beckon-style floating command dock.
- **True Offline City Packs (`.pmtiles`) & Zero-Network Fallback:** Download compact regional vector packs straight to device storage; automatically switches to a zero-network MapLibre fallback canvas when offline so pins, routes, and details never break.

### 3. Production Trip Command Center (4-Tab Hub)
- **Itinerary Editor:** Full Trip Metadata editing (title, date range picker, travelers count, budget), Add/Delete Days, Add/Edit/Delete/Reorder stops, Move Activity across days, Live 7-day Open-Meteo weather strip, and Turn-by-Turn handoff to Apple Maps & Google Maps.
- **Budget & Group Expense Split:** Track actual spending vs. trip budget with automatic per-person split calculation.
- **Smart Packing Checklist:** AI destination- & weather-aware packing suggestions with progress tracking and custom items.
- **Booking & Ticket Vault + AI Parser:** Store flights, hotels, and tickets offline with one-tap PNR copy, or paste raw confirmation emails/SMS to auto-extract type, PNR, dates, and cost.
- **Multi-Currency Converter & Trip Reminders:** Instant live FX formatting (`VND`, `USD`, `JPY`, `THB`, `KRW`, `EUR`) across the entire app, plus local trip reminder notifications (`flutter_local_notifications`).

### 4. Offline-First Sync & Release-Ready Infrastructure
- **SQLite Persistence + Outbox Sync:** Local relational database (`sqflite`) with a `sync_outbox` queue, live `connectivity_plus` offline banner, and automatic background sync when the device reconnects.
- **Native Auth, Subscriptions & Telemetry:** Sign in with Apple (`sign_in_with_apple`), Google Sign-In (`google_sign_in`), Email 6-digit OTP (Resend API), RevenueCat (`purchases_flutter`) with **Restore Purchases**, Sentry error tracking (`sentry_flutter`), plus App Store-compliant in-app Privacy Policy, Terms of Service, and Account Deletion.

---

## System Architecture

```mermaid
flowchart LR
  subgraph Mobile["Flutter Mobile App (iOS and Android)"]
    UI["Apple Liquid Glass UI<br/>Riverpod and GoRouter"]
    SQLite["SQLite Local DB<br/>Sync Outbox"]
    Map["MapLibre GL<br/>Apple Day/Night and Offline Fallback"]
    Native["Apple and Google Sign-In<br/>RevenueCat, Sentry, Alerts"]
    UI <--> SQLite
    UI <--> Map
    UI <--> Native
  end

  subgraph API["FastAPI Backend (Python 3.12+)"]
    Auth["JWT and Email OTP (Resend)<br/>Apple and Google OAuth"]
    Planner["AI Planner (SSE)<br/>Co-pilot Chat and Route Optimizer"]
    Hub["Trip Hub CRUD<br/>Budget, Packing, AI Parser"]
    Geo["PostGIS Places and Weather<br/>FX Rates and PMTiles Catalog"]
  end

  subgraph Data["Infrastructure"]
    PG[("PostgreSQL 16<br/>PostGIS")]
    Redis[("Redis 7")]
    R2[("Cloudflare R2 / MinIO<br/>PMTiles Packs")]
  end

  UI <-->|REST + SSE + Sync| Planner
  UI <-->|Auth and Pro| Auth
  UI <-->|Trip Hub| Hub
  Map <-->|Geo and Packs| Geo

  Auth --> PG
  Planner --> PG
  Hub --> PG
  Geo --> PG
  Planner --> Redis
  Geo --> R2
```

---

## Tech Stack

| Layer | Technologies |
| --- | --- |
| **Mobile UI & State** | Flutter 3, Dart, Riverpod, GoRouter (`StatefulShellRoute`), Phosphor Icons, `Plus Jakarta Sans`, `flutter_animate`, VI/EN i18n |
| **Offline & Local Storage** | `sqflite` (SQLite relational cache + `sync_outbox`), `flutter_secure_storage`, `connectivity_plus` |
| **Maps & Geo** | `maplibre_gl`, custom Apple Maps Day/Night vector styles, OSRM road routing, `geolocator`, `.pmtiles` offline packs |
| **Native Release SDKs** | `sign_in_with_apple`, `google_sign_in`, `purchases_flutter` (RevenueCat), `sentry_flutter`, `flutter_local_notifications`, `share_plus`, `url_launcher` |
| **Backend API** | FastAPI, Python 3.12+, SQLAlchemy 2.0 (async), GeoAlchemy2, Alembic, Pydantic v2, httpx, Resend Email OTP |
| **Database & Infra** | PostgreSQL 16 + PostGIS, Redis 7, MinIO / Cloudflare R2, Docker Compose, GitHub Actions CI |

---

## Repository Structure

```text
roamly/
├── apps/
│   ├── mobile/                         # Flutter iOS & Android application
│   │   ├── assets/                     # Fonts (Phosphor), curated hero photos & app logo
│   │   ├── lib/
│   │   │   ├── app/                    # GoRouter shell, smooth lazy tabs & offline banner
│   │   │   ├── core/
│   │   │   │   ├── design_system/      # Liquid Glass surfaces, theme, motion tokens, icons
│   │   │   │   ├── network/            # Typed Dio API client & SSE streaming parser
│   │   │   │   ├── services/           # Currency FX, Notifications, Native Auth/Billing/Sentry
│   │   │   │   └── storage/            # SQLite offline-first persistence & sync outbox
│   │   │   └── features/
│   │   │       ├── onboarding/         # Branded Splash & 3-step Travel DNA Onboarding
│   │   │       ├── auth/               # Apple/Google/Email OTP, Paywall & Legal sheets
│   │   │       ├── trips/              # Home discovery & searchable All Trips Library
│   │   │       ├── trip_wizard/        # AI Trip Generator wizard with SSE progress
│   │   │       ├── itinerary/          # 4-tab Trip Command Center & Place Detail sheet
│   │   │       ├── map_view/           # Custom Apple Maps UI, OSRM routing & offline packs
│   │   │       └── settings/           # Profile, Pro, VI/EN, Light/Dark, FX & Reminders
│   │   └── test/                       # Flutter widget & integration tests
│   └── api/                            # FastAPI production backend
│       ├── alembic/                    # PostGIS database migrations
│       ├── app/
│       │   ├── api/v1/                 # auth, trips, trip_hub, places, weather, offline_maps, entitlements
│       │   ├── core/                   # Settings, security (JWT/OTP), DB session
│       │   ├── db/                     # SQLAlchemy + GeoAlchemy2 models
│       │   └── services/               # Grounded AI planner, Resend email sender
│       └── tests/                      # Async pytest suite
├── docs/screenshots/                   # App icon, 3 Editorial Bento showcases & 10 full-res captures
├── infra/                              # Docker Compose (PostGIS, Redis, MinIO) & API Dockerfile
├── scripts/                            # Vietnam POI seeders & offline .pmtiles generator
├── Makefile                            # One-command dev, lint & test tasks
└── .github/workflows/                  # Monorepo CI pipelines
```

---

## Key API Endpoints

| Area | Endpoints |
| --- | --- |
| **Auth & Account** | `POST /v1/auth/otp/request`, `POST /v1/auth/otp/verify`, `POST /v1/auth/oauth`, `POST /v1/auth/refresh`, `GET/PATCH/DELETE /v1/auth/me` |
| **Trips & AI Co-pilot** | `POST /v1/trips/generate` (SSE), `GET/PATCH/DELETE /v1/trips/{id}`, `POST/PATCH/DELETE /v1/trips/{id}/activities`, `POST /v1/trips/{id}/days/{n}/reorder`, `POST /v1/trips/{id}/days/{n}/optimize-route`, `POST /v1/trips/{id}/ai-chat`, `POST /v1/trips/{id}/ai-edit`, `POST /v1/trips/{id}/share`, `POST /v1/trips/{id}/sync` |
| **Trip Hub** | `GET/POST/DELETE /v1/trips/{id}/expenses`, `GET/POST/PATCH/DELETE /v1/trips/{id}/packing`, `POST /v1/trips/{id}/packing/generate`, `GET/POST/DELETE /v1/trips/{id}/bookings`, `POST /v1/trips/{id}/bookings/parse`, `POST /v1/favorites/toggle` |
| **Places, Weather & FX** | `GET /v1/places/autocomplete`, `GET /v1/weather`, `GET /v1/currency/rates` |
| **Offline Maps & Pro** | `GET /v1/offline-maps/packs`, `GET /v1/me/entitlements`, `POST /v1/me/entitlements/start-trial`, `POST /v1/webhooks/revenuecat` |

---

## Quick Start

### Prerequisites
- **Flutter 3.24+** & Xcode 16+ (for iOS Simulator / device) or Android Studio
- **Python 3.12+** & [`uv`](https://docs.astral.sh/uv/)
- **Docker** (Docker Desktop or OrbStack)

### 1. Clone & Start Local Infrastructure
```bash
git clone https://github.com/haevynx/roamly.git
cd roamly
make infra-up
```
Starts PostgreSQL 16 (PostGIS), Redis 7, and local R2/MinIO storage (`:9000`).

### 2. Setup & Run FastAPI Backend
```bash
cp apps/api/.env.example apps/api/.env
make api-setup
make api-migrate
uv run --directory apps/api python ../../scripts/seed_vn_places.py
make api-dev
```
Interactive OpenAPI docs are available at `http://localhost:8000/docs`.

> **Optional Production Keys (`apps/api/.env`):**
> - `OPENAI_API_KEY` or `GEMINI_API_KEY` — live LLM itinerary & booking extraction (falls back cleanly to grounded deterministic planning locally)
> - `RESEND_API_KEY` — send live Email OTP codes (logs dev OTP code locally when unset)
> - `REVENUECAT_WEBHOOK_SECRET` — verify RevenueCat subscription webhooks

### 3. Setup & Run Flutter Mobile App
```bash
make mobile-setup
cd apps/mobile
flutter run
```

> **Optional Release Defines (`--dart-define`):**
> ```bash
> flutter run \
>   --dart-define=API_BASE_URL=https://api.roamly.app/v1 \
>   --dart-define=REVENUECAT_IOS_KEY=appl_xxx \
>   --dart-define=SENTRY_DSN=https://xxx@sentry.io/yyy
> ```

---

## Quality & Testing

Run full linting, static typing, and automated tests across both apps:

```bash
# FastAPI Backend (Ruff + Mypy strict + Pytest async)
make api-lint
make api-test

# Flutter Mobile (Flutter Analyze + Widget Tests)
make mobile-lint
make mobile-test
```

---

<div align="center">
  <sub>Built with Flutter, FastAPI, PostGIS, and MapLibre GL.</sub>
</div>
