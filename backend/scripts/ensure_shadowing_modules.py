"""Ensure every Firestore unit follows Grammar -> Vocabulary -> Listening -> Shadowing.

Run from backend/:
    python scripts/ensure_shadowing_modules.py
    python scripts/ensure_shadowing_modules.py --level A1
"""
from __future__ import annotations

import argparse
import sys
from pathlib import Path

BACKEND_DIR = Path(__file__).resolve().parents[1]
if str(BACKEND_DIR) not in sys.path:
    sys.path.insert(0, str(BACKEND_DIR))

from app.lessons import _apply_a1_curriculum_migration
from app.services.lesson_store import db as firestore_db

LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")
REQUIRED_MODULES = (
    ("grammar", "GRAMMAR", "Grammar", "8 min"),
    ("vocabulary", "VOCABULARY", "Vocabulary", "8 min"),
    ("listening", "LISTENING", "Listening", "7 min"),
    ("speaking", "VOICE_SHADOWING", "Voice Shadowing", "8 min"),
)


def _create_module(unit_ref, unit_title: str, module_type: str, base_id: str,
                  title: str, duration: str):
    modules_ref = unit_ref.collection("modules")
    module_id = base_id
    suffix = 1
    ref = modules_ref.document(module_id)
    while ref.get().exists:
        suffix += 1
        module_id = f"{base_id}_{suffix}"
        ref = modules_ref.document(module_id)

    ref.set(
        {
            "title": title,
            "description": (
                "Écouter, répéter et améliorer la prononciation."
                if module_type == "speaking"
                else f"Leçon de {title.lower()} liée au thème de cette unité."
            ),
            "type": module_type,
            "topic": f"{title}: {unit_title}",
            "duration": duration,
            "order": 0,
        },
        merge=True,
    )
    return ref.get()


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Vérifie et ordonne les quatre leçons de chaque unité Firestore."
    )
    parser.add_argument("--level", choices=LEVELS, help="Ne traiter qu'un niveau.")
    args = parser.parse_args()

    database = firestore_db()
    levels = [args.level] if args.level else list(LEVELS)
    created = 0
    reordered = 0
    completed_units = 0

    for level in levels:
        if level == "A1":
            for migration_unit in ("A1_U1", "A1_U2"):
                _apply_a1_curriculum_migration(database, level, migration_unit)

        level_ref = database.collection("levels").document(level)
        if not level_ref.get().exists:
            print(f"[SKIP] Niveau absent : {level}")
            continue

        units = list(level_ref.collection("units").stream())
        units.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))

        for unit in units:
            unit_data = unit.to_dict() or {}
            unit_title = str(
                unit_data.get("title") or unit_data.get("name") or unit.id
            ).strip()
            modules_ref = unit.reference.collection("modules")
            modules = list(modules_ref.stream())

            selected = {}
            extras = []
            for module_doc in modules:
                module_data = module_doc.to_dict() or {}
                module_type = str(module_data.get("type") or "").strip().lower()
                if module_type == "shadowing":
                    module_type = "speaking"
                if module_type in {item[0] for item in REQUIRED_MODULES} and module_type not in selected:
                    selected[module_type] = module_doc
                else:
                    extras.append(module_doc)

            for module_type, base_id, title, duration in REQUIRED_MODULES:
                if module_type not in selected:
                    selected[module_type] = _create_module(
                        unit.reference, unit_title, module_type, base_id, title, duration
                    )
                    created += 1
                    print(f"[ADD] {level}/{unit.id}/{module_type}")

            # The three core lessons come first. Any additional legacy module
            # remains available after Listening, and Shadowing is always last.
            ordered_docs = [
                selected["grammar"],
                selected["vocabulary"],
                selected["listening"],
                *extras,
                selected["speaking"],
            ]
            for order, module_doc in enumerate(ordered_docs, start=1):
                current_order = (module_doc.to_dict() or {}).get("order")
                if current_order != order:
                    module_doc.reference.set({"order": order}, merge=True)
                    reordered += 1

            completed_units += 1

    print("\n--- Résultat ---")
    print(f"Unités vérifiées : {completed_units}")
    print(f"Modules ajoutés : {created}")
    print(f"Ordres corrigés : {reordered}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
