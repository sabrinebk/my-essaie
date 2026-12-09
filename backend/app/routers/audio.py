import shutil
import tempfile
from pathlib import Path

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from fastapi.responses import Response
from pydantic import BaseModel

from ..auth import current_user
from ..schemas import PronunciationResult
from ..services import pronunciation, speech

router = APIRouter(prefix="/audio", tags=["audio"])
MAX_BYTES = 5 * 1024 * 1024  # 5 Mo


@router.post("/shadowing", response_model=PronunciationResult)
async def shadowing(
    audio: UploadFile = File(..., description="Enregistrement de l'élève (m4a/wav/aac)"),
    reference_text: str = Form(..., description="Phrase que l'élève devait répéter"),
    user=Depends(current_user),
):
    """Reçoit l'audio → Whisper (transcription) → comparaison mot à mot → score."""
    with tempfile.TemporaryDirectory() as tmp:
        src = Path(tmp) / (audio.filename or "rec.m4a")
        with src.open("wb") as f:
            shutil.copyfileobj(audio.file, f)
        if src.stat().st_size > MAX_BYTES:
            raise HTTPException(413, "Fichier audio trop volumineux (5 Mo max)")
        try:
            wav = speech.to_wav16k(src)
        except Exception:
            raise HTTPException(400, "Format audio illisible")
        transcript = speech.transcribe(wav, prompt=reference_text)
        azure = speech.azure_pronunciation_score(wav, reference_text)
    return pronunciation.compare(reference_text, transcript, azure)


class TTSRequest(BaseModel):
    text: str
    voice: str = "en-US-JennyNeural"


@router.post("/tts")
async def tts(req: TTSRequest, user=Depends(current_user)):
    """Texte → MP3 (utilisé par Listening ; l'app met le fichier en cache local)."""
    if len(req.text) > 500:
        raise HTTPException(400, "Texte trop long")
    return Response(speech.synthesize(req.text, req.voice), media_type="audio/mpeg")
