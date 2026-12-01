# Rokkha Mobile (`rokkha_mobile`)

Flutter mobile application for **Rokkha (রক্ষা)** — Bangladesh flood detection, family coordination, real-time Stream Chat, and SOS emergency response.

## Features Implemented

- **Live Flood Map & Forecasts:** Bangladesh-only `flutter_map` view with districts, divisions, rivers, and AI flood forecasts.
- **Family Management & Real-Time Chat (Stream Chat):**
  - Create family groups, join by invite code (`RK-XXXXXX`), send/accept/reject invitations, manage members, and leave groups.
  - 1-on-1 direct messaging and family group chats powered by `stream_chat_flutter`.
  - Share live GPS location in chats.
- **SOS Emergency & "I'M SAFE NOW":**
  - Trigger live SOS from the bottom navbar SOS button, saving to FastAPI + MongoDB and broadcasting an emergency alert to authorized family Stream channels.
  - Persistent red emergency banner on Home and inside relevant family chats (state driven by FastAPI `GET /api/v1/sos/active`).
  - Owner-only **"I'M SAFE NOW"** resolution (`POST /api/v1/sos/{request_id}/resolve`) with confirmation dialog.

## Backend Environment Variables (`Rokkha/Backend/.env`)

Never expose `STREAM_API_SECRET` in Flutter, Next.js, or Git. Configure these on the FastAPI backend:

```env
MONGODB_URI=mongodb://127.0.0.1:27017
MONGODB_DATABASE=climate_shield
STREAM_API_KEY=your_stream_api_key
STREAM_API_SECRET=your_stream_api_secret
```

## Running Locally

1. Start FastAPI backend (`Rokkha/Backend`):
   ```bash
   uvicorn app.main:app --reload --port 8000
   ```
2. Run Flutter mobile app pointing at local or deployed backend:
   ```bash
   flutter pub get
   flutter run --dart-define=ROKKHA_API_URL=http://127.0.0.1:8000/api/v1
   ```
