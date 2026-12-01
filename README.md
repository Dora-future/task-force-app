# Task Force App

Task Force is a Flutter task-planning app with a FastAPI backend and PostgreSQL storage. The Flutter app is at the repository root. The backend and earlier browser prototype are retained alongside it.

## Components

- Flutter client: task, calendar, reminder, mood, planner, and voice-note screens.
- FastAPI backend in `backend/`: PostgreSQL-backed accounts, tasks, mood logs, and planner suggestions.
- Neon: managed PostgreSQL for the backend when `DATABASE_URL` is configured.

The current Flutter client stores app data locally. Backend account sync from the Flutter client is a separate integration step.

## Run the Flutter app

```powershell
flutter pub get
flutter run
```

## Run the PostgreSQL backend

Use Python 3.11 or newer. From the repository root, create the environment and install dependencies:

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
```

For a local PostgreSQL database, set `DATABASE_URL` in the shell. To use the Neon value saved by `neon deploy` in the repository's ignored `.env.local`, load it without printing it:

```powershell
$line = Get-Content ..\.env.local | Where-Object { $_ -match '^DATABASE_URL=' } | Select-Object -First 1
$env:DATABASE_URL = ($line -split '=', 2)[1].Trim('"').Trim("'")
uvicorn app:app --reload --port 8000
```

The app backend uses SQLAlchemy with `asyncpg`. The database tables are initialized when the API starts. For production, use migrations, managed secrets, HTTPS, and backups.

## Earlier browser prototype

`home-page.html`, `task-management.html`, `event-planner.html`, `settings-page.html`, `security-page.html`, and `voice-notes.html` are the earlier static prototype. `start-local.ps1` starts that prototype with the API.

See [backend/README.md](backend/README.md) and [SECURITY.md](SECURITY.md) for backend setup and security notes. Keep `.env.local` and all database credentials private; `.env*` files are excluded from Git.
