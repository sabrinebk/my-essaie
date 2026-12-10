from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from . import lessons
from .routers import audio, feedback, placement, progress

app = FastAPI(title="Fluiinga AI API", version="1.0.0")

app.add_middleware(
    CORSMiddleware,
    allow_origins=["*"],
    allow_methods=["*"],
    allow_headers=["*"],
)

app.include_router(audio.router)
app.include_router(feedback.router)
app.include_router(placement.router)
app.include_router(progress.router)
app.include_router(lessons.router)


@app.get("/health")
def health():
    return {"status": "ok"}