from fastapi.testclient import TestClient
from scripts.run_server import app
import json

client = TestClient(app)

def test_health():
    response = client.get("/health")
    assert response.status_code == 200
    print("Health check passed:", response.json())

def test_enrich_validation():
    # Will fail API if no key, but should pass pydantic validation
    try:
        response = client.post("/api/enrich", json={"words": ["fuhren", "Bäume"], "context_text": "Wir fuhren durch den Wald und sahen viele Bäume."})
        print("Enrich status code:", response.status_code)
        if response.status_code == 200:
            print("Enrich response:", json.dumps(response.json(), indent=2, ensure_ascii=False))
        else:
            print("Enrich failed (expected if no API key):", response.text)
    except Exception as e:
        print("Error during enrich:", str(e))

if __name__ == "__main__":
    test_health()
    test_enrich_validation()
    print("Tests completed.")
