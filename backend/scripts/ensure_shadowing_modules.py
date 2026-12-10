"""Ensure every Firestore unit ends with one Voice Shadowing module.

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

from app.services.lesson_store import db as firestore_db

LEVELS = ("A1", "A2", "B1", "B2", "C1", "C2")


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Ajoute un module Voice Shadowing à la fin de chaque unité Firestore."
    )
    parser.add_argument("--level", choices=LEVELS, help="Ne traiter qu'un niveau.")
    args = parser.parse_args()

    database = firestore_db()
    levels = [args.level] if args.level else list(LEVELS)
    created = 0
    reordered = 0
    skipped = 0

    for level in levels:
        level_ref = database.collection("levels").document(level)
        if not level_ref.get().exists:
            print(f"[SKIP] Niveau absent : {level}")
            continue

        units = list(level_ref.collection("units").stream())
        units.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))

        for unit in units:
            unit_data = unit.to_dict() or {}
            modules_ref = unit.reference.collection("modules")
            modules = list(modules_ref.stream())
            modules.sort(key=lambda doc: (doc.to_dict() or {}).get("order", 999))

            shadow_modules = []
            for module_doc in modules:
                module_data = module_doc.to_dict() or {}
                module_type = str(module_data.get("type") or "").strip().lower()
                if module_type in {"speaking", "shadowing"}:
                    shadow_modules.append(module_doc)

            shadow_module_ids = {doc.id for doc in shadow_modules}
            other_orders = [
                int((doc.to_dict() or {}).get("order", 0) or 0)
                for doc in modules
                if doc.id not in shadow_module_ids
            ]
            next_order = max(other_orders, default=0) + 1

            if shadow_modules:
                # Keep existing lesson content and move speaking modules after
                # Grammar, Vocabulary and Listening without duplicating them.
                for offset, module_doc in enumerate(shadow_modules):
                    target_order = next_order + offset
                    current_order = (module_doc.to_dict() or {}).get("order")
                    if current_order != target_order:
                        module_doc.reference.set({"order": target_order}, merge=True)
                        reordered += 1
                skipped += 1
                continue

            module_id = "VOICE_SHADOWING"
            suffix = 1
            new_ref = modules_ref.document(module_id)
            while new_ref.get().exists:
                suffix += 1
                module_id = f"VOICE_SHADOWING_{suffix}"
                new_ref = modules_ref.document(module_id)

            unit_title = str(
                unit_data.get("title") or unit_data.get("name") or unit.id
            ).strip()
            new_ref.set(
                {
                    "title": "Voice Shadowing",
                    "description": "Écouter, répéter et améliorer la prononciation.",
                    "type": "speaking",
                    "topic": f"Speaking practice: {unit_title}",
                    "duration": "8 min",
                    "order": next_order,
                },
                merge=True,
            )
            created += 1
            print(f"[ADD] {level}/{unit.id}/{module_id} (order={next_order})")

    print("\n--- Résultat ---")
    print(f"Modules ajoutés : {created}")
    print(f"Modules replacés à la fin : {reordered}")
    print(f"Unités déjà équipées : {skipped}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
