from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field

from .auth import current_user
from .services import llm


router = APIRouter(
    prefix="/generate-lesson",
    tags=["lessons"],
)


class LessonReq(BaseModel):
    level: str = Field(min_length=1, max_length=10)
    unit_id: str = Field(min_length=1, max_length=150)
    module_id: str = Field(min_length=1, max_length=150)
    type: Literal["grammar", "listening", "speaking"]
    topic: str = Field(min_length=1, max_length=300)


def _build_prompt(req: LessonReq) -> tuple[str, str]:
    system = """
You are an expert English teacher and educational content designer.

Generate original English-learning lessons for a CEFR-based application.

STRICT RULES:
- Respect the learner's CEFR level.
- The supplied topic is fixed.
- Never invent, replace, broaden, or change the topic.
- Every example and exercise must directly relate to that topic.
- Explanations and translations must be in French.
- Learning examples and exercise questions must be in English.
- Return only valid JSON, without Markdown.
"""

    common = f"""
LEARNER LEVEL: {req.level}
UNIT ID: {req.unit_id}
MODULE ID: {req.module_id}
MODULE TYPE: {req.type}
REQUIRED TOPIC: {req.topic}

The returned "topic" field must exactly match REQUIRED TOPIC.
"""

    if req.type == "grammar":
        instructions = """
Generate a complete grammar lesson.

Return this JSON structure:
{
  "title": "Short lesson title",
  "topic": "Exact required topic",
  "introduction": "Short introduction in English",
  "rule_title": "Grammar rule title",
  "explanation": "Clear explanation in French",
  "examples": [
    {
      "sentence": "English example",
      "translation": "French translation",
      "explanation": "Short explanation in French"
    }
  ],
  "exercises": [
    {
      "question": "English exercise question",
      "options": ["Option A", "Option B", "Option C"],
      "answer": "One exact option",
      "explanation": "Explanation in French"
    }
  ]
}

Requirements:
- Generate 3 to 5 examples.
- Generate exactly 5 exercises.
- Each exercise must have exactly 3 options.
- Exactly one option must be correct.
- The answer must exactly match one of the options.
- Do not reveal the answer in the question.
- Use varied exercise formats where appropriate.
"""

    elif req.type == "listening":
        instructions = """
Generate a listening comprehension lesson.

Return this JSON structure:
{
  "title": "Short title",
  "topic": "Exact required topic",
  "audio_text": "Natural English listening script",
  "translation": "French translation",
  "questions": [
    {
      "question": "Question in English",
      "options": ["Option A", "Option B", "Option C"],
      "correct_index": 0,
      "explanation": "Explanation in French"
    }
  ]
}

Requirements:
- Generate a natural listening script suitable for the CEFR level.
- Generate exactly 5 questions.
- Each question must have exactly 3 options.
- Only one option must be correct.
- correct_index must be 0, 1, or 2.
"""

    elif req.type == "vocabulary":
        instructions = """
Generate a vocabulary lesson with exercises.

Return this JSON structure:
{
  "title": "Short lesson title",
  "topic": "Exact required topic",
  "introduction": "One short sentence in French",
  "words": [
    {
      "en": "English word or expression",
      "fr": "French translation",
      "ipa": "IPA transcription between slashes",
      "example": "English example sentence containing the exact word",
      "example_fr": "French translation of the example"
    }
  ],
  "exercises": [
    {
      "type": "fill_blank",
      "question": "English sentence with ___ in place of the target word",
      "hint": "French translation of the complete sentence",
      "options": ["word 1", "word 2", "word 3", "word 4"],
      "answer": "One exact option",
      "explanation": "Explanation in French",
      "audio": "The complete English sentence"
    }
  ]
}

Requirements:
- Generate exactly 8 words, all directly related to the required topic and suited to the CEFR level.
- Generate exactly 8 exercises: 4 of type "fill_blank", 2 of type "meaning" and 2 of type "translate".
- "fill_blank": "question" is an English sentence containing exactly one "___"; options are 4 English words from the lesson; "hint" translates the complete sentence into French.
- "meaning": "question" is in French ("Que signifie « ... » ?"); options are 4 French translations; "hint" is an empty string; "audio" is the English word.
- "translate": "question" is in French ("Comment dit-on « ... » en anglais ?"); options are 4 English words from the lesson; "hint" and "audio" are empty strings.
- Each exercise must have exactly 4 different options, exactly one correct, and "answer" must exactly match one option.
- Only the correct option may fit the sentence given its French "hint".
"""

    else:
        instructions = """
Generate a speaking and shadowing lesson.

Return this JSON structure:
{
  "title": "Short title",
  "topic": "Exact required topic",
  "introduction": "Short instruction in English",
  "texts": [
    {
      "text": "English sentence to repeat",
      "translation": "French translation",
      "difficulty": "easy"
    }
  ]
}

Requirements:
- Generate exactly 5 original English sentences.
- All sentences must directly relate to the required topic.
- Use natural expressions suitable for the CEFR level.
- Use difficulty values such as easy, medium, or hard.
"""

    return system, common + instructions


def _validate_content(content: dict, req: LessonReq) -> None:
    if not isinstance(content, dict):
        raise ValueError("The AI response is not a JSON object.")

    if not content.get("title"):
        raise ValueError("Missing lesson title.")

    if content.get("topic", "").strip().casefold() != req.topic.strip().casefold():
        raise ValueError("The generated topic does not match the required topic.")

    if req.type == "grammar":
        if not content.get("rule_title") or not content.get("explanation"):
            raise ValueError("Incomplete grammar lesson.")

        examples = content.get("examples")
        exercises = content.get("exercises")

        if not isinstance(examples, list) or not 3 <= len(examples) <= 5:
            raise ValueError("Grammar lesson must contain 3 to 5 examples.")

        if not isinstance(exercises, list) or len(exercises) != 5:
            raise ValueError("Grammar lesson must contain exactly 5 exercises.")

        for example in examples:
            if not all(example.get(k) for k in ("sentence", "translation", "explanation")):
                raise ValueError("Invalid grammar example.")

        for exercise in exercises:
            options = exercise.get("options")

            if (
                not exercise.get("question")
                or not exercise.get("answer")
                or not exercise.get("explanation")
                or not isinstance(options, list)
                or len(options) != 3
                or exercise["answer"] not in options
            ):
                raise ValueError("Invalid grammar exercise.")

    elif req.type == "listening":
        if not content.get("audio_text"):
            raise ValueError("Missing listening audio text.")

        questions = content.get("questions")

        if not isinstance(questions, list) or len(questions) != 5:
            raise ValueError("Listening lesson must contain exactly 5 questions.")

        for question in questions:
            options = question.get("options", [])
            correct_index = question.get("correct_index")

            if (
                not question.get("question")
                or len(options) != 3
                or not isinstance(correct_index, int)
                or isinstance(correct_index, bool)
                or correct_index not in range(3)
            ):
                raise ValueError("Invalid listening question.")

    elif req.type == "vocabulary":
        words = content.get("words")
        exercises = content.get("exercises")

        if not isinstance(words, list) or len(words) != 8:
            raise ValueError("Vocabulary lesson must contain exactly 8 words.")

        for word in words:
            if not word.get("en") or not word.get("fr") or not word.get("example"):
                raise ValueError("Invalid vocabulary word.")

        if not isinstance(exercises, list) or len(exercises) != 8:
            raise ValueError("Vocabulary lesson must contain exactly 8 exercises.")

        for exercise in exercises:
            options = exercise.get("options")

            if (
                exercise.get("type") not in ("fill_blank", "meaning", "translate")
                or not exercise.get("question")
                or not exercise.get("answer")
                or not exercise.get("explanation")
                or not isinstance(options, list)
                or len(options) != 4
                or len(set(options)) != 4
                or exercise["answer"] not in options
            ):
                raise ValueError("Invalid vocabulary exercise.")

            if exercise["type"] == "fill_blank" and "___" not in exercise["question"]:
                raise ValueError("Fill-in-the-blank exercise without a blank.")

    elif req.type == "speaking":
        texts = content.get("texts")

        if not isinstance(texts, list) or len(texts) != 5:
            raise ValueError("Speaking lesson must contain exactly 5 sentences.")

        for item in texts:
            if not item.get("text") or not item.get("translation"):
                raise ValueError("Invalid speaking sentence.")


@router.post("")
async def generate_lesson(
    req: LessonReq,
    user=Depends(current_user),
):
    try:
        system, user_prompt = _build_prompt(req)

        content = llm.ask_json(
            system=system,
            user=user_prompt,
            max_tokens=4000 if req.type == "vocabulary" else 2500,
        )

        _validate_content(content, req)

        # Return the lesson directly: Flutter expects rule_title,
        # explanation, examples and exercises at the top level.
        return content

    except ValueError as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Invalid AI lesson: {str(exc)}",
        )

    except Exception as exc:
        raise HTTPException(
            status_code=503,
            detail=f"Lesson generation service unavailable: {str(exc)}",
        )