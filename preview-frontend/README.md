# Rokkha Mobile — Web UI Preview (No Flutter Required)

This branch (`mobile-web-preview`) includes a standalone **React + Vite + Tailwind** mobile preview in `preview-frontend/` so frontend teammates can view and edit all mobile app screens directly in the browser without installing Flutter or Dart.

## Quick Start

```bash
cd preview-frontend
npm install
npm run dev
```

Open **http://localhost:3000** in your browser. *(Port `3000` is required so the hosted Rokkha backend allows CORS requests.)*

## Where to Edit UI
- `src/components/TopBar.jsx` — Top header (Rokkha logo, EN/BN toggle, Settings)
- `src/components/BottomNav.jsx` — Curved-notch bottom navbar + centered SOS button
- `src/pages/HomePage.jsx` — Hero, action pills, nationwide situation, date bar, emergency hotlines
- `src/pages/MapPage.jsx` — District flood risk map & 90m spot check
- `src/pages/SheltersPage.jsx` — Nearest shelters & emergency contacts
- `src/pages/AccountPage.jsx` — Sign in / Register UI
