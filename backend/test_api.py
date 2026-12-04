import json
from unittest.mock import patch

import httpx
from fastapi.testclient import TestClient

from scripts.run_server import app

client = TestClient(app)

def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    print("Health check passed:", response.json())

def test_deck_routes_use_openrouter_and_configured_model():
    passage = "Wir fahren nach Hause."
    card = {
        "id": "c1",
        "source_text": " fahren ",
        "target_text": "to drive",
        "source_lang": "de",
        "target_lang": "en",
        "definition_en": "To operate a vehicle.",
        "definition_de": "Ein Fahrzeug steuern.",
        "synonym_en": None,
        "synonym_de": None,
    }
    models = []

    def respond(request):
        body = json.loads(request.content)
        assert request.url.host == "openrouter.ai"
        assert request.url.path == "/api/v1/chat/completions"
        assert request.headers["Authorization"] == "Bearer test"
        assert body["messages"][-1] == {"role": "user", "content": passage}
        assert body["provider"] == {"require_parameters": True, "sort": "price"}
        schema_format = body["response_format"]
        assert schema_format["type"] == "json_schema"
        assert schema_format["json_schema"]["strict"] is True
        deck_item = schema_format["json_schema"]["schema"]["$defs"]["DeckCard"]
        assert "synonym_en" in deck_item["required"]
        assert deck_item["additionalProperties"] is False
        models.append(body["model"])
        return httpx.Response(200, json={"choices": [{
            "finish_reason": "stop",
            "message": {"content": json.dumps({"cards": [card]})},
        }]})

    with httpx.Client(transport=httpx.MockTransport(respond)) as upstream:
        with patch("src.services.openrouter.httpx.post", side_effect=upstream.post), patch(
            "src.services.web_extract.fetch_and_extract_text", return_value=passage,
        ):
            for path, payload, model in (
                ("from-text", {"text": passage}, ""),
                ("from-url", {"url": "https://example.com/"}, "mistralai/mistral-small-3.2-24b-instruct"),
            ):
                with patch.dict("os.environ", {"OPENROUTER_API_KEY": "test", "OPENROUTER_MODEL": model}):
                    response = client.post(f"/api/deck/{path}", json=payload)
                assert response.status_code == 200, response.json()
                assert response.json()["cards"] == [dict(card, source_text="fahren")]
    assert models == ["openrouter/free", "mistralai/mistral-small-3.2-24b-instruct"]


def test_provider_errors_use_safe_actionable_messages():
    upstream_text = "Upstream error containing a private value"
    for status, expected in (
        (401, "OpenRouter API key"),
        (402, "credit balance"),
        (404, "no compatible provider"),
        (429, "rate limit"),
    ):
        upstream = httpx.Response(status, json={"error": {"message": upstream_text}})
        with patch.dict("os.environ", {"OPENROUTER_API_KEY": "test"}), patch(
            "src.services.openrouter.httpx.post", return_value=upstream,
        ):
            response = client.post("/api/deck/from-text", json={"text": "Wir fahren nach Hause."})
        assert response.status_code == 503
        assert expected in response.json()["detail"]
        assert upstream_text not in response.text


def test_deck_from_text_empty_rejected():
    response = client.post("/api/deck/from-text", json={"text": "   ", "source_language": "de"})
    assert response.status_code == 400

if __name__ == "__main__":
    test_health()
    test_deck_routes_use_openrouter_and_configured_model()
    test_provider_errors_use_safe_actionable_messages()
    test_deck_from_text_empty_rejected()
    print("Tests completed.")
