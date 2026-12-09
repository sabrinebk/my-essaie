from typing import Literal, Optional
from pydantic import BaseModel, Field

Level = Literal["A1", "A2", "B1", "B2", "C1", "C2"]


class WordScore(BaseModel):
    word: str
    status: Literal["correct", "missing", "wrong"]
    heard: Optional[str] = None


class PronunciationResult(BaseModel):
    transcript: str
    reference: str
    score: int = Field(ge=0, le=100)
    words: list[WordScore]
    feedback: str


class ExerciseFeedbackRequest(BaseModel):
    level: Level
    exercise_type: Literal["grammar", "vocabulary", "listening", "quiz"]
    question: str
    user_answer: str
    correct_answer: str
    topic: Optional[str] = None  # ex: "present perfect"
    language: str = "fr"  # langue des explications


class ExerciseFeedbackResponse(BaseModel):
    is_correct: bool
    explanation: str
    rule_used: Optional[str] = None
    tip: Optional[str] = None
    sources: list[str] = []


class PlacementAnswer(BaseModel):
    question_id: str
    level: Level
    correct: bool


class PlacementResult(BaseModel):
    level: Level
    score: int
