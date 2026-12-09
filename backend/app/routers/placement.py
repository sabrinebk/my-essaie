from fastapi import APIRouter, Depends

from ..auth import current_user
from ..schemas import PlacementAnswer, PlacementResult

router = APIRouter(prefix="/placement", tags=["placement"])
LEVELS = ["A1", "A2", "B1", "B2", "C1"]


@router.post("/evaluate", response_model=PlacementResult)
async def evaluate(answers: list[PlacementAnswer], user=Depends(current_user)):
    """Niveau = le plus haut palier réussi à ≥ 60 % (en partant de A1, on s'arrête au premier échec)."""
    reached = "A1"
    for lvl in LEVELS:
        subset = [a for a in answers if a.level == lvl]
        if not subset:
            break
        if sum(a.correct for a in subset) / len(subset) >= 0.6:
            reached = lvl
        else:
            break
    score = round(100 * sum(a.correct for a in answers) / max(len(answers), 1))
    return PlacementResult(level=reached, score=score)
