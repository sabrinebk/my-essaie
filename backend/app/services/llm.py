import json
import time
from google import genai
from ..config import settings

_client = None


def client():
    global _client

    if not settings.gemini_api_key:
        raise RuntimeError("GEMINI_API_KEY is missing from .env")

    if _client is None:
        _client = genai.Client(api_key=settings.gemini_api_key)

    return _client


def _models() -> list[str]:
    models = [settings.llm_model]
    fallback = settings.llm_fallback_model.strip()
    if fallback and fallback not in models:
        models.append(fallback)
    return models


# Codes à réessayer (surcharge / limite de débit) puis à basculer sur un autre modèle.
_RETRY_CODES = {429, 500, 503, 504}
# Modèle introuvable ou retiré : inutile de réessayer, on passe au suivant.
_SKIP_CODES = {404}


def _models() -> list[str]:
    models = [settings.llm_model]
    models += [m.strip() for m in settings.llm_fallback_models.split(",") if m.strip()]
    return list(dict.fromkeys(models))


def _generate(model: str, system: str, user: str, max_tokens: int) -> dict:
    response = client().models.generate_content(
        model=model,
        contents=f"{system}\n\n{user}",
        config={
            "response_mime_type": "application/json",
            "max_output_tokens": max_tokens,
        },
    )

    if not response.text:
        raise RuntimeError("Gemini returned an empty response")

    return json.loads(response.text)


def ask_json(system: str, user: str, max_tokens: int = 700) -> dict:
    last_error: Exception | None = None

    for model in _models():
        for attempt in range(3):
            try:
                return _generate(model, system, user, max_tokens)
            except Exception as exc:  # noqa: BLE001
                last_error = exc
                code = getattr(exc, "code", None)

                if code in _SKIP_CODES:
                    break  # modèle indisponible : modèle suivant

                if code in _RETRY_CODES and attempt < 2:
                    time.sleep(2 * (attempt + 1))  # 2 s puis 4 s
                    continue

                if code in _RETRY_CODES:
                    break  # encore surchargé : modèle suivant

                raise  # autre erreur (clé invalide, JSON...) : on remonte

    raise last_error or RuntimeError("No Gemini model available")