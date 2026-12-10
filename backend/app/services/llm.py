import json
from anthropic import Anthropic

from ..config import settings

_client: Anthropic | None = None


def client() -> Anthropic:
    global _client
    if _client is None:
        _client = Anthropic(api_key=settings.anthropic_api_key)
    return _client


def ask_json(system: str, user: str, max_tokens: int = 700) -> dict:
    """Appelle le LLM et force une réponse JSON."""
    msg = client().messages.create(
        model=settings.llm_model, max_tokens=max_tokens,
        system=system + "\nRéponds UNIQUEMENT avec un objet JSON valide, sans markdown.",
        messages=[{"role": "user", "content": user}],
    )
    text = msg.content[0].text.strip().removeprefix("```json").removesuffix("```").strip()
    return json.loads(text)
