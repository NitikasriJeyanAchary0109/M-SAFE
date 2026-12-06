<div align="center">

<img src="mobile/assets/images/logo.png" alt="M-SAFE — Mining Safety Automation and Field Evaluation" width="220" />

# M-SAFE — Smart PPE Compliance & Underground Mine Safety Platform

> **SIH Problem Statement 25182** (*Ministry of Coal / CMPDI*) — A scalable, offline-capable **Flutter** (Web & Android) and **Spring Boot** safety platform for 7-point PPE gate verification, real-time underground telemetry, predictive risk analytics, statutory reporting, and supervisor RAG assistance.

[![Version](https://img.shields.io/badge/version-2.0.0-blue.svg?style=flat-square)](#)
[![SIH PS](https://img.shields.io/badge/SIH-25182-orange.svg?style=flat-square)](ps.md)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg?style=flat-square)](LICENSE)
[![Flutter](https://img.shields.io/badge/Flutter-Web_%26_Android-02569B?style=flat-square&logo=flutter&logoColor=white)](#)
[![Spring Boot](https://img.shields.io/badge/Spring_Boot_3.5-Java_21-6DB33F?style=flat-square&logo=springboot&logoColor=white)](#)
[![Supabase PostgreSQL](https://img.shields.io/badge/Supabase-PostgreSQL_%2B_Flyway-3ECF8E?style=flat-square&logo=supabase&logoColor=white)](#)
[![Google Gemini](https://img.shields.io/badge/RAG-Gemini_%2B_BM25-4285F4?style=flat-square&logo=googlegemini&logoColor=white)](#)

</div>

---

## Table of Contents

- [What the Project Does](#what-the-project-does)
- [Why the Project is Useful](#why-the-project-is-useful)
  - [Problem Statement Alignment (SIH 25182)](#problem-statement-alignment-sih-25182)
  - [Core Platform Capabilities](#core-platform-capabilities)
- [System Architecture](#system-architecture)
- [Role-Based Access Control (RBAC)](#role-based-access-control-rbac)
- [Tech Stack](#tech-stack)
- [Project Structure](#project-structure)
- [How Users Can Get Started](#how-users-can-get-started)
  - [Prerequisites](#prerequisites)
  - [1. Backend Server (Spring Boot + Flyway)](#1-backend-server-spring-boot--flyway)
  - [2. Flutter Web & Android App](#2-flutter-web--android-app)
  - [3. Verification & Tests](#3-verification--tests)
  - [Demo IDs & Passwordless Login](#demo-ids--passwordless-login)
- [API Overview & Edge Hardware Integration](#api-overview--edge-hardware-integration)
- [Where Users Can Get Help](#where-users-can-get-help)
- [Who Maintains and Contributes](#who-maintains-and-contributes)
- [License](#license)

---

## What the Project Does

**M-SAFE** (*Mining Safety Automation and Field Evaluation*) digitizes underground coal mine gate compliance, shift attendance, hazard alerting, and supervisory decision-making into a unified **Spring Boot + Supabase PostgreSQL + Flutter** platform:

1. **7-Point PPE & Face Verification Gate Ingestion:** Records hardware/turnstile scans (`POST /api/entry/ppe-scan` and batch sync `/api/entry/ppe-scan-batch`) validating **Helmet**, **Cap Lamp**, **Safety Boots**, **Reflective Vest**, **Gloves**, **Gas Detector**, and **Self-Rescuer** alongside `face_confidence`, `gate_id`, and GPS coordinates (`gps_lat`, `gps_lng`, `geo_location`).
2. **Automated Attendance Integration:** Automatically logs shift presence (`attendance_records`) when a worker clears turnstile PPE verification.
3. **Real-Time Underground Telemetry & STOMP Alerts:** Evaluates atmospheric gas grids (`mq2`, `mq4` $CH_4$, `mq7`/`mq9` $CO$, `mq135`, temperature, flame), helmet status, wearable vitals (`heart_rate`, `spo2`), 6-axis IMU falls, and SOS triggers, broadcasting live alerts over WebSocket STOMP (`/ws` -> `/topic/alerts`, `/topic/alerts/zone/{zone}`, `/topic/worker/{workerId}`).
4. **Adaptive Web & Mobile Role Dashboards:** Single Flutter codebase (`mobile/`) using `LayoutBuilder` to switch between a wide desktop/web control rail (`>= 900px`) and a compact mobile navigation bar (`< 900px`) with standardized KPI cards, compliance gauges, 7-item PPE breakdowns, 7-day trend charts, and zone risk visualizations.
5. **Predictive Risk Analytics & Safety Champions:** Computes explainable `0–100` worker risk scores, flags repeat offenders (`repeat_offenders`), recognizes top safety performers (`champions`), unlocks worker achievement badges, and dispatches email/SMS/in-app notifications.
6. **Statutory Reporting & OpenPDF Export:** Generates role-scoped daily, weekly, monthly, and all-time safety reports with downloadable PDF generation (`/api/reports/pdf`).
7. **Supervisor-Only RAG Safety Assistant:** Answers operational and SOP queries from `knowledge/` markdown SOPs using hybrid BM25 retrieval + Google Gemini (with automatic offline BM25 fallback when `GEMINI_API_KEY` is omitted), strictly restricted to `shift_incharge`, `safety_officer`, and `mine_manager`.
8. **Offline Operability & Idempotent Sync:** Queues field actions (such as worker SOS triggers) in local storage via `OfflineSyncService` with `client_event_id` UUIDs and supports idempotent hardware batch replay via `external_scan_id` / `external_event_id`.

---

## Why the Project is Useful

### Problem Statement Alignment (SIH 25182)

Underground coal mines face recurring hazards from skipped PPE checks, delayed hazard escalation, fragmented paper attendance registers, and intermittent underground network connectivity. M-SAFE addresses each mandate in [ps.md](ps.md):

| SIH 25182 Requirement | M-SAFE Implementation |
|---|---|
| **7-Item PPE & Face Gate Scan** | `POST /api/entry/ppe-scan` validates all 7 PPE items + `face_confidence` and enforces `access_granted` status |
| **Time-Stamped, Geo-Tagged Logs** | `ppe_entry_logs` stores `scanned_at`, `gate_id`, `gps_lat`, `gps_lng`, `geo_location`, and missing-item reasons |
| **Attendance & Safety Integration** | Cleared gate scans auto-create/link `attendance_records` per worker, date, and shift |
| **Web & Mobile Role Dashboards** | Adaptive Flutter UI tailored for `mine_worker`, `shift_incharge`, `safety_officer`, and `mine_manager` |
| **Alerting & Automated Reports** | Real-time STOMP WebSocket alerts, async Email/SMS notification hooks, and OpenPDF statutory exports |
| **Predictive Analytics & Rewards** | `PredictiveAnalyticsService` risk scoring + `Safety Champions`, `repeat_offenders`, and worker badges |
| **Offline Operability & Sync** | Local `SharedPreferences` action queue (`OfflineSyncService`) + idempotent batch ingestion endpoints |
| **Data Privacy & Security** | Stateless JWT auth (`jjwt`), ID-only lookup against `user_roles`/`workers`, and strict role-scoped routes |

### Core Platform Capabilities

- **Passwordless ID-Only Access:** Workers and staff authenticate directly using their assigned ID (`W001`, `SI001`, `SO001`, `MM001`) backed by signed JWT bearer tokens, streamlining portal and mobile check-ins.
- **Role-Scoped Privacy:** Workers see only their personal logs, vitals, notices, and `individual_compliance` summary; Shift In-Charges see their assigned zone; Safety Officers and Mine Managers get full cross-shift visibility.
- **Zero-Config Local Mode + Cloud PostgreSQL:** Runs seamlessly against in-memory **H2 (PostgreSQL compatibility mode)** under the `dev` Spring profile for rapid evaluation, or connects to **Supabase Cloud PostgreSQL** with Flyway schema/seed migrations (`V1` & `V2`).

---

## System Architecture

```mermaid
flowchart TD
    subgraph Edge["Hardware Gates, Wearables & Sensors"]
        Gate["Turnstile AI Camera / RFID<br/>(7-Point PPE + Face Confidence + GPS)"]
        Wearable["ESP32 Wearable & Helmet<br/>(HR, SpO2, 6-Axis IMU, SOS)"]
        Gas["Underground Gas Grid<br/>(MQ-2, MQ-4 CH4, MQ-7/9 CO, MQ-135, Flame)"]
    end

    subgraph Backend["Spring Boot 3.5 API Server (Port 3001)"]
        Ingest["IngestionController & AlertEvaluationService<br/>(Idempotent Scan/Batch & Threshold Rules)"]
        Auth["SecurityConfig & JwtAuthFilter<br/>(ID-Only JWT Login + Role Guards)"]
        Analytics["PredictiveAnalyticsService<br/>& StandardReportService (OpenPDF)"]
        Rag["ChatController (Staff Only)<br/>(BM25 Index + GeminiClient)"]
        Ws["STOMP WebSocket Broker (/ws)<br/>& NotificationService (Mail / SMS Webhook)"]
    end

    subgraph Storage["Persistence & Knowledge"]
        DB[(Supabase Cloud PostgreSQL<br/>or H2 Dev DB via Flyway)]
        KB["knowledge/*.md<br/>(7 Mining Safety SOP Docs)"]
    end

    subgraph Clients["Flutter App (Web + Android)"]
        UI["Adaptive Role Dashboards<br/>(LayoutBuilder Web Rail / Mobile Nav)"]
        Offline["OfflineSyncService<br/>(Local Cache + UUID Action Queue)"]
        Realtime["RealtimeAlertService<br/>(STOMP Live Alert Stream)"]
    end

    Gate -->|REST + X-API-Key| Ingest
    Wearable -->|REST| Ingest
    Gas -->|REST| Ingest

    Ingest --> DB
    Ingest --> Ws
    Auth --> DB
    Analytics --> DB
    Rag --> KB
    Rag --> DB

    UI <-->|JWT REST API| Auth
    UI <-->|Analytics / Logs / PDF / Chat| Analytics
    UI <-->|Supervisor Queries| Rag
    Offline <-->|Replay & Cache| Ingest
    Ws -->|Live Alerts| Realtime
```

---

## Role-Based Access Control (RBAC)

M-SAFE enforces role boundaries across both Spring Security controllers and Flutter `go_router` guards:

| Role | Seeded ID | Scope | Key Capabilities & Chatbot Access |
|---|---|---|---|
| **Mine Manager** (`mine_manager`) | `MM001` | All Zones | Full operations dashboard, workforce & officer/in-charge onboarding (`/create/*`), all 4 report types + PDF export, predictive risk analytics, notifications, **RAG Chatbot enabled** |
| **Safety Officer** (`safety_officer`) | `SO001` | All Zones | Cross-shift PPE compliance audits, alert resolution, worker & shift-in-charge creation, all 4 report types + PDF export, predictive analytics, **RAG Chatbot enabled** |
| **Shift In-Charge** (`shift_incharge`) | `SI001` | Assigned Zone (`zone-c`) | Zone command overview, live alerts & resolution, entry compliance logs, `individual_compliance` & `shift_safety_report` (+ PDF), **RAG Chatbot enabled** |
| **Mine Worker** (`mine_worker`) | `W001` | Self Only | Personal PPE status, entry logs, zone environmental readings, supervisor notices, safety streak badges, offline-capable SOS distress trigger, `individual_compliance` summary — **RAG Chatbot hidden & blocked (`403`)** |

---

## Tech Stack

| Layer | Technologies |
|---|---|
| **Frontend (Web & Android)** | [Flutter](https://flutter.dev/) (`Dart ^3.13.7`), `go_router`, `provider`, `http`, `shared_preferences`, `stomp_dart_client`, `flutter_svg`, `path_provider`, `open_filex`, `uuid` |
| **Backend API** | [Java 21](https://openjdk.org/), [Spring Boot 3.5.16](https://spring.io/projects/spring-boot) (`web`, `security`, `validation`, `websocket`, `mail`, `data-jpa`) |
| **Database & Migrations** | [Supabase PostgreSQL](https://supabase.com/) (`org.postgresql:postgresql`), [Flyway](https://flywaydb.org/) (`flyway-core`, `flyway-database-postgresql`), [H2 Database](https://www.h2database.com/) (`dev`/`test` mode) |
| **Auth & Reporting** | `jjwt` (`0.13.0`) stateless JWT bearer tokens, [OpenPDF](https://github.com/LibrePDF/OpenPDF) (`2.4.1`) statutory PDF generation |
| **AI / RAG Assistant** | Custom BM25 retriever (`Bm25Index.java`) over `knowledge/*.md` + [Google Gemini API](https://ai.google.dev/) (`gemini-2.5-flash` default, optional) |

---

## Project Structure

```text
ironminds/
├── backend/                               # Spring Boot 3.5 (Java 21, Maven) backend
│   ├── src/main/java/com/msafe/
│   │   ├── compliance/                    # Alerts, logs, attendance, personnel, analytics & summaries
│   │   ├── config/                        # Health endpoint, STOMP WebSocket config, properties & errors
│   │   ├── domain/                        # JPA entities & Spring Data repositories
│   │   ├── ingestion/                     # Hardware PPE scan, wearable, gas, LoRa & SOS ingestion
│   │   ├── notifications/                 # Async email & SMS webhook dispatchers
│   │   ├── rag/                           # Staff-only chat controller, BM25 index & Gemini client
│   │   ├── reporting/                     # Statutory report builder & OpenPDF exporter
│   │   └── security/                      # ID-only JWT auth, RBAC filter & profile provisioning
│   ├── src/main/resources/
│   │   ├── application.yml                # Supabase PostgreSQL, JWT, RAG & notification config
│   │   ├── application-dev.yml            # Zero-config H2 PostgreSQL-mode dev profile
│   │   └── db/migration/                  # Flyway V1 schema & V2 demo seed SQL
│   ├── .env.example                       # Environment template for Supabase, JWT & Gemini
│   └── pom.xml                            # Maven dependencies & plugins
├── mobile/                                # Flutter cross-platform app (Web + Android)
│   ├── android/                           # Native Android Gradle project
│   ├── assets/images/                     # App logo, mark & auth illustrations
│   └── lib/
│       ├── data/
│       │   ├── repositories/              # AuthRepository & MsafeRepository
│       │   └── services/                  # ApiClient, OfflineSyncService, STOMP & file export
│       ├── domain/                        # Immutable models & role metadata
│       ├── ui/core/                       # Theme, adaptive shell, custom charts, widgets & badges
│       ├── ui/features/                   # Auth, worker, staff, standardized views, provisioning & chat
│       ├── app_router.dart                # Role-guarded GoRouter navigation
│       └── main.dart                      # App entrypoint & Provider wiring
├── knowledge/                             # 7 Markdown SOP files indexed by the RAG engine
├── docs/                                  # API specs, contribution guide & support docs
├── ps.md                                  # SIH Problem Statement 25182 specification
└── LICENSE                                # MIT License
```

---

## How Users Can Get Started

### Prerequisites

- **Java 21 (JDK 21)** and **Maven** (`mvn`)
- **Flutter SDK** (`^3.13.7` / Dart SDK `3.13+`)
- **Android SDK / Chrome** for mobile or web targets
- *(Optional)* A **Supabase** project for cloud PostgreSQL persistence and a **Google Gemini API key** for generative RAG responses

---

### 1. Backend Server (Spring Boot + Flyway)

**Option A — Quick Local Mode (Embedded H2 DB, no external setup required):**

```bash
cd backend
mvn spring-boot:run -Dspring-boot.run.profiles=dev
```

**Option B — Supabase Cloud PostgreSQL Mode:**

```bash
cd backend
cp .env.example .env
# Edit backend/.env with SUPABASE_JDBC_URL, SUPABASE_DB_USER, SUPABASE_DB_PASSWORD,
# MSAFE_JWT_SECRET, and optional GEMINI_API_KEY
mvn spring-boot:run
```

Verify the server on `http://localhost:3001`:

```bash
curl http://localhost:3001/api/health
```

---

### 2. Flutter Web & Android App

**Install dependencies:**

```bash
cd mobile
flutter pub get
```

**Run on Chrome (Flutter Web):**

```bash
cd mobile
flutter run -d chrome --web-port=5173
```

**Run or Build for Android:**

```bash
cd mobile
# Run on a connected phone or Android emulator (defaults to http://10.0.2.2:3001 on Android)
flutter run

# Or build a debug APK at mobile/build/app/outputs/flutter-apk/app-debug.apk
flutter build apk --debug
```

To point the Flutter client at a custom host/LAN backend IP (useful for physical devices):

```bash
flutter run --dart-define=MSAFE_API_URL=http://<YOUR_LAN_IP>:3001
```

---

### 3. Verification & Tests

```bash
# Backend integration & unit tests
cd backend && mvn test

# Flutter static analysis & widget/unit tests
cd mobile && flutter analyze && flutter test
```

---

### Demo IDs & Passwordless Login

Select a role on `/roles` and sign in using **ID only** (no password required):

| Role | ID | Seeded Name |
|---|---|---|
| **Mine Manager** | `MM001` | Operations Director Rao |
| **Safety Officer** | `SO001` | Chief Safety Inspector Roy |
| **Shift In-Charge** | `SI001` | Shift In-Charge Meena (`zone-c`) |
| **Mine Worker** | `W001` | Deepika (`zone-c`) |

Additional seeded workers available for logs, analytics, and testing: `W002` through `W007`, `WM-8492`, and `WM-6288`.

---

## API Overview & Edge Hardware Integration

Base URL: `http://<host>:3001/api` (WebSocket STOMP endpoint: `ws://<host>:3001/ws`).

| Group | Key Endpoints | Notes |
|---|---|---|
| **Health** | `GET /`, `GET /api/health` | Returns system status, version (`2.0.0`), and active database engine |
| **Auth & Profiles** | `POST /api/auth/id-login`, `GET /api/auth/me`, `POST /api/auth/register`, `GET /api/profile/{role}/{id}` | Stateless JWT issuance & ID-based role lookup |
| **Hardware Ingestion** | `POST /api/entry/ppe-scan`, `POST /api/entry/ppe-scan-batch`, `POST /api/sensors/wearable`, `POST /api/sensors/helmet`, `POST /api/sensors/environment`, `POST /api/lora/packet`, `POST /api/sos/trigger`, `POST /api/sos/resolve` | Supports optional `X-API-Key` hardware validation and idempotent event IDs |
| **Alerts, Logs & Attendance** | `GET /api/alerts`, `POST /api/alerts/{id}/resolve`, `GET /api/compliance/logs`, `GET /api/attendance`, `GET /api/readings/latest` | Role-filtered logs, live alerts, and auto-recorded attendance |
| **Personnel & Analytics** | `GET/POST /api/workers`, `PATCH /api/workers/{id}/status`, `GET /api/worker/{id}/status-summary`, `GET/POST /api/staff`, `GET /api/compliance/analytics`, `POST /api/compliance/notify`, `GET /api/notifications/me` | Risk scoring, champions, badges, and supervisor notifications |
| **Reports & RAG Chat** | `GET /api/reports/summary`, `GET /api/reports/pdf`, `GET /api/chat/reports/{id}/pdf`, `POST /api/chat`, `GET /api/chat/status` | PDF export via OpenPDF; `/api/chat*` restricted to supervisory roles (`403` for workers) |

For edge payload formats, see [docs/API.md](docs/API.md).

---

## Where Users Can Get Help

- **Problem Specification:** See [ps.md](ps.md) for the SIH 25182 requirements and deliverables.
- **API Reference:** See [docs/API.md](docs/API.md) for edge hardware JSON contracts.
- **Contributing Guide:** See [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md).
- **Support & Issue Reporting:** See [docs/SUPPORT.md](docs/SUPPORT.md).

---

## Who Maintains and Contributes

**Lead Maintainer:**
- **Nitikasri Jeyan Achary** — [@NitikasriJeyanAchary0109](https://github.com/NitikasriJeyanAchary0109) (`nitikasriachary0109@gmail.com`)

Contributions are welcome — see [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) before opening a pull request.

---

## License

Licensed under the **MIT License**. See [LICENSE](LICENSE) for full details.
