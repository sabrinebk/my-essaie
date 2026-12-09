"""Speech-to-Text (Whisper) et Text-to-Speech (Azure AI Speech)."""
import subprocess
import tempfile
from functools import lru_cache
from pathlib import Path

from ..config import settings


@lru_cache(maxsize=1)
def _whisper():
    from faster_whisper import WhisperModel
    return WhisperModel(settings.whisper_model, device="cpu", compute_type="int8")


def to_wav16k(src: Path) -> Path:
    """Convertit n'importe quel format (m4a, aac, webm...) en WAV 16 kHz mono."""
    dst = src.with_suffix(".wav")
    subprocess.run(
        ["ffmpeg", "-y", "-i", str(src), "-ar", "16000", "-ac", "1", str(dst)],
        check=True, capture_output=True,
    )
    return dst


def transcribe(audio_path: Path, prompt: str | None = None) -> str:
    """`prompt` = phrase de référence : biaise Whisper vers le vocabulaire attendu."""
    segments, _ = _whisper().transcribe(
        str(audio_path), language="en", beam_size=5,
        initial_prompt=prompt, vad_filter=True,
    )
    return " ".join(s.text.strip() for s in segments).strip()


def synthesize(text: str, voice: str = "en-US-JennyNeural") -> bytes:
    """TTS Azure → octets MP3."""
    import azure.cognitiveservices.speech as speechsdk

    cfg = speechsdk.SpeechConfig(settings.azure_speech_key, settings.azure_speech_region)
    cfg.speech_synthesis_voice_name = voice
    cfg.set_speech_synthesis_output_format(
        speechsdk.SpeechSynthesisOutputFormat.Audio16Khz32KBitRateMonoMp3)
    synth = speechsdk.SpeechSynthesizer(speech_config=cfg, audio_config=None)
    result = synth.speak_text_async(text).get()
    if result.reason != speechsdk.ResultReason.SynthesizingAudioCompleted:
        raise RuntimeError(f"Azure TTS a échoué : {result.reason}")
    return result.audio_data


def azure_pronunciation_score(wav_path: Path, reference: str) -> dict | None:
    """Évaluation phonétique Azure (accuracy / fluency / completeness).
    Retourne None si Azure n'est pas configuré -> on retombe sur le score Whisper."""
    if not settings.azure_speech_key:
        return None
    import azure.cognitiveservices.speech as speechsdk

    cfg = speechsdk.SpeechConfig(settings.azure_speech_key, settings.azure_speech_region)
    audio = speechsdk.audio.AudioConfig(filename=str(wav_path))
    pa = speechsdk.PronunciationAssessmentConfig(
        reference_text=reference,
        grading_system=speechsdk.PronunciationAssessmentGradingSystem.HundredMark,
        granularity=speechsdk.PronunciationAssessmentGranularity.Word,
    )
    rec = speechsdk.SpeechRecognizer(speech_config=cfg, audio_config=audio, language="en-US")
    pa.apply_to(rec)

    # Textes longs : reconnaissance continue (recognize_once s'arrêterait à la 1re pause)
    import threading
    done, parts = threading.Event(), []

    def on_recognized(evt):
        if evt.result.reason == speechsdk.ResultReason.RecognizedSpeech:
            r = speechsdk.PronunciationAssessmentResult(evt.result)
            parts.append((r.accuracy_score, r.fluency_score))

    rec.recognized.connect(on_recognized)
    rec.session_stopped.connect(lambda e: done.set())
    rec.canceled.connect(lambda e: done.set())
    rec.start_continuous_recognition()
    done.wait(90)
    rec.stop_continuous_recognition()
    if not parts:
        return None
    acc = sum(p[0] for p in parts) / len(parts)
    flu = sum(p[1] for p in parts) / len(parts)
    return {"accuracy": acc, "fluency": flu, "overall": round(0.7 * acc + 0.3 * flu)}
