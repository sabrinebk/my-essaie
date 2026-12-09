"""RAG : retrouve les règles de grammaire officielles avant de laisser le LLM répondre.
Le LLM n'a plus le droit d'inventer : il doit expliquer À PARTIR des règles récupérées."""
import json
from functools import lru_cache
from pathlib import Path

import chromadb
from chromadb.utils import embedding_functions

from . import llm

DATA_DIR = Path(__file__).parent.parent / "data" / "grammar_rules"
_embed = embedding_functions.SentenceTransformerEmbeddingFunction(
    model_name="paraphrase-multilingual-MiniLM-L12-v2")  # FR + EN


@lru_cache(maxsize=1)
def _collection():
    db = chromadb.PersistentClient(path="./chroma_db")
    col = db.get_or_create_collection("grammar_rules", embedding_function=_embed)
    if col.count() == 0:  # indexation au premier lancement
        ids, docs, metas = [], [], []
        for f in DATA_DIR.glob("*.json"):
            for r in json.loads(f.read_text(encoding="utf-8")):
                ids.append(r["id"])
                docs.append(f'{r["title"]}. {r["rule"]} Exemples : {" | ".join(r["examples"])}')
                metas.append({"level": r["level"], "title": r["title"]})
        col.add(ids=ids, documents=docs, metadatas=metas)
    return col


def retrieve(query: str, level: str, k: int = 3) -> list[dict]:
    levels = ["A1", "A2", "B1", "B2", "C1"]
    allowed = levels[: levels.index(level) + 1]  # règles du niveau et inférieurs
    res = _collection().query(query_texts=[query], n_results=k,
                              where={"level": {"$in": allowed}})
    return [{"id": i, "text": d, "title": m["title"]}
            for i, d, m in zip(res["ids"][0], res["documents"][0], res["metadatas"][0])]


SYSTEM = """Tu es un professeur d'anglais bienveillant pour des francophones.
RÈGLES STRICTES :
1. Appuie-toi UNIQUEMENT sur les "RÈGLES DE RÉFÉRENCE" fournies pour expliquer la grammaire.
2. Si aucune règle ne couvre l'erreur, dis-le dans "explanation" au lieu d'inventer.
3. Compare la réponse de l'élève à la réponse correcte fournie : ne la contredis jamais.
4. Adapte le vocabulaire de l'explication au niveau CECRL de l'élève.
5. Explique en {lang}, en 3 phrases maximum, ton encourageant.
Format JSON : {{"is_correct": bool, "explanation": str, "rule_used": str|null, "tip": str|null}}"""


def explain(req) -> dict:
    query = " ".join(filter(None, [req.topic, req.question, req.user_answer, req.correct_answer]))
    rules = retrieve(query, req.level)
    context = "\n".join(f'- [{r["id"]}] {r["text"]}' for r in rules) or "(aucune règle trouvée)"
    user = (f"NIVEAU: {req.level}\nTYPE: {req.exercise_type}\nQUESTION: {req.question}\n"
            f"RÉPONSE ÉLÈVE: {req.user_answer}\nRÉPONSE CORRECTE: {req.correct_answer}\n\n"
            f"RÈGLES DE RÉFÉRENCE:\n{context}")
    out = llm.ask_json(SYSTEM.format(lang="français" if req.language == "fr" else req.language), user)
    out["sources"] = [r["id"] for r in rules]
    return out
