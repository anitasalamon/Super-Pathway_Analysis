import logging
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
from sqlalchemy import text

from app.database import async_session, engine, Base
from app.routers import auth, users, scans, analysis, audit, geo, counts, demo
from app.seed import seed_admin

logging.basicConfig(
    level=logging.INFO,
    format="%(asctime)s %(levelname)s %(name)s: %(message)s",
)


@asynccontextmanager
async def lifespan(app: FastAPI):
    # Create tables on startup (dev convenience; Alembic for production)
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.create_all)
        # create_all doesn't ALTER existing tables — add columns introduced after
        # a table already exists. Idempotent (Postgres IF NOT EXISTS).
        await conn.execute(
            text("ALTER TABLE analysis_jobs ADD COLUMN IF NOT EXISTS label VARCHAR(500)")
        )

    async with async_session() as db:
        await seed_admin(db)

    yield


app = FastAPI(
    title="Super-Pathway Analysis API",
    version="2.0.0",
    lifespan=lifespan,
)

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(auth.router)
app.include_router(users.router)
app.include_router(scans.router)
app.include_router(analysis.router)
app.include_router(audit.router)
app.include_router(geo.router)
app.include_router(counts.router)
app.include_router(demo.router)


@app.get("/health")
async def health():
    return {"status": "ok"}
