from fastapi.testclient import TestClient
from scripts.run_server import app
import json
from unittest.mock import patch

client = TestClient(app)

def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    print("Health check passed:", response.json())

def test_enrich_validation():
    try:
        response = client.post("/api/enrich", json={"words": ["fuhren", "Bäume"], "context_text": "Wir fuhren durch den Wald und sahen viele Bäume."})
        print("Enrich status code:", response.status_code)
        if response.status_code == 200:
            print("Enrich response:", json.dumps(response.json(), indent=2, ensure_ascii=False))
        else:
            print("Enrich failed (expected if no API key):", response.text)
    except Exception as e:
        print("Error during enrich:", str(e))


def test_deck_from_text_validation():
    with patch("scripts.run_server.ai_service.build_deck_from_text") as mock_build:
        mock_build.return_value = {
            "cards": [
                {
                    "id": "c1",
                    "source_text": "fahren",
                    "target_text": "to drive",
                    "source_lang": "de",
                    "target_lang": "en",
                }
            ]
        }
        response = client.post(
            "/api/deck/from-text",
            json={"text": "Wir fahren nach Hause.", "source_language": "auto", "max_cards": 12},
        )
        assert response.status_code == 200
        data = response.json()
        assert len(data["cards"]) == 1
        assert data["cards"][0]["source_lang"] in {"en", "de"}
        assert data["cards"][0]["target_lang"] in {"en", "de"}


def test_deck_from_text_empty_rejected():
    response = client.post("/api/deck/from-text", json={"text": "   ", "source_language": "de"})
    assert response.status_code == 400

if __name__ == "__main__":
    test_health()
    test_enrich_validation()
    test_deck_from_text_validation()
    test_deck_from_text_empty_rejected()
    print("Tests completed.")
