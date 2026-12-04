import os

import httpx

from src.models.vocab import DeckBuildResponse

DEFAULT_MODEL = "openrouter/free"
COMPLETIONS_URL = "https://openrouter.ai/api/v1/chat/completions"

ERROR_MESSAGES = {
    400: "Check OPENROUTER_MODEL and choose a model that supports structured outputs.",
    401: "Check the OpenRouter API key in backend/.env.",
    402: "OpenRouter rejected the request because of the credit balance or key spending limit.",
    403: "The OpenRouter key or provider does not have access to this request.",
    404: "OpenRouter found no compatible provider for this model. Try another model with structured outputs.",
    429: "OpenRouter hit a rate limit. Wait and retry, or select another model.",
    503: "OpenRouter has no compatible provider available right now. Try again or switch models.",
}


class DeckGenerationError(Exception):
    """An upstream failure whose message can be shown to the user."""


def _strict_deck_schema():
    schema = DeckBuildResponse.model_json_schema()
    for shape in (schema, *schema["$defs"].values()):
        shape["additionalProperties"] = False
        shape["required"] = list(shape["properties"])
        for field in shape["properties"].values():
            field.pop("default", None)
    return schema


DECK_SCHEMA = _strict_deck_schema()


def generate_deck(instructions: str, text: str) -> DeckBuildResponse:
    key = os.environ.get("OPENROUTER_API_KEY", "").strip()
    if not key:
        raise DeckGenerationError("Set OPENROUTER_API_KEY in backend/.env and restart the server.")
    model = os.environ.get("OPENROUTER_MODEL", "").strip() or DEFAULT_MODEL

    try:
        response = httpx.post(
            COMPLETIONS_URL,
            headers={"Authorization": f"Bearer {key}"},
            json={
                "model": model,
                "messages": [
                    {"role": "system", "content": instructions},
                    {"role": "user", "content": text},
                ],
                "provider": {"require_parameters": True, "sort": "price"},
                "response_format": {
                    "type": "json_schema",
                    "json_schema": {"name": "vocabulary_deck", "strict": True, "schema": DECK_SCHEMA},
                },
            },
            timeout=45,
        )
    except httpx.RequestError as exc:
        raise DeckGenerationError("Could not reach OpenRouter. Try again.") from exc

    if not response.is_success:
        message = ERROR_MESSAGES.get(response.status_code, "OpenRouter could not generate the deck. Try again.")
        raise DeckGenerationError(message)

    try:
        payload = response.json()
        choice = payload["choices"][0]
        if choice.get("finish_reason") in {"error", "length", "content_filter"}:
            raise DeckGenerationError("OpenRouter did not return a complete deck. Try a shorter or different passage.")
        return DeckBuildResponse.model_validate_json(choice["message"]["content"])
    except (ValueError, TypeError, KeyError, IndexError, AttributeError) as exc:
        raise DeckGenerationError("OpenRouter returned an unreadable deck. Try again or switch models.") from exc
