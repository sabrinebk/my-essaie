"""Compare la transcription Whisper à la phrase de référence, mot par mot."""
import re
from difflib import SequenceMatcher

from ..schemas import PronunciationResult, WordScore


def _tokens(text: str) -> list[str]:
    return re.findall(r"[a-z']+", text.lower())


def compare(reference: str, transcript: str, azure: dict | None = None) -> PronunciationResult:
    ref, hyp = _tokens(reference), _tokens(transcript)
    sm = SequenceMatcher(a=ref, b=hyp)
    words: list[WordScore] = []
    ok = 0
    for tag, i1, i2, j1, j2 in sm.get_opcodes():
        if tag == "equal":
            for w in ref[i1:i2]:
                words.append(WordScore(word=w, status="correct")); ok += 1
        elif tag == "replace":
            heard = hyp[j1:j2]
            for k, w in enumerate(ref[i1:i2]):
                words.append(WordScore(word=w, status="wrong",
                                       heard=heard[k] if k < len(heard) else None))
        elif tag == "delete":
            for w in ref[i1:i2]:
                words.append(WordScore(word=w, status="missing"))
        # "insert" (mots en trop) : ignorés dans le score
    whisper_score = round(100 * ok / max(len(ref), 1))
    score = round(azure["overall"]) if azure else whisper_score

    if score >= 90:
        fb = "Excellent ! Ta prononciation est très claire."
    elif score >= 70:
        bad = [w.word for w in words if w.status != "correct"][:3]
        fb = f"Bien joué ! Retravaille : {', '.join(bad)}." if bad else "Bien joué !"
    else:
        fb = "Écoute à nouveau la phrase puis répète plus lentement."
    return PronunciationResult(transcript=transcript, reference=reference,
                               score=score, words=words, feedback=fb)
