"""Provider adapter for reliable JSON lesson generation (Gemini or Groq)."""
import json
import re
import time

from google import genai

from ..config import settings

_gemini_client = None
_groq_client = None

_RETRY_CODES = {408, 429, 500, 502, 503, 504}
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
        try:
            from groq import Groq
        except ImportError as exc:
            raise RuntimeError(
                "Groq is selected but its package is missing. Run "
                "'pip install -r requirements.txt' inside the active backend venv."
            ) from exc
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


def _parse_json_object(raw: str) -> dict:
    """Accept a JSON object even if a model wraps it in fences or adds prose."""
    text = raw.strip()
    text = re.sub(r"^\`\`\`(?:json)?\\s*", "", text, flags=re.IGNORECASE)
    text = re.sub(r"\\s*\`\`\`$", "", text)
    start = text.find("{")
    if start < 0:
        raise ValueError("The AI response contains no JSON object.")
    # Find the matching closing brace without being confused by braces in strings.
    depth = 0
    in_string = False
    escaped = False
    end = None
    for index in range(start, len(text)):
        char = text[index]
        if in_string:
            if escaped:
                escaped = False
            elif char == "\\\\":
                escaped = True
            elif char == '"':
                in_string = False
            continue
        if char == '"':
            in_string = True
        elif char == "{":
            depth += 1
        elif char == "}":
            depth -= 1
            if depth == 0:
                end = index + 1
                break
    if end is None:
        raise ValueError("The AI response contains incomplete/truncated JSON.")
    candidate = text[start:end]
    candidate = re.sub(r",\\s*([}\\]])", r"\\1", candidate)
    parsed = json.loads(candidate)
    if not isinstance(parsed, dict):
        raise ValueError("AI response must be a JSON object.")
    return parsed


def _generate_gemini(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = _gemini().models.generate_content(
        model=model,
        contents=f"{system}\\n\\n{user}",
        config={
            "response_mime_type": "application/json",
            "max_output_tokens": max_tokens,
            "temperature": 0.2,
        },
    )
    if not response.text:
        raise RuntimeError("Gemini returned an empty response")
    return _parse_json_object(response.text)


def _generate_groq(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = _groq().chat.completions.create(
        model=model,
        messages=[
            {"role": "system", "content": system},
            {"role": "user", "content": user},
        ],
        response_format={"type": "json_object"},
        temperature=0.2,
        max_completion_tokens=max_tokens,
    )
    text = response.choices[0].message.content
    if not text:
        raise RuntimeError("Groq returned an empty response")
    return _parse_json_object(text)


def ask_json(system: str, user: str, max_tokens: int = 1200) -> dict:
    """Generate a JSON object with bounded retries and provider-model fallback."""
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
                    time.sleep(1.5)
                    continue
                # A malformed/truncated JSON response is retried once on the same model.
                if isinstance(exc, (json.JSONDecodeError, ValueError)) and attempt == 0:
                    time.sleep(0.5)
                    continue
                if code in _RETRY_CODES:
                    break
                if isinstance(exc, (json.JSONDecodeError, ValueError)):
                    break
                raise

    raise last_error or RuntimeError(f"No {provider} model available")
