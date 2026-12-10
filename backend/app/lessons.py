from __future__ import annotations

import hashlib
import json
import re
from concurrent.futures import ThreadPoolExecutor
from datetime import datetime, timezone
from typing import Literal

from fastapi import APIRouter, BackgroundTasks, Depends, HTTPException
from firebase_admin import firestore
from pydantic import BaseModel, Field, field_validator

from .auth import current_user
from .config import settings
from .services import llm
from .services.lesson_store import db as firestore_db, module_ref, private_exercise_ref


router = APIRouter(prefix="/generate-lesson", tags=["lessons"])

_LEVEL_RANK = {"A1": 1, "A2": 2, "B1": 3, "B2": 4, "C1": 5, "C2": 6}


def _assert_learning_access(
    database,
    uid: str,
    level: str,
    unit_id: str,
    module_id: str | None = None,
) -> None:
    """Reject lesson API access to levels/units/modules not yet unlocked."""
    # Local development can intentionally run without Firebase Auth.
    if settings.disable_auth:
        return

    level = level.upper()
    rank = _LEVEL_RANK.get(level)
    if rank is None:
        raise HTTPException(status_code=400, detail="Invalid CEFR level.")

    profile_snapshot = database.collection("users").document(uid).get()
    profile = profile_snapshot.to_dict() or {}
    placement = str(profile.get("level") or "").upper()
    placement_rank = _LEVEL_RANK.get(placement)
    if placement_rank is None:
        raise HTTPException(status_code=403, detail="Complete the placement test first.")

    completed_modules = set(profile.get("completedModules") or [])

    def module_key(level_name: str, unit_name: str, module_name: str) -> str:
        return f"{level_name}/{unit_name}/{module_name}"

    if rank > placement_rank:
        previous_level = next(name for name, value in _LEVEL_RANK.items() if value == rank - 1)
        previous_units = list(
            database.collection("levels").document(previous_level)
            .collection("units").stream()
        )
        profile_snapshot = database.collection("users").document(uid).get()
        profile = profile_snapshot.to_dict() or {}
        completed_modules = set(profile.get("completedModules") or [])
        completed_level_quizzes = {
            str(value).upper() for value in (profile.get("completedLevelQuizzes") or [])
        }
        quiz_results = profile.get("levelQuizResults")
        previous_result = quiz_results.get(previous_level) if isinstance(quiz_results, dict) else None
        previous_percentage = (
            previous_result.get("percentage")
            if isinstance(previous_result, dict) else None
        )
        try:
            previous_percentage = float(previous_percentage)
        except (TypeError, ValueError):
            previous_percentage = 0
        previous_level_units_done = True
        for unit_doc in previous_units:
            module_docs = list(
                unit_doc.reference.collection("modules").stream()
            )
            if (
                not module_docs
                or any(
                    module_key(previous_level, unit_doc.id, module_doc.id) not in completed_modules
                    for module_doc in module_docs
                )
            ):
                previous_level_units_done = False
                break
        if (
            not previous_units
            or not previous_level_units_done
            or previous_level not in completed_level_quizzes
            or previous_percentage < 70
        ):
            raise HTTPException(status_code=403, detail="Complete the previous level and its final quiz first.")

    units = list(
        database.collection("levels").document(level)
        .collection("units").stream()
    )
    units.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))
    unit_index = next((i for i, doc in enumerate(units) if doc.id == unit_id), -1)
    if unit_index < 0:
        raise HTTPException(status_code=404, detail="Unit not found.")

    if rank >= placement_rank and unit_index > 0:
        previous_unit_id = units[unit_index - 1].id
        previous_module_docs = list(
            database.collection("levels").document(level)
            .collection("units").document(previous_unit_id)
            .collection("modules").stream()
        )
        if (
            not previous_module_docs
            or any(
                module_key(level, previous_unit_id, module_doc.id) not in completed_modules
                for module_doc in previous_module_docs
            )
        ):
            raise HTTPException(status_code=403, detail="This unit is locked.")

    if module_id is None:
        return

    modules = list(
        database.collection("levels").document(level)
        .collection("units").document(unit_id).collection("modules").stream()
    )
    modules.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))
    module_index = next((i for i, doc in enumerate(modules) if doc.id == module_id), -1)
    if module_index < 0:
        raise HTTPException(status_code=404, detail="Module not found.")

    if rank >= placement_rank and module_index > 0:
        previous_module_id = modules[module_index - 1].id
        if module_key(level, unit_id, previous_module_id) not in completed_modules:
            raise HTTPException(status_code=403, detail="This module is locked.")




class LessonReq(BaseModel):
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"]
    unit_id: str = Field(min_length=1, max_length=150)
    module_id: str = Field(min_length=1, max_length=150)
    type: Literal["grammar", "listening", "speaking", "vocabulary"]
    topic: str = Field(min_length=1, max_length=300)

    @field_validator("unit_id", "module_id")
    @classmethod
    def safe_document_id(cls, value: str) -> str:
        if "/" in value or value in {".", ".."}:
            raise ValueError("Invalid Firestore document ID")
        return value.strip()


class PrefetchUnitReq(BaseModel):
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"]
    unit_id: str = Field(min_length=1, max_length=150)

    @field_validator("unit_id")
    @classmethod
    def safe_document_id(cls, value: str) -> str:
        if "/" in value or value in {".", ".."}:
            raise ValueError("Invalid Firestore document ID")
        return value.strip()


class PersonalizedExercisesReq(BaseModel):
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"]
    unit_id: str = Field(min_length=1, max_length=150)
    module_id: str = Field(min_length=1, max_length=150)
    type: Literal["grammar", "vocabulary", "listening"]
    topic: str = Field(min_length=1, max_length=300)
    lesson: dict = Field(default_factory=dict)

    @field_validator("unit_id", "module_id")
    @classmethod
    def safe_document_id(cls, value: str) -> str:
        if "/" in value or value in {".", ".."}:
            raise ValueError("Invalid Firestore document ID")
        return value.strip()


def _is_fresh(timestamp) -> bool:
    if timestamp is None:
        return False
    try:
        age = datetime.now(timezone.utc).timestamp() - timestamp.timestamp()
        return age < settings.lesson_job_stale_seconds
    except (AttributeError, TypeError, ValueError):
        return False


def _claim_job(ref, status_field: str, updated_field: str, is_ready) -> tuple[str, bool]:
    """Atomically claim a queued job so two students do not generate the same shared lesson."""
    database = firestore_db()
    transaction = database.transaction()

    @firestore.transactional
    def claim(transaction):
        snapshot = ref.get(transaction=transaction)
        data = snapshot.to_dict() or {}

        if is_ready(data):
            return "ready", False

        status = data.get(status_field)
        updated = data.get(updated_field)
        if status in {"queued", "processing"} and _is_fresh(updated):
            return status, False

        transaction.set(
            ref,
            {
                status_field: "queued",
                updated_field: firestore.SERVER_TIMESTAMP,
                "generationError": None,
            },
            merge=True,
        )
        return "queued", True

    return claim(transaction)


def _lesson_content_version(req: LessonReq) -> int:
    # Keep the revised days/months listening lesson on its own cache revision.
    if (
        req.level.upper() == "A1"
        and req.unit_id.upper() == "A1_U1"
        and req.module_id.upper() == "A1_U1_M3"
        and req.type == "listening"
    ):
        return settings.lesson_content_version + 3

    # Cache revision is scoped to the two revised A1 units.
    if req.level.upper() == "A1" and req.unit_id in {"A1_U1", "A1_U2"}:
        return settings.lesson_content_version + 2
    return settings.lesson_content_version


def _unit_context(database, req: LessonReq) -> dict:
    unit_ref = (
        database.collection("levels")
        .document(req.level)
        .collection("units")
        .document(req.unit_id)
    )
    unit_snapshot = unit_ref.get()
    unit_data = unit_snapshot.to_dict() or {}

    module_docs = list(unit_ref.collection("modules").stream())
    module_docs.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))
    outline = []
    for doc in module_docs:
        data = doc.to_dict() or {}
        outline.append({
            "title": str(data.get("title") or doc.id),
            "type": str(data.get("type") or "").strip().lower(),
        })

    title = str(unit_data.get("title") or req.unit_id)
    description = str(unit_data.get("description") or "")
    search_text = f"{title} {description} {req.topic}".casefold()

    # One deterministic curriculum plan is stored on the unit document and reused
    # by every module request. This gives parallel generations the same theme,
    # scenario, characters and module sequence without an extra Gemini call.
    plan = unit_data.get("curriculumPlan")
    if not isinstance(plan, dict) or plan.get("version") != _lesson_content_version(req):
        plan = {
            "version": _lesson_content_version(req),
            "theme": title,
            "description": description,
            "scenario": (
                f"Build every module around one consistent everyday situation related to "
                f"the unit theme '{title}'. Keep the same two characters, Alex and Sam, "
                "and the same setting and communicative goal across modules."
            ),
            "characters": ["Alex", "Sam"],
            "module_sequence": outline,
            "consistency_rules": [
                "Reuse key expressions and names across modules.",
                "Listening uses expressions taught in Grammar and Vocabulary.",
                "Speaking uses short phrases from the same scenario.",
                "Do not introduce a second unrelated context.",
            ],
        }
        unit_ref.set({"curriculumPlan": plan}, merge=True)

    guide = None
    if req.level == "A1" and req.unit_id == "A1_U1":
        topic = req.topic.casefold()
        if "pronoun" in topic or "pronom" in topic:
            guide = {
                "theme": "Personal pronouns",
                "core_vocabulary": ["I", "you", "he", "she", "it", "we", "they"],
                "grammar_focus": ["subject personal pronouns", "choosing the correct pronoun for a person or thing"],
                "shared_scenario": "Beginner classmates introduce themselves and talk about people in their class.",
            }
        elif "number" in topic or "nombre" in topic:
            guide = {
                "theme": "Numbers from 1 to 10,000",
                "core_vocabulary": ["one", "two", "three", "four", "five", "ten", "eleven", "twelve", "twenty", "thirty", "one hundred", "one thousand", "ten thousand"],
                "grammar_focus": ["numbers 1–20", "tens and units", "forming 25 as twenty-five and 150 as one hundred and fifty"],
                "shared_scenario": "Learners exchange ages, quantities and simple numbers in class.",
            }
        elif "day" in topic or "month" in topic or "jour" in topic or "mois" in topic:
            guide = {
                "theme": "Days of the week and months",
                "core_vocabulary": ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday", "January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"],
                "grammar_focus": ["the seven days of the week", "the twelve months", "simple dates and calendar expressions"],
                "shared_scenario": "Classmates talk about the weekly timetable, birthdays and dates.",
            }
        if guide:
            plan["scenario"] = guide["shared_scenario"]
            plan["core_vocabulary"] = guide["core_vocabulary"]
            plan["grammar_focus"] = guide["grammar_focus"]

    hello_terms = (
        "hello", "greeting", "introducing yourself", "introduction",
        "first contact", "salutation", "se présenter",
    )
    if req.level == "A1" and req.unit_id == "A1_U2":
        guide = {
            "theme": "Greetings and introductions",
            "core_vocabulary": [
                "hello", "hi", "good morning", "good afternoon", "goodbye",
                "please", "thank you", "my name is", "what is your name",
                "how are you", "I am fine", "nice to meet you",
            ],
            "grammar_focus": [
                "personal pronouns I, you, he, she, it, we, they",
                "the verb to be in short affirmative and question forms",
                "simple greetings, introductions and polite responses",
            ],
            "shared_scenario": (
                "Two beginner classmates meet for the first time, exchange names, "
                "ask how each other is, and say goodbye."
            ),
        }
        plan["scenario"] = guide["shared_scenario"]
        plan["core_vocabulary"] = guide["core_vocabulary"]
        plan["grammar_focus"] = guide["grammar_focus"]

    if req.level == "A1" and req.unit_id != "A1_U2" and any(term in search_text for term in hello_terms):
        guide = {
            "theme": "First contact: greetings and simple personal information",
            "core_vocabulary": [
                "hello", "hi", "good morning", "good afternoon", "goodbye",
                "please", "thank you", "my name is", "what is your name",
                "how are you", "I am fine", "numbers 0–20",
                "Monday to Sunday", "January to December",
            ],
            "grammar_focus": [
                "personal pronouns I/you/he/she",
                "the verb to be in short affirmative and question forms",
                "simple introductions and basic questions",
            ],
            "shared_scenario": (
                "A beginner meets a classmate on the first day of class, "
                "exchanges names, gives a simple number or date, and says goodbye."
            ),
        }
        plan["scenario"] = guide["shared_scenario"]
        plan["core_vocabulary"] = guide["core_vocabulary"]
        plan["grammar_focus"] = guide["grammar_focus"]

    return {
        "unit_title": title,
        "unit_description": description,
        "module_outline": outline,
        "curriculum_plan": plan,
        "unit_guide": guide,
    }


def _build_prompt(req: LessonReq, context: dict) -> tuple[str, str]:
    system = """
You are an expert English teacher and educational content designer.
Create original, accurate English-learning content for French-speaking CEFR learners.

PEDAGOGICAL RULES:
- Respect the exact CEFR level and the unit theme.
- All modules in one unit form one coherent learning sequence.
- Reuse the same core words, names, phrases and scenario across Grammar, Vocabulary,
  Listening and Shadowing whenever they are relevant.
- Do not introduce advanced grammar or unrelated vocabulary.
- Explanations and translations are in French; learner-facing English examples are in English.
- EVERY lesson follows this teaching sequence: (1) explain the concept clearly, (2) demonstrate
  it with several meaningful examples, then (3) ask questions and give exercises at the very end.
- Never place quiz questions, comprehension questions or exercises before the explanation and
  demonstrations. Do not mix an exercise into the explanation or examples section.
- Explanations must teach, not merely define: use short steps, explain when and why a form is
  used, point out common beginner mistakes when relevant, and keep the language appropriate
  to the CEFR level.
- Every example must be complete, natural, level-appropriate and immediately understandable;
  provide its French translation and a short explanation of what it demonstrates whenever
  the module schema supports it.
- The final practice must test only concepts and vocabulary already taught in the explanation
  and examples. Progress from recognition to simple application.
- Keep the existing JSON field names and data contracts stable; do not invent new top-level
  fields that the mobile screens do not consume.
- Exercises in this shared lesson are common reference examples. Personalized practice
  is generated separately for each learner.
- Return only valid JSON, with no Markdown or surrounding text.
"""

    common = f"""
LEVEL: {req.level}
UNIT ID: {req.unit_id}
MODULE ID: {req.module_id}
MODULE TYPE: {req.type}
MODULE TOPIC: {req.topic}

SHARED UNIT CONTEXT:
{json.dumps(context, ensure_ascii=False)}

Follow the stored curriculum_plan as the source of truth for this unit. Keep its theme,
scenario, characters and sequence identical across every module. Reuse the same core
expressions wherever they apply; do not invent a different setting or new main characters.
The returned topic must exactly equal: {req.topic}
Keep names and vocabulary consistent with sibling modules. A Listening script should use
the same expressions introduced by Vocabulary and Grammar. Speaking/Shadowing sentences
should be drawn from the same scenario or its key phrases.
"""

    if req.type == "grammar":
        instructions = """
Return:
{
  "title": "Short lesson title",
  "topic": "Exact required topic",
  "introduction": "Short introduction in English",
  "rule_title": "Grammar rule title",
  "explanation": "Clear explanation in French",
  "examples": [
    {"sentence": "English example", "translation": "French translation",
     "explanation": "Short explanation in French"}
  ],
  "exercises": [
    {"question": "Question in English", "options": ["A", "B", "C"],
     "answer": "One exact option", "explanation": "Explanation in French"}
  ]
}
Teaching order is mandatory: first explain the rule in French with a clear, step-by-step
description; next demonstrate it through 3–5 examples (English sentence, French translation,
and a short French explanation); only after all examples, put exactly 5 common practice
questions in exercises. The explanation must prepare the learner to understand every example.
Each question has exactly 3 distinct options and the answer must exactly match one option.
Questions must test only the rule just taught. No unrelated grammar.
"""
    elif req.type == "vocabulary":
        instructions = """
Return:
{
  "title": "Short lesson title",
  "topic": "Exact required topic",
  "introduction": "One short sentence in French",
  "words": [
    {"en": "English word or expression", "fr": "French translation",
     "ipa": "/IPA/", "example": "English example", "example_fr": "French translation"}
  ],
  "exercises": [
    {"type": "fill_blank", "question": "English sentence with exactly one ___",
     "hint": "French translation of the complete sentence",
     "options": ["word 1", "word 2", "word 3", "word 4"],
     "answer": "One exact option", "explanation": "French explanation",
     "audio": "Complete English sentence"}
  ]
}
Teaching order is mandatory: start with the short French introduction explaining the learning
goal; then teach all 8 words before showing any exercise. Each word must include its French
meaning, IPA pronunciation, a natural A1 English example and its French translation. The
examples must demonstrate how the word is used in context, not just repeat the word. Only
after the complete vocabulary presentation, put exactly 8 common practice exercises: 4
fill_blank, 2 meaning, 2 translate. Each exercise has exactly 4 distinct options and one exact
answer. Use only words already taught in this unit and keep them consistent with sibling modules.
"""
    elif req.type == "listening":
        instructions = """
Return:
{
  "title": "Short title",
  "topic": "Exact required topic",
  "explanation": "Short French explanation of the listening objective and strategy",
  "audio_text": "Natural English listening script",
  "translation": "French translation",
  "vocab": [{"en": "English word", "fr": "French translation"}],
  "reorder_sentences": ["A sentence from the script", "Another sentence", "A third sentence"],
  "questions": [
    {"question": "Question in English", "options": ["A", "B", "C"],
     "correct_index": 0, "explanation": "French explanation"}
  ]
}
Teaching order is mandatory: first explain in French what the learner should listen for and
how to identify the key information; then present the complete natural audio_text
and its French translation as the demonstration, then explain 4–8 useful words from the passage
with French meanings, and include 3 exact sentences from audio_text for guided practice.
Only after the passage, translation and vocabulary demonstration, put exactly 5 comprehension
questions at the end. Keep the questions answerable from the passage. Use 3 distinct options
each and correct_index 0, 1 or 2. Keep A1/A2 audio_text to 100–150 words maximum and shorter
for beginner units.
"""
    else:
        instructions = """
Return:
{
  "title": "Short title",
  "topic": "Exact required topic",
  "introduction": "Short learning objective in French",
  "explanation": "Step-by-step explanation in French of the speaking skill or communicative pattern",
  "examples": [
    {"sentence": "English demonstration sentence", "translation": "French translation",
     "explanation": "Short French explanation of when and how to use it"}
  ],
  "texts": [
    {"text": "English sentence to repeat", "translation": "French translation",
     "difficulty": "easy"}
  ],
  "exercises": [
    {"question": "Question based on the taught speaking pattern",
     "options": ["A", "B", "C"], "answer": "One exact option",
     "explanation": "Correction in French"}
  ]
}
Teaching order is mandatory: first provide a clear French explanation of the speaking
skill or communicative objective (for example, pronunciation, useful sentence patterns,
intonation or how to respond in the unit situation). Next provide 3–5 guided demonstration
examples with English text and French translation, showing how to use the target expressions.
Only after this explanation and demonstration, provide exactly 5 original, natural English
phrases/sentences in "texts" for the learner's final shadowing and speaking practice.
After the five practice phrases, provide exactly 5 multiple-choice "exercises" for the level-wide
final quiz. Each quiz item must test the speaking pattern, vocabulary or pronunciation guidance
taught in this module, have exactly 3 distinct options, one exact answer and a short correction
in French in "explanation". These quiz items are separate from the oral repetition task.
Use the same vocabulary and names as the other modules. Difficulty should be easy, medium or hard.
"""

    if req.level == "A1" and req.unit_id == "A1_U1" and req.module_id == "A1_U1_M1":
        instructions += """
SPECIAL FOCUS: Teach only the subject personal pronouns I, you, he, she, it, we, they.
Explain in French when each pronoun is used, including he for a boy/man, she for a girl/woman,
it for an animal/object when appropriate, and we/they for groups. Use very short A1 examples.
Do not turn this into a greetings lesson or a full lesson on the verb to be.
"""
    if req.level == "A1" and req.unit_id == "A1_U1" and req.module_id == "A1_U1_M2":
        instructions += """
SPECIAL FOCUS: This is a complete beginner lesson on numbers from 1 to 10,000.
The eight word entries must cover: 1–10; 11–19; the tens 20, 30, 40, 50, 60, 70, 80, 90;
compound numbers such as 21–99; 100–999; 1,000–9,999; and 10,000.
Explicitly teach the construction: 25 = twenty-five (twenty + five);
150 = one hundred and fifty (one hundred + fifty). Mention the hyphen in compound
numbers from 21 to 99. Include these exact examples in the visible word/example content,
not only in hidden prompt context. Explain in French, with English examples.
"""
    if (
        req.level == "A1"
        and req.unit_id == "A1_U1"
        and req.module_id == "A1_U1_M3"
        and req.type != "listening"
    ):
        instructions += """
SPECIAL FOCUS: Cover the seven days (Monday through Sunday) and the twelve months
(January through December), with French translations and simple calendar examples.
"""

    if (
        req.level == "A1"
        and req.unit_id == "A1_U1"
        and req.module_id == "A1_U1_M3"
        and req.type == "listening"
    ):
        instructions += """
SPECIAL LISTENING FORMAT — THIS OVERRIDES THE GENERAL UNIT VOCABULARY:
Teach only these two recurring-time expressions, in this exact order:
1. "every 7 days" — French: "tous les 7 jours"
2. "every 2 months" — French: "tous les 2 mois"

Do not list the seven weekdays or twelve calendar months in this listening lesson.
The "vocab" array must contain exactly those two entries and no other entries.
The "audio_text" must be short and natural, and must clearly pronounce both complete
expressions exactly as written. The "reorder_sentences" array must contain exactly:
["every 7 days", "every 2 months"].
Do not make the learner reorder a complete sentence. The mobile exercise will play
each complete expression and ask the learner to identify only the final time-unit word:
"days" or "months". Keep the five comprehension questions valid for the schema, even
though this specific lesson uses the two-word listening exercise in the app.
"""

    return system, common + instructions


def _validate_content(content: dict, req: LessonReq) -> None:
    if not isinstance(content, dict) or not content.get("title"):
        raise ValueError("The AI response must contain a lesson title.")

    if str(content.get("topic", "")).strip().casefold() != req.topic.strip().casefold():
        raise ValueError("The generated topic does not match the required topic.")

    if req.type == "grammar":
        examples = content.get("examples")
        exercises = content.get("exercises")
        if not content.get("rule_title") or not content.get("explanation"):
            raise ValueError("Incomplete grammar lesson.")
        if not isinstance(examples, list) or not 3 <= len(examples) <= 5:
            raise ValueError("Grammar lesson must contain 3 to 5 examples.")
        if not isinstance(exercises, list) or len(exercises) != 5:
            raise ValueError("Grammar lesson must contain exactly 5 exercises.")
        for item in examples:
            if not isinstance(item, dict) or not all(item.get(k) for k in ("sentence", "translation")):
                raise ValueError("Invalid grammar example.")
        for item in exercises:
            options = item.get("options") if isinstance(item, dict) else None
            if (
                not item.get("question") or not item.get("answer")
                or not item.get("explanation") or not isinstance(options, list)
                or len(options) != 3 or len(set(options)) != 3
                or item["answer"] not in options
            ):
                raise ValueError("Invalid grammar exercise.")

    elif req.type == "vocabulary":
        words = content.get("words")
        exercises = content.get("exercises")
        if not isinstance(words, list) or len(words) != 8:
            raise ValueError("Vocabulary lesson must contain exactly 8 words.")
        if not isinstance(exercises, list) or len(exercises) != 8:
            raise ValueError("Vocabulary lesson must contain exactly 8 exercises.")
        for word in words:
            if not isinstance(word, dict) or not word.get("en") or not word.get("fr"):
                raise ValueError("Invalid vocabulary word.")
        types = [item.get("type") for item in exercises if isinstance(item, dict)]
        if sorted(types) != sorted(["fill_blank"] * 4 + ["meaning"] * 2 + ["translate"] * 2):
            raise ValueError("Vocabulary exercise types are incomplete.")
        for item in exercises:
            options = item.get("options")
            if (
                not item.get("question") or not item.get("answer")
                or not item.get("explanation") or not isinstance(options, list)
                or len(options) != 4 or len(set(options)) != 4
                or item["answer"] not in options
            ):
                raise ValueError("Invalid vocabulary exercise.")
            if item["type"] == "fill_blank" and item["question"].count("___") != 1:
                raise ValueError("Fill-in-the-blank exercise must contain one blank.")

    elif req.type == "listening":
        if not content.get("explanation"):
            raise ValueError("Listening lesson must explain its objective before the audio demonstration.")
        if not content.get("audio_text"):
            raise ValueError("Missing listening audio text.")
        questions = content.get("questions")
        if not isinstance(questions, list) or len(questions) != 5:
            raise ValueError("Listening lesson must contain exactly 5 questions.")
        for item in questions:
            options = item.get("options", []) if isinstance(item, dict) else []
            correct_index = item.get("correct_index") if isinstance(item, dict) else None
            if (
                not item.get("question") or len(options) != 3
                or len(set(options)) != 3 or not isinstance(correct_index, int)
                or isinstance(correct_index, bool) or correct_index not in range(3)
            ):
                raise ValueError("Invalid listening question.")
        is_days_months_lesson = (
            req.level == "A1"
            and req.unit_id == "A1_U1"
            and req.module_id == "A1_U1_M3"
        )
        vocab = content.get("vocab")
        if not isinstance(vocab, list):
            raise ValueError("Listening lesson must contain a vocabulary list.")
        if is_days_months_lesson:
            if len(vocab) != 2:
                raise ValueError("Days/months listening must contain exactly 2 vocabulary items.")
            english_vocab = {
                str(item.get("en") or "").strip().casefold()
                for item in vocab if isinstance(item, dict)
            }
            if english_vocab != {"every 7 days", "every 2 months"}:
                raise ValueError("Days/months listening vocabulary must be exactly 'every 7 days' and 'every 2 months'.")
        elif not 4 <= len(vocab) <= 8:
            raise ValueError("Listening lesson must contain 4 to 8 vocabulary items.")

        reorder_sentences = content.get("reorder_sentences")
        expected_sentence_count = 2 if is_days_months_lesson else 3
        if not isinstance(reorder_sentences, list) or len(reorder_sentences) != expected_sentence_count:
            raise ValueError(
                "Days/months listening must contain exactly 2 guided expressions."
                if is_days_months_lesson
                else "Listening lesson must contain 3 reorder sentences."
            )

    else:
        texts = content.get("texts")
        if not isinstance(texts, list) or len(texts) != 5:
            raise ValueError("Speaking lesson must contain exactly 5 sentences.")
        if not content.get("explanation"):
            raise ValueError("Speaking lesson must contain a clear explanation.")
        examples = content.get("examples")
        if not isinstance(examples, list) or not 3 <= len(examples) <= 5:
            raise ValueError("Speaking lesson must contain 3 to 5 demonstration examples.")
        for example in examples:
            if (
                not isinstance(example, dict)
                or not example.get("sentence")
                or not example.get("translation")
                or not example.get("explanation")
            ):
                raise ValueError("Invalid speaking demonstration example.")
        for item in texts:
            if not isinstance(item, dict) or not item.get("text") or not item.get("translation"):
                raise ValueError("Invalid speaking sentence.")
        exercises = content.get("exercises")
        if not isinstance(exercises, list) or len(exercises) != 5:
            raise ValueError("Speaking lesson must contain exactly 5 final-quiz exercises.")
        for item in exercises:
            options = item.get("options") if isinstance(item, dict) else None
            if (
                not item.get("question") or not item.get("answer")
                or not item.get("explanation") or not isinstance(options, list)
                or len(options) != 3 or len(set(options)) != 3
                or item["answer"] not in options
            ):
                raise ValueError("Invalid speaking final-quiz exercise.")


def _shared_ready(data: dict, req: LessonReq) -> bool:
    content = data.get("content")
    if (
        data.get("contentVersion") != _lesson_content_version(req)
        or data.get("contentType") != req.type
        or data.get("contentTopic") != req.topic
        or not isinstance(content, dict)
    ):
        return False
    try:
        _validate_content(content, req)
        return True
    except (ValueError, TypeError, AttributeError):
        return False


def _generate_shared_lesson(payload: dict) -> None:
    req = LessonReq(**payload)
    database = firestore_db()
    ref = module_ref(database, req.level, req.unit_id, req.module_id)

    ref.set({
        "generationStatus": "processing",
        "generationUpdatedAt": firestore.SERVER_TIMESTAMP,
        "generationError": None,
    }, merge=True)

    try:
        context = _unit_context(database, req)
        system, user_prompt = _build_prompt(req, context)
        # Vocabulary needs more output tokens because it contains 8 words and 8
        # multi-field exercises. Retry schema failures with explicit corrective feedback.
        max_tokens = {
            "grammar": 2600,
            "vocabulary": 5200,
            "listening": 3000,
            "speaking": 2800,
        }[req.type]
        last_validation_error = None
        content = None
        for attempt in range(3):
            prompt = user_prompt
            if last_validation_error:
                prompt += (
                    "\n\nCORRECTION REQUIRED: Your previous JSON failed validation: "
                    + last_validation_error
                    + ". Return a complete corrected JSON object. Do not omit fields or items. "
                    "Check every count, option, answer, and exercise type before responding."
                )
            content = llm.ask_json(
                system=system,
                user=prompt,
                max_tokens=max_tokens,
            )
            try:
                _validate_content(content, req)
                last_validation_error = None
                break
            except (ValueError, TypeError, AttributeError) as validation_error:
                last_validation_error = str(validation_error)
        if last_validation_error:
            raise ValueError(
                f"Content still invalid after 3 generation attempts: {last_validation_error}"
            )

        ref.set({
            "content": content,
            "contentVersion": _lesson_content_version(req),
            "contentType": req.type,
            "contentTopic": req.topic,
            "generationStatus": "ready",
            "generationError": None,
            "generationUpdatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)

    except Exception as exc:  # noqa: BLE001
        ref.set({
            "generationStatus": "failed",
            "generationError": str(exc)[:500],
            "generationUpdatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)



def _apply_a1_curriculum_migration(database, level: str, unit_id: str) -> None:
    """Update shared A1 module metadata without deleting already cached lesson content."""
    if level != "A1" or unit_id not in {"A1_U1", "A1_U2"}:
        return

    curriculum = {
        "A1_U1": {
            "title": "English Foundations",
            "description": "Les pronoms personnels, les nombres, les jours de la semaine et les mois.",
            "modules": [
                ("A1_U1_M1", "Les pronoms personnels (I, you, he, she…)", "grammar", "6 min", 1),
                ("A1_U1_M2", "Les nombres de 1 à 10 000", "vocabulary", "8 min", 2),
                ("A1_U1_M3", "Les jours et les 12 mois", "listening", "7 min", 3),
            ],
        },
        "A1_U2": {
            "title": "First Contacts",
            "description": "Saluer, prendre congé et faire connaissance lors d'une première rencontre.",
            "modules": [
                ("A1_U2_M1", "Les salutations et les présentations", "grammar", "6 min", 1),
                ("A1_U2_M2", "Le vocabulaire des salutations et présentations", "vocabulary", "6 min", 2),
                ("A1_U2_M3", "Écouter un premier dialogue de présentation", "listening", "7 min", 3),
            ],
        },
    }
    config = curriculum[unit_id]
    unit_ref = database.collection("levels").document(level).collection("units").document(unit_id)
    unit_ref.set({
        "title": config["title"],
        "description": config["description"],
        "order": 1 if unit_id == "A1_U1" else 2,
        "isLocked": unit_id != "A1_U1",
    }, merge=True)

    for module_id, title, lesson_type, duration, order in config["modules"]:
        unit_ref.collection("modules").document(module_id).set({
            "title": title,
            "topic": title,
            "type": lesson_type,
            "duration": duration,
            "estimatedDurationMinutes": int(duration.split()[0]),
            "order": order,
            "isLocked": order > 1 or unit_id != "A1_U1",
        }, merge=True)


def _generate_many(payloads: list[dict]) -> None:
    if not payloads:
        return
    # Two concurrent generations speed up unit prefetch without a large burst to Gemini.
    with ThreadPoolExecutor(max_workers=2) as pool:
        list(pool.map(_generate_shared_lesson, payloads))


def _queue_shared(req: LessonReq, background_tasks: BackgroundTasks) -> dict:
    database = firestore_db()
    ref = module_ref(database, req.level, req.unit_id, req.module_id)
    status, should_start = _claim_job(
        ref,
        "generationStatus",
        "generationUpdatedAt",
        lambda data: _shared_ready(data, req),
    )

    if status == "ready":
        data = ref.get().to_dict() or {}
        return {"status": "ready", "content": data.get("content")}

    if should_start:
        background_tasks.add_task(_generate_shared_lesson, req.model_dump())

    return {"status": status, "module_id": req.module_id}


def _personalized_prompt(req: PersonalizedExercisesReq, skills: dict) -> tuple[str, str, int]:
    system = """
You are an expert English teacher creating a private practice set for one learner.
Base every exercise only on the supplied shared lesson. Never change the lesson topic,
teach an unrelated rule, or contradict the lesson. Adapt difficulty to the CEFR level and
the learner skill profile. When a skill score is low, give it more practice; otherwise vary
the question forms. Return one valid JSON object and no Markdown.
"""
    if req.type == "grammar":
        source = {
            "rule_title": req.lesson.get("rule_title"),
            "explanation": req.lesson.get("explanation"),
            "examples": req.lesson.get("examples"),
        }
        instructions = """
Return {"exercises":[{"question":"English question","options":["A","B","C"],
"answer":"Exact option","explanation":"French explanation"}]}.
Create exactly 5 questions. Each has 3 distinct options and one correct answer.
"""
        tokens = 1400
    elif req.type == "vocabulary":
        source = {"words": req.lesson.get("words")}
        instructions = """
Return {"exercises":[{"type":"fill_blank","question":"English with one ___",
"hint":"French translation","options":["A","B","C","D"],"answer":"Exact option",
"explanation":"French explanation","audio":"English sentence"}]}.
Create exactly 8 exercises: 4 fill_blank, 2 meaning and 2 translate. Each has 4
distinct options and the answer must exactly match one option. Use only the lesson words.
For meaning, question is in French and options are French; for translate, question is in
French and options are English.
"""
        tokens = 2200
    else:
        source = {
            "audio_text": req.lesson.get("audio_text"),
            "translation": req.lesson.get("translation"),
            "vocab": req.lesson.get("vocab"),
        }
        instructions = """
Return {"questions":[{"question":"Question in English","options":["A","B","C"],
"correct_index":0,"explanation":"French explanation"}]}.
Create exactly 5 new comprehension questions whose answers are explicitly supported by
the listening text. Each has 3 distinct options and correct_index 0, 1 or 2.
"""
        tokens = 1500

    user = f"""
LEVEL: {req.level}
UNIT: {req.unit_id}
TOPIC: {req.topic}
LEARNER SKILL PROFILE (scores from 0 to 100 when available):
{json.dumps(skills, ensure_ascii=False)}
REFERENCE LESSON:
{json.dumps(source, ensure_ascii=False)}
{instructions}
"""
    return system, user, tokens


def _validate_personalized(data: dict, req: PersonalizedExercisesReq) -> None:
    key = "exercises" if req.type in {"grammar", "vocabulary"} else "questions"
    values = data.get(key)
    expected = 8 if req.type == "vocabulary" else 5
    if not isinstance(values, list) or len(values) != expected:
        raise ValueError(f"Personalized set must contain exactly {expected} items.")

    for item in values:
        if not isinstance(item, dict) or not item.get("question"):
            raise ValueError("Invalid personalized exercise.")
        options = item.get("options")
        required_options = 4 if req.type == "vocabulary" else 3
        if not isinstance(options, list) or len(options) != required_options or len(set(options)) != required_options:
            raise ValueError("Invalid personalized exercise options.")

        if req.type == "listening":
            index = item.get("correct_index")
            if not isinstance(index, int) or isinstance(index, bool) or index not in range(3):
                raise ValueError("Invalid personalized listening answer.")
        else:
            if not item.get("answer") or item["answer"] not in options or not item.get("explanation"):
                raise ValueError("Invalid personalized answer.")
            if req.type == "vocabulary" and item.get("type") not in {"fill_blank", "meaning", "translate"}:
                raise ValueError("Invalid personalized vocabulary exercise type.")


def _generate_personalized(payload: dict, uid: str, job_id: str, skills: dict) -> None:
    req = PersonalizedExercisesReq(**payload)
    database = firestore_db()
    ref = private_exercise_ref(database, uid, job_id)
    ref.set({
        "status": "processing",
        "updatedAt": firestore.SERVER_TIMESTAMP,
    }, merge=True)

    try:
        system, user_prompt, tokens = _personalized_prompt(req, skills)
        result = llm.ask_json(system=system, user=user_prompt, max_tokens=tokens)
        _validate_personalized(result, req)
        ref.set({
            "status": "ready",
            "type": req.type,
            "level": req.level,
            "unitId": req.unit_id,
            "moduleId": req.module_id,
            "topic": req.topic,
            "data": result,
            "error": None,
            "updatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)
    except Exception as exc:  # noqa: BLE001
        ref.set({
            "status": "failed",
            "error": str(exc)[:500],
            "updatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)


def _personalized_job_id(uid: str, req: PersonalizedExercisesReq, skills: dict) -> str:
    signature = {
        "uid": uid,
        "level": req.level,
        "unit": req.unit_id,
        "module": req.module_id,
        "type": req.type,
        "topic": req.topic,
        "version": _lesson_content_version(req),
        "skills": skills,
    }
    encoded = json.dumps(signature, sort_keys=True, ensure_ascii=False, default=str)
    return hashlib.sha256(encoded.encode("utf-8")).hexdigest()[:40]


@router.post("/prefetch-unit")
def prefetch_unit(
    req: PrefetchUnitReq,
    background_tasks: BackgroundTasks,
    user=Depends(current_user),
):
    """Start generating every known module in a unit before the learner opens it."""
    try:
        database = firestore_db()
        uid = str(user.get("uid") or user.get("user_id") or "")
        if not uid:
            raise HTTPException(status_code=401, detail="Authenticated user ID is missing.")
        _assert_learning_access(database, uid, req.level, req.unit_id)
        _apply_a1_curriculum_migration(database, req.level, req.unit_id)
        unit_ref = (
            database.collection("levels").document(req.level)
            .collection("units").document(req.unit_id)
        )
        unit_snapshot = unit_ref.get()
        if not unit_snapshot.exists:
            raise HTTPException(status_code=404, detail="Unit not found.")

        module_docs = list(unit_ref.collection("modules").stream())
        module_docs.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))
        payloads = []
        queued = []
        cached = []
        for doc in module_docs[:12]:
            data = doc.to_dict() or {}
            raw_type = str(data.get("type") or "").strip().lower()
            lesson_type = "speaking" if raw_type in {"speaking", "shadowing"} else raw_type
            if lesson_type not in {"grammar", "listening", "speaking", "vocabulary"}:
                continue
            topic = str(data.get("topic") or data.get("title") or doc.id).strip()
            lesson_req = LessonReq(
                level=req.level,
                unit_id=req.unit_id,
                module_id=doc.id,
                type=lesson_type,
                topic=topic,
            )
            ref = module_ref(database, req.level, req.unit_id, doc.id)
            status, should_start = _claim_job(
                ref,
                "generationStatus",
                "generationUpdatedAt",
                lambda current, r=lesson_req: _shared_ready(current, r),
            )
            if status == "ready":
                cached.append(doc.id)
            elif should_start:
                payloads.append(lesson_req.model_dump())
                queued.append(doc.id)
            else:
                queued.append(doc.id)

        if payloads:
            background_tasks.add_task(_generate_many, payloads)

        return {
            "status": "accepted",
            "queued_modules": queued,
            "cached_modules": cached,
            "message": "Unit content is being prepared in the background.",
        }
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"Could not prefetch unit: {str(exc)}")


@router.post("/personalized-exercises")
def personalized_exercises(
    req: PersonalizedExercisesReq,
    background_tasks: BackgroundTasks,
    user=Depends(current_user),
):
    """Return a learner-specific exercise job without changing the shared lesson."""
    uid = str(user.get("uid") or user.get("user_id") or "")
    if not uid:
        raise HTTPException(status_code=401, detail="Authenticated user ID is missing.")

    try:
        database = firestore_db()
        _assert_learning_access(database, uid, req.level, req.unit_id, req.module_id)
        profile_snapshot = database.collection("users").document(uid).get()
        profile = profile_snapshot.to_dict() or {}
        skills = profile.get("skills") if isinstance(profile.get("skills"), dict) else {}
        job_id = _personalized_job_id(uid, req, skills)
        ref = private_exercise_ref(database, uid, job_id)

        status, should_start = _claim_job(
            ref,
            "status",
            "updatedAt",
            lambda data: data.get("status") == "ready" and isinstance(data.get("data"), dict),
        )

        if status == "ready":
            return {"status": "ready", "job_id": job_id, "data": ref.get().to_dict().get("data")}

        if should_start:
            background_tasks.add_task(
                _generate_personalized,
                req.model_dump(),
                uid,
                job_id,
                skills,
            )

        return {"status": status, "job_id": job_id}
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"Could not prepare personalized exercises: {str(exc)}")


@router.get("/personalized-exercises/{job_id}")
def get_personalized_exercises(
    job_id: str,
    user=Depends(current_user),
):
    uid = str(user.get("uid") or user.get("user_id") or "")
    if not uid:
        raise HTTPException(status_code=401, detail="Authenticated user ID is missing.")
    if not re.fullmatch(r"[a-f0-9]{40}", job_id):
        raise HTTPException(status_code=400, detail="Invalid job ID.")

    try:
        database = firestore_db()
        ref = private_exercise_ref(database, uid, job_id)
        snapshot = ref.get()
        if not snapshot.exists:
            return {"status": "missing", "job_id": job_id}
        data = snapshot.to_dict() or {}
        if data.get("level") and data.get("unitId") and data.get("moduleId"):
            _assert_learning_access(
                database,
                uid,
                str(data["level"]),
                str(data["unitId"]),
                str(data["moduleId"]),
            )
        return {
            "status": data.get("status", "queued"),
            "job_id": job_id,
            "data": data.get("data") if data.get("status") == "ready" else None,
            "error": data.get("error"),
        }
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"Could not read exercise status: {str(exc)}")


@router.post("")
def generate_lesson(
    req: LessonReq,
    background_tasks: BackgroundTasks,
    user=Depends(current_user),
):
    """Return a cached common lesson immediately or queue a generation job."""
    try:
        database = firestore_db()
        uid = str(user.get("uid") or user.get("user_id") or "")
        if not uid:
            raise HTTPException(status_code=401, detail="Authenticated user ID is missing.")
        _assert_learning_access(database, uid, req.level, req.unit_id, req.module_id)
        return _queue_shared(req, background_tasks)
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"Could not request lesson: {str(exc)}")


@router.get("/{level}/{unit_id}/{module_id}/status")
def lesson_status(
    level: str,
    unit_id: str,
    module_id: str,
    user=Depends(current_user),
):
    try:
        if level not in {"A1", "A2", "B1", "B2", "C1", "C2"}:
            raise HTTPException(status_code=400, detail="Invalid CEFR level.")
        if any("/" in item or item in {"", ".", ".."} for item in (unit_id, module_id)):
            raise HTTPException(status_code=400, detail="Invalid module path.")

        database = firestore_db()
        uid = str(user.get("uid") or user.get("user_id") or "")
        if not uid:
            raise HTTPException(status_code=401, detail="Authenticated user ID is missing.")
        _assert_learning_access(database, uid, level, unit_id, module_id)
        ref = module_ref(database, level, unit_id, module_id)
        data = ref.get().to_dict() or {}
        status = data.get("generationStatus", "missing")
        return {
            "status": status,
            "content": data.get("content") if status == "ready" else None,
            "error": data.get("generationError") if status == "failed" else None,
        }
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(status_code=503, detail=f"Could not read lesson status: {str(exc)}")
