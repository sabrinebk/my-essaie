"""Firestore helpers for shared lessons and private learner exercises."""
from __future__ import annotations

from firebase_admin import firestore

from .firebase_admin import initialize_firebase


def db():
    """Return the Admin SDK Firestore client with explicit local credentials support."""
    initialize_firebase()
    return firestore.client()


def module_ref(database, level: str, unit_id: str, module_id: str):
    return (
        database.collection("levels")
        .document(level)
        .collection("units")
        .document(unit_id)
        .collection("modules")
        .document(module_id)
    )


def private_exercise_ref(database, uid: str, job_id: str):
    return (
        database.collection("users")
        .document(uid)
        .collection("personalizedExercises")
        .document(job_id)
    )
