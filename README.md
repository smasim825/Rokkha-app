<p align="center">
  <img src="assets/images/hero.png" width="100%" alt="Rokkha (রক্ষা) — Climate Shield: Flood Safety & Rescue Coordination Platform for Bangladesh"/>
</p>

# Rokkha (রক্ষা) — Climate Shield: Flood Safety, AI Route Intelligence & Rescue Coordination

<p align="left">
  <img src="assets/images/rokkha-logo.png" height="44" alt="Rokkha Logo"/>
</p>

[![Live Web Portal](https://img.shields.io/badge/Live_Web_Portal-rokkha--app.vercel.app-263B32?style=flat&logo=vercel&logoColor=white)](https://rokkha-app.vercel.app/)
[![Moderator Rescue Panel](https://img.shields.io/badge/Moderator_Panel-rokkha--app.vercel.app%2Frescue-C69A50?style=flat&logo=vercel&logoColor=white)](https://rokkha-app.vercel.app/rescue)
[![FastAPI Backend](https://img.shields.io/badge/Cloud_API-Render_FastAPI-009688?style=flat&logo=fastapi&logoColor=white)](https://rokkha-backend.onrender.com/api/v1/health)
[![Android APK](https://img.shields.io/badge/Android-APK_Release-3DDC84?style=flat&logo=android&logoColor=white)](#local-build--run)

### Tech Stack

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=flat&logo=flutter&logoColor=white)]()
[![Dart](https://img.shields.io/badge/Dart-3.13%2B-0175C2?style=flat&logo=dart&logoColor=white)]()
[![flutter_map](https://img.shields.io/badge/Maps-flutter__map_%2B_OSRM-263B32?style=flat)]()
[![Next.js](https://img.shields.io/badge/Web_%26_Moderator-Next.js-000000?style=flat&logo=next.js&logoColor=white)]()
[![FastAPI](https://img.shields.io/badge/Geospatial_API-FastAPI-009688?style=flat&logo=fastapi&logoColor=white)]()
[![MongoDB Atlas](https://img.shields.io/badge/Database-MongoDB_Atlas-47A248?style=flat&logo=mongodb&logoColor=white)]()
[![Bilingual](https://img.shields.io/badge/Language-EN_%2F_%E0%A6%AC%E0%A6%BE%E0%A6%82%E0%A6%B2%E0%A6%BE-78958A?style=flat)]()

```text
flutter · dart · ios · android · flutter_map · osrm · fastapi · nextjs · mongodb-atlas · sos-coordination · flood-risk · bangladesh
```

### Live Endpoints & Portals

- **Citizen & Map Web Portal:** **[https://rokkha-app.vercel.app/](https://rokkha-app.vercel.app/)**
- **Moderator Rescue Operations Panel:** **[https://rokkha-app.vercel.app/rescue](https://rokkha-app.vercel.app/rescue)**
- **FastAPI Geospatial Backend:** `https://rokkha-backend.onrender.com/api/v1`

---

### Problem Statement & Solution

During floods in Bangladesh, the challenge is not only knowing where the water is rising—it is **coordinating who responds**. Rescue requests arrive across scattered phone calls and social media, field teams lack shared real-time visibility, some areas receive duplicate help while remote pockets are missed, and moderators struggle to track which requests are handled.

**Rokkha (রক্ষা) — Climate Shield** connects communities, moderators, and field rescue teams through **three synchronized interfaces**:
1. **Citizen / Victim Mobile App (iOS & Android):** Bilingual (**EN / বাংলা**) flood-risk dashboard, interactive district/place map, flood-aware shelter routing, private Family Group SOS alerts, 5-second countdown & Shake-to-SOS, live Rescue Team status bar, and **Offline SMS SOS** fallback (`+880 1775-987849`).
2. **Moderator Rescue Panel ([rokkha-app.vercel.app/rescue](https://rokkha-app.vercel.app/rescue)):** Centralized emergency request queue backed by MongoDB Atlas (`emergency_requests`) to inspect GPS coordinates and assign rescue teams (`team_alpha`, `team_beta`, `team_gamma`).
3. **Rescuer Field Responder App (Mobile):** Dedicated 4-tab responder interface (**Missions**, **Operations Map**, **Field Reports**, **Team & Readiness**) to receive assignments, view up to 6 ranked routes to the victim, update mission status (`assigned` → `in_progress` → `completed`), and submit offline-capable field reports (`PENDING_SYNC`).

---

## 📱 App Interface & Visual Tour

### 1. Citizen / Victim Portal
| 🚀 Sign In & Landing | 🏠 Home & Active SOS | 🗺️ Flood Risk & Map | 💬 Family SOS Alerts | 🏥 Shelters & Aid |
|:---:|:---:|:---:|:---:|:---:|
| <img src="assets/images/for%20readme/mockup_landing.png" width="175" height="357" alt="Landing & Sign In"/> | <img src="assets/images/for%20readme/mockup_home.png" width="175" height="357" alt="Home Dashboard & Active SOS"/> | <img src="assets/images/for%20readme/mockup_map.png" width="175" height="357" alt="Flood Risk & OSRM Map"/> | <img src="assets/images/for%20readme/mockup_chat.png" width="175" height="357" alt="Family Group SOS Alert"/> | <img src="assets/images/for%20readme/mockup_shelters.png" width="175" height="357" alt="Shelters & Emergency Hotlines"/> |
| *Guest, Citizen & Rescue Login* | *Forecast, Offline SMS & SOS* | *District risk & OSRM routes* | *Full-red SOS group alert* | *Nearest shelters & 999 / 102* |

### 2. Rescuer Field Responder Portal
| 📋 Missions & Dispatch | 🧭 Operations Map | 📡 Field Reports | 👥 Team & Readiness |
|:---:|:---:|:---:|:---:|
| <img src="assets/images/for%20readme/mockup_rescuer_missions.png" width="210" height="429" alt="Rescuer Missions"/> | <img src="assets/images/for%20readme/mockup_rescuer_map.png" width="210" height="429" alt="Rescuer Operations Map"/> | <img src="assets/images/for%20readme/mockup_rescuer_reports.png" width="210" height="429" alt="Field Reports"/> | <img src="assets/images/for%20readme/mockup_rescuer_team.png" width="210" height="429" alt="Team & Readiness"/> |
| *Assigned requests & `Start Rescue`* | *Up to 6 paths to victim* | *Hazard reports & `PENDING_SYNC`* | *Status, gear & GPS sharing* |

---

## 🔄 End-to-End 3-Portal Coordination Flow

```text
[Victim Mobile App]                 [Web Moderator Panel]                 [Rescuer Mobile App]
  Tap SOS (5s countdown)              https://rokkha-app.vercel.app/rescue  Rescue Team Alpha
         │                                       │                                   │
         ├── POST /api/emergency-requests ──────▶│                                   │
         │   (GPS lat/lng + phone + district)    │                                   │
         │                                       ├── Assign Team Alpha ─────────────▶│
         │                                       │                                   ├── Tap Refresh
         │                                       │                                   ├── Start Rescue (in_progress)
         │◀── Victim taps Refresh ───────────────┤◀── PATCH status: in_progress ─────┤   + Open Operations Map
         │    Shows "Rescue Team Alpha" bar      │                                   │
         ├── Tap "I'M SAFE NOW" / Complete ─────▶├── Status: completed ─────────────▶│
```

---

## 🧭 Flood-Aware Route Engine (`OptimalRouteEngine`)

Rokkha's route engine (`lib/data/services/optimal_route_engine.dart`) computes safe evacuation and rescue paths in three stages:
1. **Candidate Generation:** Queries **OSRM** (`router.project-osrm.org`) for up to 3 driving alternatives plus lateral via-point variations (up to 6 real street-following routes), with an automatic offline corridor graph (`buildCorridorGraph` + bounded DFS, `maxHops = 6`) fallback when OSRM is unreachable.
2. **Flood & Vehicle Filtering (`_evaluateEdge`):** Filters segments against water depth, flooded-road blocks (`> 0.25 m`), high-risk segments (`risk ≥ 4.5`), boat availability, and per-mode depth limits (`walk`/`rickshaw` ≤ `0.45 m`, `4×4` ≤ `0.75 m`, `rescue_truck` ≤ `0.95 m`), applying flood-slowdown penalties (`1 + effectiveDepth * 0.5`).
3. **Strategy Ranking:** Ranks valid paths by **Best Distance** (lowest `totalKm`, tie-break `totalRisk`) or **Least Risk Level** (lowest `totalRisk`, tie-break `totalKm`).

---

## 📁 Repository Structure

```text
rokkha_mobile/
├── assets/
│   ├── data/                          # Offline district, forecast & safety data
│   ├── geo/                           # Bangladesh 64-district GeoJSON boundaries
│   ├── hero.png                       # Bangladesh 3D flood-risk hero artwork
│   └── rokkha-logo.png                # Rokkha shield logo
├── lib/
│   ├── core/                          # API config, Rokkha theme (#263B32 / #FAFAF7), EN/BN i18n
│   ├── data/
│   │   ├── models/                    # Auth, EmergencyRequest, FamilyChat, Geospatial, Predictions
│   │   └── services/                  # OptimalRouteEngine, LocationService, EmergencyRequestService, FamilyChatService
│   ├── features/rescuer/              # Dedicated 4-tab Rescuer Portal (Missions, Map, Reports, Team)
│   ├── state/                         # AppState provider (SOS lifecycle, family groups, GPS)
│   ├── ui/                            # Citizen Home, Map, Family Chat, Shelters, Account & SOS widgets
│   └── main.dart
├── test/                              # Unit & widget tests (widget_test.dart, shake_sos_test.dart)
└── pubspec.yaml
```

---

## 🛠️ Local Build & Run

```bash
# Install dependencies
flutter pub get

# Analyze and run tests
flutter analyze
flutter test

# Run on iOS / Android with live Moderator API
flutter run \
  --dart-define=EMERGENCY_API_URL=<MODERATOR_API_URL> \
  --dart-define=ROKKHA_API_URL=https://rokkha-backend.onrender.com/api/v1

# Build release Android APK
flutter build apk --release \
  --dart-define=EMERGENCY_API_URL=<MODERATOR_API_URL>
```
