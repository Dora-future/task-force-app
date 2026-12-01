# Task Force AI and automation API

This small FastAPI service provides the first integration seam for the static prototype and the planned Flutter client.

## PostgreSQL accounts and persistence

Set `DATABASE_URL` (see `.env.example`) and install `requirements.txt`. PostgreSQL tables for users, tasks, and mood logs are created when the API starts. Use a dedicated database and strong unique credentials. The async PostgreSQL driver is `asyncpg`.

- `POST /auth/register` with `{ "username": "...", "password": "at least 10 characters" }` creates a unique, case-insensitive username and returns a bearer token. Passwords are Argon2-hashed.
- `POST /auth/login` returns the same account token after password verification. A repeated username cannot create a second account.
- Authenticated `GET /tasks` and `PUT /tasks` persist a user's tasks across devices and sessions.
- Authenticated `POST /moods` stores a mood check-in. Authenticated `POST /planner/suggestions` checks today's incomplete scheduled tasks and the latest mood before generating suggestions. Without a token, the planner gives generic fallback suggestions and does not access account data.

Send `Authorization: Bearer <token>` to authenticated routes. This starter uses long-lived bearer tokens without revocation, refresh, rate limits, or account recovery. Put the API behind HTTPS and add session lifecycle controls before production use. Users' mood logs are sensitive personal data: restrict access, define retention/deletion, and do not expose the database publicly. The Flutter client keeps a local task cache and syncs the signed-in user's tasks when the API is reachable.

## Run locally

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
# Configure PostgreSQL before launch (example only; use your own credentials).
$env:DATABASE_URL = 'postgresql+asyncpg://taskforce:password@localhost:5432/taskforce'
# Optional: set secrets only in this shell; app.py reads process environment.
$env:OPENAI_API_KEY = 'your-provider-key'
$env:OPENAI_MODEL = 'your-enabled-model'
uvicorn app:app --reload --port 8000
```

For Flutter, start the backend and launch with `flutter run --dart-define=TASK_FORCE_API_URL=http://127.0.0.1:8000` (Android emulator users may need `http://10.0.2.2:8000`).

Alternatively, from the workspace root run `./start-local.ps1 -InstallDependencies`; it starts both the API and static prototype and opens the home page.

`.env.example` documents configuration names only. The app does not load `.env` automatically; if you prefer a `.env` file, add an explicit dotenv loader and keep the real file out of version control.

`GET /health` reports service and model configuration. `POST /breakdown` accepts `{ "task": "Prepare for my appointment", "maxSteps": 5 }` and returns editable suggestions. If no model key is configured or the provider is unavailable, it returns a simple local fallback. `POST /automation/proposals` creates a proposal with `awaiting_confirmation` status; it never executes a reminder, calendar event, or task action.

## Integration contract

The browser demo can use the endpoint URL from **Settings → AI and automations**. The endpoint must accept JSON `{ "task": string, "operation": "breakdown", "maxSteps": number }` and return `{ "steps": string[] }`. The API's additional `source` and `message` fields are safe to ignore. For production, add user authentication, per-user authorization, rate limits, provider spend limits, audit storage, and a calendar/reminder adapter with an explicit authenticated approval endpoint and idempotency before enabling external actions. Keep task content and provider credentials out of ordinary logs.
