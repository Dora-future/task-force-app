# Task Force

Task Force is an assistive task-planning prototype. This repository contains a Flutter client, a FastAPI backend, and a static HTML prototype.

## Features in this prototype

- Local task, calendar, reminder, and mood data in the Flutter client.
- PostgreSQL-backed account registration, login, task sync, and mood logs in the API.
- Planner suggestions that can consider today's scheduled tasks and the latest saved mood for a signed-in user.
- Generic offline planner suggestions when the API is unavailable.
- Static browser screens for the home page, tasks, event planning, settings, and voice notes.

## Requirements

- Flutter SDK compatible with the version in `flutter_voice_stage/pubspec.yaml`.
- Python 3.11 or newer.
- PostgreSQL for account-based storage.

## Start the API

In PowerShell, from the repository root:

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
$env:DATABASE_URL = 'postgresql+asyncpg://taskforce:your-password@localhost:5432/taskforce'
# Optional: configure a model provider key in this shell.
# $env:OPENAI_API_KEY = 'your-provider-key'
uvicorn app:app --reload --port 8000
```

The backend creates its initial tables at startup. For production, use database migrations and managed secrets rather than the example local setup.

## Run the Flutter client

In a second terminal:

```powershell
cd flutter_voice_stage
flutter pub get
flutter run --dart-define=TASK_FORCE_API_URL=http://127.0.0.1:8000
```

For an Android emulator, use `http://10.0.2.2:8000` as the API URL. The Flutter client keeps local data on-device and syncs tasks after sign-in when the API is reachable.

## Run the static prototype

Run `./start-local.ps1` from PowerShell to start the API and static prototype together. Set `DATABASE_URL` in the shell first to enable PostgreSQL accounts. Then open `http://127.0.0.1:5500/home-page.html`.

## Security and limitations

This is a development prototype, not a production-ready account or health-data service. The current bearer token has no refresh or revocation flow, and the API needs HTTPS, rate limits, migrations, backup/retention rules, and security review before real users or sensitive mood data are used. Read [SECURITY.md](SECURITY.md) and [backend/README.md](backend/README.md) before deployment.
