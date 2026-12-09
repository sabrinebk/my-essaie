import json
import time

from google import genai

from ..config import settings

_client = None

_RETRY_CODES = {429, 500, 503, 504}
_SKIP_CODES = {400, 401, 403, 404}


def client():
    global _client

    if not settings.gemini_api_key:
        raise RuntimeError("GEMINI_API_KEY is missing from .env")

    if _client is None:
        _client = genai.Client(api_key=settings.gemini_api_key)

    return _client


def _models() -> list[str]:
    """Return the configured primary model followed by unique fallbacks."""
    models = [settings.llm_model.strip()]
    fallbacks = [
        item.strip()
        for item in settings.llm_fallback_models.split(",")
        if item.strip()
    ]
    # Backward compatibility with older .env files.
    if settings.llm_fallback_model.strip():
        fallbacks.append(settings.llm_fallback_model.strip())

    return list(dict.fromkeys(model for model in [*models, *fallbacks] if model))


def _generate(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = client().models.generate_content(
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


def ask_json(system: str, user: str, max_tokens: int = 1200) -> dict:
    """Generate JSON with one short retry for transient errors and model fallback."""
    last_error: Exception | None = None

    for model in _models():
        attempts = 2
        for attempt in range(attempts):
            try:
                return _generate(model, system, user, max_tokens)
            except Exception as exc:  # noqa: BLE001
                last_error = exc
                code = getattr(exc, "code", None)

                if code in _SKIP_CODES:
                    break

                if code in _RETRY_CODES and attempt < attempts - 1:
                    time.sleep(1)
                    continue

                if code in _RETRY_CODES:
                    break

                # Invalid JSON/schema and configuration errors are not retried.
                raise

    raise last_error or RuntimeError("No Gemini model available")
