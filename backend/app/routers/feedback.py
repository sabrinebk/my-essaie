from fastapi import APIRouter, Depends, HTTPException

from ..auth import current_user
from ..schemas import ExerciseFeedbackRequest, ExerciseFeedbackResponse
from ..services import rag

router = APIRouter(prefix="/feedback", tags=["feedback"])


@router.post("/exercise", response_model=ExerciseFeedbackResponse)
async def exercise_feedback(req: ExerciseFeedbackRequest, user=Depends(current_user)):
    """Explique POURQUOI l'élève s'est trompé (LLM + RAG sur les règles de grammaire)."""
    try:
        return rag.explain(req)
    except Exception as e:  # LLM indisponible -> l'app affiche la correction locale
        raise HTTPException(503, f"Service IA indisponible : {e}")
