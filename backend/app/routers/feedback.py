
from fastapi import APIRouter, Depends, HTTPException

from ..auth import current_user
from ..schemas import ExerciseFeedbackRequest, ExerciseFeedbackResponse
from ..services import llm

router = APIRouter(prefix="/feedback", tags=["feedback"])


SYSTEM_PROMPT = """
You are an expert English teacher helping French-speaking learners.

Your task is to explain mistakes in English exercises.

STRICT RULES:
1. Compare the learner's answer with the provided correct answer.
2. Never contradict the provided correct answer.
3. Determine whether the learner's answer is correct.
4. Explain the grammar or vocabulary rule relevant to the exercise.
5. Adapt your explanation to the learner's CEFR level.
6. Use the requested explanation language.
7. Be encouraging, clear and concise.
8. If the answer is incorrect, explain WHY and how to correct it.
9. Do not invent information about the exercise.

Return only a valid JSON object with this exact structure:
{
    "is_correct": true,
    "explanation": "Explanation of the answer.",
    "rule_used": "Name of the relevant rule or null.",
    "tip": "A useful learning tip or null."
}
"""


@router.post(
    "/exercise",
    response_model=ExerciseFeedbackResponse
)
async def exercise_feedback(
    req: ExerciseFeedbackRequest,
    user=Depends(current_user)
):
    """Generate exercise feedback directly using the LLM."""

    try:
        language = "French" if req.language == "fr" else req.language

        user_prompt = f"""
LEARNER LEVEL: {req.level}
EXERCISE TYPE: {req.exercise_type}
TOPIC: {req.topic or "Not specified"}

QUESTION:
{req.question}

LEARNER'S ANSWER:
{req.user_answer}

CORRECT ANSWER:
{req.correct_answer}

EXPLANATION LANGUAGE:
{language}
"""

        result = llm.ask_json(
            system=SYSTEM_PROMPT,
            user=user_prompt,
            max_tokens=700
        )

        result.setdefault("sources", [])

        return ExerciseFeedbackResponse(**result)

    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"AI feedback service unavailable: {str(exc)}"
        )
