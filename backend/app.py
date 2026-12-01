"""Task Force API: AI suggestions and confirmation-first automation proposals."""
from __future__ import annotations

import json
import os
import re
import uuid
from datetime import date, datetime, timezone
from typing import Literal

import httpx
from fastapi import Depends, FastAPI, Header, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from pydantic import BaseModel, Field, ConfigDict
from pwdlib import PasswordHash
from sqlalchemy import DateTime, ForeignKey, Integer, String, Text, select
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy.orm import DeclarativeBase, Mapped, mapped_column

app = FastAPI(title="Task Force API", version="0.1.0")
origins = [item.strip() for item in os.getenv("TASK_FORCE_CORS_ORIGINS", "http://localhost:5500,http://127.0.0.1:5500,http://localhost:8000,http://127.0.0.1:8000").split(",") if item.strip()]
app.add_middleware(CORSMiddleware, allow_origins=origins, allow_methods=["GET", "POST", "PUT", "OPTIONS"], allow_headers=["Content-Type", "Authorization"])

DATABASE_URL = os.getenv("DATABASE_URL", "").replace("postgresql://", "postgresql+asyncpg://", 1)
engine = create_async_engine(DATABASE_URL, pool_pre_ping=True) if DATABASE_URL else None
SessionLocal = async_sessionmaker(engine, expire_on_commit=False) if engine else None
password_hash = PasswordHash.recommended()


class Base(DeclarativeBase):
    pass


class User(Base):
    __tablename__ = "users"
    id: Mapped[str] = mapped_column(String(36), primary_key=True, default=lambda: str(uuid.uuid4()))
    username: Mapped[str] = mapped_column(String(40), unique=True, index=True)
    password_hash: Mapped[str] = mapped_column(String(255))
    token: Mapped[str] = mapped_column(String(64), unique=True, index=True, default=lambda: uuid.uuid4().hex + uuid.uuid4().hex)


class Task(Base):
    __tablename__ = "tasks"
    id: Mapped[str] = mapped_column(String(100), primary_key=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    name: Mapped[str] = mapped_column(String(500))
    notes: Mapped[str] = mapped_column(Text, default="")
    due_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    is_complete: Mapped[bool] = mapped_column(default=False)


class MoodLog(Base):
    __tablename__ = "mood_logs"
    id: Mapped[int] = mapped_column(Integer, primary_key=True, autoincrement=True)
    user_id: Mapped[str] = mapped_column(ForeignKey("users.id", ondelete="CASCADE"), index=True)
    mood: Mapped[str] = mapped_column(String(40))
    note: Mapped[str] = mapped_column(String(1000), default="")
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=lambda: datetime.now(timezone.utc), index=True)


async def get_db():
    if SessionLocal is None:
        raise HTTPException(status_code=503, detail="PostgreSQL is not configured. Set DATABASE_URL.")
    async with SessionLocal() as session:
        yield session


async def current_user(authorization: str | None = Header(default=None), db: AsyncSession = Depends(get_db)) -> User:
    token = authorization.removeprefix("Bearer ") if authorization else ""
    user = await db.scalar(select(User).where(User.token == token))
    if user is None:
        raise HTTPException(status_code=401, detail="Sign in to access this data.")
    return user


@app.on_event("startup")
async def create_tables() -> None:
    if engine is not None:
        async with engine.begin() as connection:
            await connection.run_sync(Base.metadata.create_all)


@app.on_event("shutdown")
async def close_database() -> None:
    if engine is not None:
        await engine.dispose()


class BreakdownRequest(BaseModel):
    task: str = Field(min_length=3, max_length=500)
    max_steps: int = Field(default=5, ge=2, le=8, alias="maxSteps")


class BreakdownResponse(BaseModel):
    steps: list[str]
    source: Literal["model", "local-fallback"]
    message: str


class ProposalRequest(BaseModel):
    kind: Literal["reminder", "calendar_event", "task"]
    title: str = Field(min_length=1, max_length=160)
    details: str = Field(default="", max_length=500)
    starts_at: datetime | None = Field(default=None, alias="startsAt")


class AutomationProposal(BaseModel):
    id: str
    status: Literal["awaiting_confirmation"] = "awaiting_confirmation"
    requires_confirmation: bool = Field(default=True, alias="requiresConfirmation")
    kind: Literal["reminder", "calendar_event", "task"]
    title: str
    details: str
    starts_at: datetime | None = Field(default=None, alias="startsAt")
    created_at: datetime = Field(alias="createdAt")


class DecisionRequest(BaseModel):
    text: str = Field(min_length=2, max_length=1000)


class DecisionResponse(BaseModel):
    intent: Literal["task", "reminder", "calendar_event", "note", "unclear"]
    confidence: float
    rationale: str
    requires_confirmation: bool = Field(default=True, alias="requiresConfirmation")
    proposal: AutomationProposal | None


class AccountRequest(BaseModel):
    username: str = Field(min_length=3, max_length=40, pattern=r"^[A-Za-z0-9_.-]+$")
    password: str = Field(min_length=10, max_length=200)


class AccountResponse(BaseModel):
    username: str
    token: str


class TaskPayload(BaseModel):
    model_config = ConfigDict(populate_by_name=True)
    id: str = Field(min_length=1, max_length=100)
    name: str = Field(min_length=1, max_length=500)
    notes: str = Field(default="", max_length=5000)
    due_at: datetime | None = Field(default=None, alias="dueAt")
    is_complete: bool = Field(default=False, alias="isComplete")


class MoodPayload(BaseModel):
    mood: str = Field(min_length=1, max_length=40)
    note: str = Field(default="", max_length=1000)


class PlannerPayload(BaseModel):
    task: str = Field(min_length=3, max_length=500)
    max_steps: int = Field(default=5, ge=2, le=8, alias="maxSteps")


def fallback_steps(task: str, limit: int) -> list[str]:
    clean = re.sub(r"^(i need to |i have to |need to |to )", "", task.strip(), flags=re.I).rstrip(".!?")
    pieces = re.split(r"\s+(?:and then|then|and)\s+", clean, flags=re.I)
    if len(pieces) > 1:
        return [f"Spend a few minutes on: {part.strip()}" for part in pieces[:limit]]
    return [f"Gather what you need for {clean}", f"Start the first small part of {clean}", "Pause and decide whether you want to continue"][:limit]


async def model_steps(task: str, limit: int) -> list[str] | None:
    api_key = os.getenv("OPENAI_API_KEY")
    if not api_key:
        return None
    endpoint = os.getenv("OPENAI_BASE_URL", "https://api.openai.com/v1").rstrip("/") + "/chat/completions"
    model = os.getenv("OPENAI_MODEL", "gpt-4o-mini")
    payload = {
        "model": model,
        "temperature": 0.3,
        "messages": [
            {"role": "system", "content": f"Break the user's task into at most {limit} kind, concrete, low-pressure steps. Return only JSON: {{\"steps\":[\"...\"]}}. Do not infer deadlines or create actions."},
            {"role": "user", "content": task},
        ],
        "response_format": {"type": "json_object"},
    }
    async with httpx.AsyncClient(timeout=httpx.Timeout(20.0)) as client:
        response = await client.post(endpoint, headers={"Authorization": f"Bearer {api_key}"}, json=payload)
        response.raise_for_status()
    content = response.json()["choices"][0]["message"]["content"]
    parsed = json.loads(content)
    raw = parsed.get("steps", [])
    if not isinstance(raw, list):
        return None
    steps = [str(step).strip()[:180] for step in raw if isinstance(step, str) and step.strip()]
    return steps[:limit] or None


@app.get("/health")
async def health() -> dict[str, str]:
    return {"status": "ok", "ai": "configured" if os.getenv("OPENAI_API_KEY") else "local-fallback", "database": "postgresql" if engine else "unconfigured"}


@app.post("/auth/register", response_model=AccountResponse, status_code=201)
async def register(request: AccountRequest, db: AsyncSession = Depends(get_db)) -> AccountResponse:
    username = request.username.strip().lower()
    if await db.scalar(select(User).where(User.username == username)):
        raise HTTPException(status_code=409, detail="That username is already registered.")
    user = User(username=username, password_hash=password_hash.hash(request.password))
    db.add(user)
    await db.commit()
    return AccountResponse(username=user.username, token=user.token)


@app.post("/auth/login", response_model=AccountResponse)
async def login(request: AccountRequest, db: AsyncSession = Depends(get_db)) -> AccountResponse:
    username = request.username.strip().lower()
    user = await db.scalar(select(User).where(User.username == username))
    if user is None or not password_hash.verify(request.password, user.password_hash):
        raise HTTPException(status_code=401, detail="Username or password is incorrect.")
    return AccountResponse(username=user.username, token=user.token)


@app.get("/tasks")
async def get_tasks(user: User = Depends(current_user), db: AsyncSession = Depends(get_db)) -> list[dict]:
    tasks = (await db.scalars(select(Task).where(Task.user_id == user.id))).all()
    return [{"id": task.id, "name": task.name, "notes": task.notes, "dueAt": task.due_at.isoformat() if task.due_at else None, "isComplete": task.is_complete} for task in tasks]


@app.put("/tasks")
async def put_tasks(payload: list[TaskPayload], user: User = Depends(current_user), db: AsyncSession = Depends(get_db)) -> dict[str, int]:
    current = (await db.scalars(select(Task).where(Task.user_id == user.id))).all()
    for task in current:
        await db.delete(task)
    for item in payload:
        db.add(Task(id=item.id, user_id=user.id, name=item.name.strip(), notes=item.notes, due_at=item.due_at, is_complete=item.is_complete))
    await db.commit()
    return {"saved": len(payload)}


@app.post("/moods", status_code=201)
async def add_mood(payload: MoodPayload, user: User = Depends(current_user), db: AsyncSession = Depends(get_db)) -> dict[str, str]:
    db.add(MoodLog(user_id=user.id, mood=payload.mood.strip(), note=payload.note.strip()))
    await db.commit()
    return {"status": "saved"}


async def planner_context(db: AsyncSession, user: User) -> tuple[list[Task], MoodLog | None]:
    today = date.today()
    tasks = (await db.scalars(select(Task).where(Task.user_id == user.id, Task.is_complete.is_(False)))).all()
    todays = [t for t in tasks if t.due_at is not None and t.due_at.date() == today]
    mood = await db.scalar(select(MoodLog).where(MoodLog.user_id == user.id).order_by(MoodLog.created_at.desc()).limit(1))
    return todays, mood


@app.post("/planner/suggestions")
async def planner_suggestions(payload: PlannerPayload, authorization: str | None = Header(default=None), db: AsyncSession = Depends(get_db)) -> dict:
    if not authorization:
        return {"steps": fallback_steps(payload.task, payload.max_steps), "todayTasks": [], "mood": None, "source": "local-fallback"}
    user = await current_user(authorization, db)
    todays, mood = await planner_context(db, user)
    context = "Today's scheduled tasks: " + ("; ".join(t.name for t in todays) if todays else "none")
    if mood:
        context += f". Latest mood: {mood.mood}" + (f" ({mood.note})" if mood.note else "")
    combined = f"{payload.task}. Consider this context gently and make suggestions that fit: {context}. Keep the user in control."
    steps = await model_steps(combined, payload.max_steps)
    if not steps:
        steps = fallback_steps(payload.task, payload.max_steps)
        if mood and mood.mood.lower() in {"low", "sad", "stressed", "overwhelmed", "anxious", "tired"}:
            steps = ["Choose one small, manageable step and take it at your own pace", *steps[:payload.max_steps - 1]]
    return {"steps": steps, "todayTasks": [t.name for t in todays], "mood": mood.mood if mood else None, "source": "model" if os.getenv("OPENAI_API_KEY") else "local-fallback"}


@app.post("/breakdown", response_model=BreakdownResponse)
async def breakdown(request: BreakdownRequest) -> BreakdownResponse:
    task = request.task.strip()
    try:
        steps = await model_steps(task, request.max_steps)
        if steps:
            return BreakdownResponse(steps=steps, source="model", message="AI suggestions are ready for you to review and edit.")
    except (httpx.HTTPError, KeyError, ValueError, TypeError):
        pass
    return BreakdownResponse(steps=fallback_steps(task, request.max_steps), source="local-fallback", message="The AI service was unavailable, so these simple suggestions were created locally.")


@app.post("/automation/proposals", response_model=AutomationProposal)
async def propose_automation(request: ProposalRequest) -> AutomationProposal:
    """Create a proposal only. A connected adapter must execute after authenticated approval."""
    return AutomationProposal(id=str(uuid.uuid4()), kind=request.kind, title=request.title.strip(), details=request.details.strip(), starts_at=request.starts_at, created_at=datetime.now(timezone.utc))


@app.post("/decision", response_model=DecisionResponse)
async def decide(request: DecisionRequest) -> DecisionResponse:
    """A narrow, explainable first decision engine; it proposes but never executes."""
    text = request.text.strip()
    lower = text.lower()
    if any(word in lower for word in ("remind me", "reminder", "don't forget", "dont forget")):
        intent, kind, rationale = "reminder", "reminder", "Reminder language detected. Confirm the timing before scheduling."
    elif any(word in lower for word in ("meeting", "appointment", "calendar", "event")) or re.search(r"\bat\s+\d", lower):
        intent, kind, rationale = "calendar_event", "calendar_event", "Possible event language detected. Confirm the date and time."
    elif any(word in lower for word in ("note", "idea", "remember this")):
        return DecisionResponse(intent="note", confidence=0.78, rationale="This sounds like information to capture as a note.", proposal=None)
    elif any(word in lower for word in ("need to", "have to", "task", "finish", "complete", "do ")):
        intent, kind, rationale = "task", "task", "Action language detected. Review the task wording before adding it."
    else:
        return DecisionResponse(intent="unclear", confidence=0.25, rationale="I could not confidently choose an action. Please clarify or capture this as a note.", proposal=None)
    proposal = AutomationProposal(id=str(uuid.uuid4()), kind=kind, title=text[:160], details="Created from a decision-engine suggestion; review and edit before approval.", created_at=datetime.now(timezone.utc))
    return DecisionResponse(intent=intent, confidence=0.7, rationale=rationale, proposal=proposal)
