"""Authenticated, server-side learner progress and assessment history."""
from __future__ import annotations

from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field, field_validator
from firebase_admin import firestore

from ..auth import current_user
from ..lessons import _assert_learning_access
from ..schemas import PlacementAnswer
from ..services.lesson_store import db as firestore_db

router = APIRouter(prefix="/progress", tags=["progress"])


class ModuleAttemptRequest(BaseModel):
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"]
    unit_id: str = Field(min_length=1, max_length=150)
    module_id: str = Field(min_length=1, max_length=150)
    module_type: str | None = Field(default=None, max_length=50)
    score: int = Field(ge=0)
    total: int = Field(gt=0)
    duration_seconds: int = Field(default=0, ge=0, le=86400)
    local_date: str = Field(min_length=10, max_length=10)

    @field_validator("unit_id", "module_id")
    @classmethod
    def safe_id(cls, value: str) -> str:
        value = value.strip()
        if not value or "/" in value or value in {".", ".."}:
            raise ValueError("Invalid Firestore document ID")
        return value


class LevelQuizRequest(BaseModel):
    level: Literal["A1", "A2", "B1", "B2", "C1", "C2"]
    score: int = Field(ge=0)
    total: int = Field(gt=0)
    duration_seconds: int = Field(default=0, ge=0, le=86400)
    local_date: str = Field(min_length=10, max_length=10)


class StudyTimeRequest(BaseModel):
    duration_seconds: int = Field(gt=0, le=86400)
    local_date: str = Field(min_length=10, max_length=10)


def _record_study_time(database, uid: str, seconds: int, local_date: str) -> None:
    if seconds <= 0:
        return
    user_ref = database.collection("users").document(uid)
    day_ref = user_ref.collection("dailyStudy").document(local_date)

    @firestore.transactional
    def apply_daily_total(transaction):
        day_snapshot = day_ref.get(transaction=transaction)
        previous = (day_snapshot.to_dict() or {}).get("seconds", 0)
        try:
            previous = int(previous)
        except (TypeError, ValueError):
            previous = 0
        total_seconds = previous + seconds
        transaction.set(day_ref, {
            "date": local_date,
            "seconds": total_seconds,
            "updatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)
        transaction.set(user_ref, {
            "todayMinutes": total_seconds // 60,
            "todayDate": local_date,
            "updatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)

    apply_daily_total(database.transaction())


@router.post("/module-attempt")
def record_module_attempt(req: ModuleAttemptRequest, user=Depends(current_user)):
    uid = user["uid"]
    database = firestore_db()
    _assert_learning_access(database, uid, req.level, req.unit_id, req.module_id)

    module_snapshot = (
        database.collection("levels").document(req.level)
        .collection("units").document(req.unit_id)
        .collection("modules").document(req.module_id).get()
    )
    module_data = module_snapshot.to_dict() or {}
    stored_module_type = str(module_data.get("type") or "").strip().lower()
    requested_module_type = str(req.module_type or "").strip().lower()
    module_type = stored_module_type or requested_module_type
    if req.score > req.total:
        raise HTTPException(status_code=400, detail="Score cannot exceed total questions.")

    # The backend curriculum type is authoritative when recognized. The
    # explicit client hint also identifies this screen if legacy Firestore
    # documents use an older/unrecognized label.
    type_candidates = {stored_module_type, requested_module_type}
    is_shadowing = any(
        any(token in value for token in (
            "shadow", "speaking", "oral", "pronunciation", "expression orale",
        ))
        for value in type_candidates
    )
    threshold = 50 if is_shadowing else 70
    percentage = round(req.score * 100 / req.total)
    passed = (req.score / req.total * 100) >= threshold

    user_ref = database.collection("users").document(uid)
    attempt_ref = user_ref.collection("moduleAttempts").document()
    attempt_ref.set({
        "level": req.level,
        "unitId": req.unit_id,
        "moduleId": req.module_id,
        "moduleType": module_type,
        "moduleTitle": str(module_data.get("title") or req.module_id),
        "score": req.score,
        "total": req.total,
        "percentage": percentage,
        "threshold": threshold,
        "passed": passed,
        "durationSeconds": req.duration_seconds,
        "completedAt": firestore.SERVER_TIMESTAMP,
    })

    _record_study_time(database, uid, req.duration_seconds, req.local_date)

    key = f"{req.level}/{req.unit_id}/{req.module_id}"
    unit_ref = (
        database.collection("levels").document(req.level)
        .collection("units").document(req.unit_id)
    )
    module_docs = list(unit_ref.collection("modules").stream())
    unit_key = f"{req.level}/{req.unit_id}"

    @firestore.transactional
    def persist_completion(transaction):
        snapshot = user_ref.get(transaction=transaction)
        profile = snapshot.to_dict() or {}
        completed = set(profile.get("completedModules") or [])
        first_completion = passed and key not in completed
        if passed:
            completed.add(key)
            update = {
                "completedModules": firestore.ArrayUnion([key]),
                "updatedAt": firestore.SERVER_TIMESTAMP,
            }
            if module_docs and all(
                f"{req.level}/{req.unit_id}/{doc.id}" in completed
                for doc in module_docs
            ):
                update["completedUnits"] = firestore.ArrayUnion([unit_key])
            transaction.set(user_ref, update, merge=True)
        return first_completion

    first_completion = (
        persist_completion(database.transaction()) if passed else False
    )

    return {
        "passed": passed,
        "percentage": percentage,
        "threshold": threshold,
        "first_completion": first_completion,
        "attempt_id": attempt_ref.id,
    }


@router.post("/level-quiz")
def record_level_quiz(req: LevelQuizRequest, user=Depends(current_user)):
    uid = user["uid"]
    database = firestore_db()
    user_ref = database.collection("users").document(uid)

    # A final quiz is accepted only after every module in this level is complete.
    units = list(
        database.collection("levels").document(req.level)
        .collection("units").stream()
    )
    profile = user_ref.get().to_dict() or {}
    completed_modules = set(profile.get("completedModules") or [])
    if not units:
        raise HTTPException(status_code=404, detail="No units found for this level.")
    for unit in units:
        modules = list(unit.reference.collection("modules").stream())
        if not modules or any(
            f"{req.level}/{unit.id}/{module_doc.id}" not in completed_modules
            for module_doc in modules
        ):
            raise HTTPException(
                status_code=403,
                detail="Complete every module in this level before taking its final quiz.",
            )

    if req.score > req.total:
        raise HTTPException(status_code=400, detail="Score cannot exceed total questions.")
    percentage = round(req.score * 100 / req.total)
    passed = req.score / req.total >= 0.7
    attempt_ref = user_ref.collection("levelQuizAttempts").document()
    attempt_ref.set({
        "level": req.level,
        "score": req.score,
        "total": req.total,
        "percentage": percentage,
        "passed": passed,
        "durationSeconds": req.duration_seconds,
        "completedAt": firestore.SERVER_TIMESTAMP,
    })
    _record_study_time(database, uid, req.duration_seconds, req.local_date)

    # Transactionally preserve the best result and grant the first-pass flag once.
    @firestore.transactional
    def persist_best_result(transaction):
        snapshot = user_ref.get(transaction=transaction)
        profile = snapshot.to_dict() or {}
        completed_levels = {
            str(value).upper()
            for value in (profile.get("completedLevelQuizzes") or [])
        }
        previous_results = profile.get("levelQuizResults")
        previous_result = (
            previous_results.get(req.level)
            if isinstance(previous_results, dict) else None
        )
        previous_percentage = (
            previous_result.get("percentage")
            if isinstance(previous_result, dict) else None
        )
        try:
            previous_percentage = float(previous_percentage)
        except (TypeError, ValueError):
            previous_percentage = -1

        first_pass = passed and req.level not in completed_levels
        update = {"updatedAt": firestore.SERVER_TIMESTAMP}
        # Credit the final-level reward atomically with the first successful pass.
        # This prevents both duplicate rewards and lost rewards on client network errors.
        if first_pass:
            update["xp"] = firestore.Increment(25)
        keep_new_result = percentage > previous_percentage or previous_result is None
        if keep_new_result:
            update["levelQuizResults"] = {
                req.level: {
                    "score": req.score,
                    "total": req.total,
                    "percentage": percentage,
                    "completedAt": firestore.SERVER_TIMESTAMP,
                }
            }
        if passed:
            update["completedLevelQuizzes"] = firestore.ArrayUnion([req.level])
        transaction.set(user_ref, update, merge=True)
        return first_pass, max(percentage, previous_percentage)

    first_pass, best_percentage = persist_best_result(database.transaction())

    return {
        "passed": passed,
        "percentage": percentage,
        "best_percentage": best_percentage,
        "first_pass": first_pass,
        "xp_earned": 25 if first_pass else 0,
        "threshold": 70,
        "attempt_id": attempt_ref.id,
    }

class PlacementSubmission(BaseModel):
    answers: list[PlacementAnswer] = Field(min_length=1)


@router.post("/placement")
def record_placement(req: PlacementSubmission, user=Depends(current_user)):
    uid = user["uid"]
    levels = ["A1", "A2", "B1", "B2", "C1"]
    reached = "A1"
    for level in levels:
        subset = [answer for answer in req.answers if answer.level == level]
        if not subset:
            break
        if sum(1 for answer in subset if answer.correct) / len(subset) >= 0.6:
            reached = level
        else:
            break

    score = round(100 * sum(1 for answer in req.answers if answer.correct) / len(req.answers))
    database = firestore_db()
    user_ref = database.collection("users").document(uid)
    attempt_ref = user_ref.collection("placementAttempts").document()
    result = {
        "level": reached,
        "score": score,
        "total": len(req.answers),
        "answers": [answer.model_dump() for answer in req.answers],
        "completedAt": firestore.SERVER_TIMESTAMP,
    }
    # 1 XP par bonne réponse. Le crédit est effectué côté serveur dans la
    # même transaction que la validation du placement, une seule fois par compte.
    xp_earned = sum(1 for answer in req.answers if answer.correct)

    @firestore.transactional
    def persist_placement(transaction):
        snapshot = user_ref.get(transaction=transaction)
        profile = snapshot.to_dict() or {}

        # Un test déjà validé ne peut ni être rejoué ni créditer des XP à nouveau.
        if profile.get("placementCompleted") is True:
            return False

        transaction.set(attempt_ref, result)
        transaction.set(user_ref, {
            "level": reached,
            "placementCompleted": True,
            "placementXpAwarded": True,
            "placementResult": result,
            "xp": firestore.Increment(xp_earned),
            "updatedAt": firestore.SERVER_TIMESTAMP,
        }, merge=True)
        return True

    first_completion = persist_placement(database.transaction())
    if not first_completion:
        current = user_ref.get().to_dict() or {}
        return {
            "level": str(current.get("level") or reached),
            "score": int((current.get("placementResult") or {}).get("score") or score),
            "xp_earned": 0,
            "already_completed": True,
        }

    return {
        "level": reached,
        "score": score,
        "xp_earned": xp_earned,
        "already_completed": False,
        "attempt_id": attempt_ref.id,
    }


@router.post("/study-time")
def record_study_time(req: StudyTimeRequest, user=Depends(current_user)):
    database = firestore_db()
    _record_study_time(database, user["uid"], req.duration_seconds, req.local_date)
    return {"recorded": True, "duration_seconds": req.duration_seconds}
