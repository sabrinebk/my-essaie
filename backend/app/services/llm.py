"""Small provider adapter for JSON lesson generation (Gemini or Groq)."""
import json
import time

from google import genai
from groq import Groq

from ..config import settings

_gemini_client = None
_groq_client = None

_RETRY_CODES = {429, 500, 503, 504}
_SKIP_CODES = {400, 401, 403, 404}


def _gemini():
    global _gemini_client
    if not settings.gemini_api_key:
        raise RuntimeError("GEMINI_API_KEY is missing from backend/.env")
    if _gemini_client is None:
        _gemini_client = genai.Client(api_key=settings.gemini_api_key)
    return _gemini_client


def _groq():
    global _groq_client
    if not settings.groq_api_key:
        raise RuntimeError("GROQ_API_KEY is missing from backend/.env (LLM_PROVIDER=groq)")
    if _groq_client is None:
        _groq_client = Groq(api_key=settings.groq_api_key)
    return _groq_client


def _models() -> list[str]:
    models = [settings.llm_model.strip()]
    fallbacks = [
        item.strip()
        for item in settings.llm_fallback_models.split(",")
        if item.strip()
    ]
    if settings.llm_fallback_model.strip():
        fallbacks.append(settings.llm_fallback_model.strip())
    return list(dict.fromkeys(model for model in [*models, *fallbacks] if model))


def _generate_gemini(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = _gemini().models.generate_content(
        model=model,
        contents=f"{system}\n\n{user}",
        config={
            "response_mime_type": "application/json",
            "max_output_tokens": max_tokens,
            "temperature": 0.35,
        },
    )
    if not response.text:
        raise RuntimeError("Gemini returned an empty response")
    parsed = json.loads(response.text)
    if not isinstance(parsed, dict):
        raise ValueError("Gemini response must be a JSON object")
    return parsed


def _generate_groq(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = _groq().chat.completions.create(
        model=model,
        messages=[
            {"role": "system", "content": system},
            {"role": "user", "content": user},
        ],
        response_format={"type": "json_object"},
        temperature=0.35,
        max_completion_tokens=max_tokens,
    )
    text = response.choices[0].message.content
    if not text:
        raise RuntimeError("Groq returned an empty response")
    parsed = json.loads(text)
    if not isinstance(parsed, dict):
        raise ValueError("Groq response must be a JSON object")
    return parsed


def ask_json(system: str, user: str, max_tokens: int = 1200) -> dict:
    """Generate JSON using the configured provider with bounded transient retries."""
    provider = settings.llm_provider.strip().lower()
    if provider == "gemini":
        models = _models()
        generate = _generate_gemini
    elif provider == "groq":
        models = [settings.groq_model.strip()]
        generate = _generate_groq
    else:
        raise RuntimeError("LLM_PROVIDER must be either 'gemini' or 'groq'")

    last_error: Exception | None = None
    for model in models:
        for attempt in range(2):
            try:
                return generate(model, system, user, max_tokens)
            except Exception as exc:  # noqa: BLE001
                last_error = exc
                code = getattr(exc, "status_code", None) or getattr(exc, "code", None)
                if code in _SKIP_CODES:
                    break
                if code in _RETRY_CODES and attempt == 0:
                    time.sleep(1)
                    continue
                if code in _RETRY_CODES:
                    break
                raise

    raise last_error or RuntimeError(f"No {provider} model available")
