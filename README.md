<p align="center">
  <img src="assets/logo_red_black.png" alt="ROBOLENS Red-Black Logo" width="120" style="border-radius: 24px; box-shadow: 0 12px 32px rgba(255, 77, 103, 0.28);" />
</p>

<h1 align="center">ROBOLENS</h1>

<p align="center">
  <strong>Every Action Teaches AI.</strong><br>
  <em>A TikTok-Style Reels &amp; Free Robot Motion-Capture Platform for Physical AI Training</em>
</p>

<p align="center">
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/Python-3.10+-3776AB?style=for-the-badge&logo=python&logoColor=white" alt="Python Version" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/FastAPI-0.114+-009688?style=for-the-badge&logo=fastapi&logoColor=white" alt="FastAPI" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/Flutter-3.50+-02569B?style=for-the-badge&logo=flutter&logoColor=white" alt="Flutter" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/OpenCV-Motion_Capture-FF4D67?style=for-the-badge&logo=opencv&logoColor=white" alt="OpenCV Motion Capture" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/PostgreSQL-16-4169E1?style=for-the-badge&logo=postgresql&logoColor=white" alt="PostgreSQL" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS"><img src="https://img.shields.io/badge/Temporal-Workflow-792EE5?style=for-the-badge&logo=temporal&logoColor=white" alt="Temporal" /></a>
  <a href="https://github.com/indrajitkumar23541-a11y/ROBOLENS/blob/main/LICENSE"><img src="https://img.shields.io/badge/License-MIT-green?style=for-the-badge" alt="License" /></a>
</p>

---

## 📌 Overview

**ROBOLENS** combines a **TikTok-style vertical Reels social app** (phone & tablet mobile UI + Flutter client) with a **100% free Robot Motion Capture pipeline**. Creators record or upload short action Reels, watch `For You` / `Following` feeds, double-tap to Like, Comment, Save, Follow creators, and Share — while ROBOLENS automatically extracts kinematic trajectories, velocity vectors, and semantic action phases from every Reel to package **LeRobot / RLDS-compatible** training data for robotics & **Physical AI** models.

> **Architecture Principle:** Zero-cost open-source first. Runs locally with zero external cloud dependencies (SQLite fallback + local `media_store/` HTTP `206` video streaming + OpenCV/MediaPipe CPU motion extraction) and scales seamlessly to PostgreSQL, Redis, S3/Cloudflare R2, and Temporal workers in production.

---

## 🌟 Key Features

| Capability | Technical Realization |
|---|---|
| **🎬 TikTok-Style Reels Feed** | Launches directly into the full-bleed vertical video player (`For You` / `Following`), HTTP `206 Byte-Range` streaming, touch/wheel/keyboard `↑`/`↓` navigation, single-tap pause/play, and **double-tap floating ❤️ Like**. |
| **🎥 1-Tap Record & Gallery Upload** | Camera recording (`MediaRecorder` / Flutter `CameraController`) + instant **Upload Video** picker (`.mp4`/`.webm`/`.mov`), live preview composer, and automatic creator session handling. |
| **🤖 Free Robot Motion Capture** | Built-in **OpenCV** (+ optional **MediaPipe** 3D Pose & Hand landmarks) extracts frame-by-frame trajectories `(cx, cy, vx, vy, energy)`, action phases, and `robot_readiness_score`. |
| **📱 Mobile Web UI & Flutter App** | Cohesive red-black dark mobile/tablet UI served at `/` alongside a **Flutter (`3.50+`)** app (`video_player`, `camera`, custom 3D red-black navbar assets) in `mobile/`. |
| **💬 Full Social Graph** | Likes (`reel_likes`), threaded Comments (`reel_comments`), Bookmarks (`reel_saves`), Shares (`reel_shares`), Creator Profiles (`@username`), Follow/Followers, and Activity Inbox. |
| **⚡ Direct-to-S3 & Local Uploads** | Supports both multipart Reel uploads (`POST /api/v1/reels/upload`) and presigned S3 PUT sessions for structured task submissions. |
| **🔍 Provenance & Quality Gates** | Explicit separation between `AI_GENERATED` segments and `HUMAN_VERIFIED` reviewer labels, backed by Argon2id + JWT rotation & audit logs. |
| **📦 Robotics Dataset Exports** | One-click **Robot Motion JSON** per Reel and multi-episode **LeRobot / RLDS** dataset exports (`/api/v1/reels/motion/export` & `/api/v1/datasets/{id}/exports`). |

---

## 🏗️ System Architecture

```mermaid
flowchart TB
    subgraph CLIENT["📱 Mobile & Tablet Clients"]
        FLUTTER["Flutter App (Android / iOS / Web)"]
        WEBUI["Mobile Reels Web App (/)"]
    end

    subgraph BACKEND["⚙️ FastAPI Backend (/api/v1)"]
        API["Reels, Auth, Tasks, Submissions, Reviews, Datasets"]
        STREAM["HTTP 206 Range Video Streamer"]
        AUTH["Argon2id + JWT Access/Refresh Security"]
    end

    subgraph STORAGE["🗄️ Storage Layer"]
        DB[("PostgreSQL 16 (Prod)<br/>SQLite Fallback (Local Dev)")]
        REDIS[("Redis 7<br/>Rate Limiting & Token Store")]
        MEDIA[("Local media_store / MinIO / S3 / R2<br/>Videos, Thumbnails & Trajectory JSONs")]
    end

    subgraph MOTION["🧠 Free AI & Motion Pipeline"]
        MC["OpenCV + Optional MediaPipe<br/>Trajectory, Velocity & Readiness"]
        VAL["Video Validation & Action Segmentation"]
        EXPORT["LeRobot / RLDS Dataset Packager"]
    end

    FLUTTER -->|"REST + Multipart Upload"| API
    WEBUI -->|"REST + Multipart Upload"| API
    FLUTTER -->|"Byte-Range Playback"| STREAM
    WEBUI -->|"Byte-Range Playback"| STREAM

    API --> AUTH
    API --> DB
    API --> REDIS
    API --> MEDIA
    STREAM --> MEDIA

    API -->|"Extract on Upload"| MC
    MC -->|"trajectory.json + thumb.jpg"| MEDIA
    MC -->|"Action Phases & Score"| DB
    VAL --> DB
    MEDIA --> EXPORT
    DB --> EXPORT
```

---

## 🛠️ Technology Stack

- **Mobile & Tablet UI:** Mobile-first Dark Red-Black HTML/CSS/JS UI (`/`) + **Flutter 3.50+ / Dart 3.14+** (`mobile/`)
- **Backend API:** Python 3.10+, FastAPI, Pydantic v2, Uvicorn
- **ORM & Migrations:** SQLAlchemy 2.0, Alembic (`001` -> `003_tiktok_reels_and_motion.py`)
- **Databases:** PostgreSQL 16 (production) with automatic local SQLite (`./robolens.db`) fallback
- **Caching & Security:** Argon2id password hashing, JWT refresh-token rotation, Redis rate limiting
- **Media & Motion Capture AI:** OpenCV (`cv2`), NumPy, optional Google MediaPipe (CPU-friendly, zero paid APIs)
- **Object Storage:** Local `media_store/reels/` (dev), MinIO / AWS S3 / Cloudflare R2 (prod)
- **Testing:** Pytest (23 backend & pipeline tests) + `flutter test` (9 Dart model & widget tests)

---

## 📂 Project Organization

```text
ROBOLENS/
├── assets/                     # Official logos (logo.png, logo_red_black.png) & navbar PNG icons
├── Docs/                       # Architecture diagrams, PRD, and engineering specifications
├── infra/                      # Docker Compose (Postgres, Redis, MinIO, Temporal) & .env.example
│
├── backend/                    # Python + FastAPI Backend & Mobile Web App
│   ├── alembic/versions/       # 001_initial_schema, 002_production_hardening, 003_tiktok_reels_and_motion
│   ├── app/
│   │   ├── api/v1/endpoints/   # auth, reels, tasks, submissions, reviews, datasets, audit, health
│   │   ├── core/               # config, security, database, middleware, metrics
│   │   ├── models/             # User, UserSocialProfile, Reel, ReelLike/Comment/Save/Share, Follow, Notification, Task, Submission, Dataset
│   │   ├── schemas/            # Pydantic v2 strict validation schemas
│   │   ├── static/             # app.css, app.js, robolens-logo.png, nav-{home,discover,inbox,profile}.png
│   │   ├── templates/          # index.html (30-screen TikTok-style mobile & tablet UI)
│   │   └── main.py             # FastAPI entrypoint
│   ├── scripts/cli.py          # Operational CLI tooling
│   └── tests/                  # Automated integration, security, CV, and Reels tests
│
├── workers/                    # Video & Motion Capture Workers
│   ├── activities/             # motion_capture.py, video_validation.py, ai_annotation.py, quality_checks.py
│   └── workflows/              # VideoProcessingPipeline orchestration
│
└── mobile/                     # Flutter Application (Android / iOS / Web)
    ├── assets/                 # logo.png + custom red-black navbar PNG icons
    ├── lib/
    │   ├── core/               # theme, widgets, networking (ApiClient), token storage
    │   └── features/           # onboarding, auth, feed (Reels + Motion Telemetry), recording, preview, tasks, submissions
    ├── test/                   # reel_model_test.dart, task_model_test.dart, submission_model_test.dart, widget_test.dart
    └── pubspec.yaml
```

---

## ⚡ Getting Started

### 1. Run Backend + Mobile Reels UI (Zero-Config Local Mode)
No external Docker containers are required for local development — SQLite and local media storage initialize automatically:

```bash
# Activate virtual environment
.venv\Scripts\activate          # Windows PowerShell
# source .venv/bin/activate     # macOS / Linux

# Install dependencies (if not already installed)
pip install -r backend/requirements.txt

# Start FastAPI server (serves API + Mobile Reels UI)
.venv\Scripts\uvicorn.exe app.main:app --app-dir backend --host 0.0.0.0 --port 8000
```
- **Mobile Reels App UI:** Open **http://localhost:8000** (recommended mobile viewport e.g. `393×852` in DevTools)
- **Interactive API Docs:** Open **http://localhost:8000/api/v1/docs**

### 2. Optional: Start Production Infrastructure (Docker)
```bash
docker compose -f infra/docker-compose.yml up -d
```
Provisions **PostgreSQL 16** (`5432`), **Redis 7** (`6379`), **MinIO S3** (`9000` / console `9001`), and **Temporal** (`7233` / UI `8233`).

### 3. Run Flutter App & Tests
`ApiConstants.baseUrl` automatically resolves `localhost:8000` (Web), `10.0.2.2:8000` (Android Emulator), or `127.0.0.1:8000` (Desktop), or can be overridden for physical devices via `--dart-define`:

```bash
cd mobile
flutter pub get
flutter analyze
flutter test

# Run on Chrome or connected device against a custom LAN host:
# flutter run -d chrome --dart-define=API_BASE_URL=http://192.168.1.10:8000/api/v1
```

### 4. Run Backend Test Suite
```bash
.venv\Scripts\python.exe -m pytest -c backend/pytest.ini backend/tests -v
```

---

## 📡 REST API Reference (`/api/v1`)

| Method | Endpoint | Description |
|---|---|---|
| `GET` | `/api/v1/reels/feed` | Fetch `for_you` / `following` Reels feed (auto-seeds demo robotics Reels on empty DB) |
| `POST` | `/api/v1/reels/upload` | Upload video Reel & automatically run OpenCV/MediaPipe Motion Capture |
| `GET` | `/api/v1/reels/{id}/stream` | Stream Reel video with HTTP `206 Partial Content` Byte-Range support |
| `POST` | `/api/v1/reels/{id}/like` | Toggle Like on a Reel and notify creator |
| `POST` | `/api/v1/reels/{id}/save` | Toggle Save/Bookmark on a Reel |
| `GET` / `POST` | `/api/v1/reels/{id}/comments` | List or post comments & replies on a Reel |
| `POST` | `/api/v1/reels/{id}/share` | Record share channel and return shareable link |
| `GET` | `/api/v1/reels/{id}/motion` | Inspect extracted robot motion telemetry, action phases & trajectory sample |
| `GET` | `/api/v1/reels/{id}/motion/download` | Download raw `trajectory.json` for robot imitation learning |
| `GET` | `/api/v1/reels/motion/export` | Export all motion-captured Reels as a LeRobot-ready JSON bundle |
| `GET` / `POST` | `/api/v1/reels/users/{id}/profile` & `/follow` | View public creator profile & toggle Follow |
| `GET` | `/api/v1/reels/notifications/list` | Fetch Likes, Comments, Follows & `MOTION_READY` alerts |
| `POST` | `/api/v1/auth/register` & `/login` & `/refresh` | Contributor authentication, JWT issuance & refresh rotation |
| `GET` | `/api/v1/tasks` | Browse structured robotics capture tasks |
| `POST` | `/api/v1/submissions` & `/uploads` | Structured episode submission & direct-to-S3 presigned workflow |
| `GET` / `POST` | `/api/v1/datasets` & `/{id}/exports` | List & export versioned LeRobot/RLDS datasets |
| `GET` | `/api/v1/health` | Diagnostic health & DB/Redis/S3 readiness probes |

---

## ⚠️ Physical AI Reality & Provenance

Ordinary monocular smartphone RGB video does not inherently provide ground-truth **torque, tactile forces, or metric 3D robot joint states**.

ROBOLENS explicitly distinguishes signal provenance:
1. **Directly Observed:** Raw RGB frames, timestamps, FPS, resolution, and optical pixel trajectories.
2. **AI-Inferred (`AI_GENERATED`):** Optical-flow / MediaPipe pose kinematics, motion readiness scores, and action phase boundaries.
3. **Human-Verified (`HUMAN_VERIFIED`):** Quality-reviewed and manually corrected annotations for training datasets.

---

## 👨‍💻 Author & Project Lead

- **Indrajit Kumar** ([@indrajitkumar23541-a11y](https://github.com/indrajitkumar23541-a11y))
- **Email:** [indrajitkumar23541@gmail.com](mailto:indrajitkumar23541@gmail.com)

---

## 📄 License

This project is licensed under the MIT License - see the [LICENSE](LICENSE) file for details.
