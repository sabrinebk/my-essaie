"""Pré-génère les leçons communes Firestore pour les niveaux/unités du cursus.

Run from the backend directory:
    python scripts/pregenerate_lessons.py
    python scripts/pregenerate_lessons.py --level A1
    python scripts/pregenerate_lessons.py --level A1 --unit unit_1
    python scripts/pregenerate_lessons.py --force
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

# Make "app" importable when this script is launched from backend/.
BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.config import settings
from app.lessons import (
    LessonReq,
    _apply_a1_curriculum_migration,
    _generate_shared_lesson,
    _lesson_content_version,
    _shared_ready,
)
from app.services.lesson_store import db as firestore_db, module_ref

LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")


def main() -> int:
    parser = argparse.ArgumentParser(description="Pré-générer le contenu pédagogique partagé.")
    parser.add_argument("--level", choices=LEVELS, help="Ne traiter qu'un niveau.")
    parser.add_argument("--unit", help="ID exact d'une unité Firestore.")
    parser.add_argument("--force", action="store_true", help="Régénérer même si le cache est valide.")
    args = parser.parse_args()

    database = firestore_db()
    levels = [args.level] if args.level else list(LEVELS)
    generated = 0
    skipped = 0
    failed = 0

    print(f"Fournisseur IA : {settings.llm_provider}")
    print(f"Version de base du contenu : {settings.lesson_content_version}")
    print(
        "Mode forcé : toutes les leçons du niveau ciblé seront régénérées."
        if args.force
        else "Mode cache : seules les leçons obsolètes seront régénérées."
    )

    for level in levels:
        # Apply the A1 curriculum metadata migration before reading modules so the
        # new A1_U1/A1_U2 structure is present in Firestore before generation.
        if level == "A1":
            for migration_unit in ("A1_U1", "A1_U2"):
                if args.unit is None or args.unit == migration_unit:
                    _apply_a1_curriculum_migration(database, level, migration_unit)

        units = list(database.collection("levels").document(level).collection("units").stream())
        for unit_doc in units:
            if args.unit and unit_doc.id != args.unit:
                continue

            modules = list(unit_doc.reference.collection("modules").stream())
            modules.sort(key=lambda item: (item.to_dict() or {}).get("order", 999))
            for module_doc in modules:
                data = module_doc.to_dict() or {}
                raw_type = str(data.get("type") or "").strip().lower()
                lesson_type = "speaking" if raw_type in {"speaking", "shadowing"} else raw_type
                if lesson_type not in {"grammar", "listening", "speaking", "vocabulary"}:
                    continue

                topic = str(data.get("topic") or data.get("title") or module_doc.id).strip()
                req = LessonReq(
                    level=level,
                    unit_id=unit_doc.id,
                    module_id=module_doc.id,
                    type=lesson_type,
                    topic=topic,
                )
                ref = module_ref(database, level, unit_doc.id, module_doc.id)
                existing = ref.get().to_dict() or {}
                if not args.force and _shared_ready(existing, req):
                    print(f"[CACHE] {level}/{unit_doc.id}/{module_doc.id}")
                    skipped += 1
                    continue

                print(f"[GEN]   {level}/{unit_doc.id}/{module_doc.id} v{_lesson_content_version(req)} ({lesson_type}: {topic})")
                _generate_shared_lesson(req.model_dump())
                updated = ref.get().to_dict() or {}
                if _shared_ready(updated, req):
                    generated += 1
                    print("        OK")
                else:
                    failed += 1
                    print(f"        ECHEC: {updated.get('generationError', 'contenu non valide')}")

    print("\n--- Résultat ---")
    print(f"Générées : {generated}")
    print(f"Déjà en cache : {skipped}")
    print(f"Échecs : {failed}")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
