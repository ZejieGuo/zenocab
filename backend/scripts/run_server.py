import sys
import os

# Ensure the parent directory is in the PYTHONPATH so we can import from src
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from fastapi import FastAPI, HTTPException
from src.services.ai_service import AIService
from src.services.openrouter import DeckGenerationError
from src.models.vocab import (
    DeckBuildRequest,
    DeckBuildResponse,
    DeckFromURLRequest,
)
from src.services.web_extract import WebExtractError

app = FastAPI(title="Zenocab Hybrid Edge API", version="0.2.0")
ai_service = AIService()

@app.post("/api/deck/from-text", response_model=DeckBuildResponse)
def build_deck_from_text(request: DeckBuildRequest):
    """
    Build an English–German deck from pasted text.
    """
    if not request.text or not request.text.strip():
        raise HTTPException(status_code=400, detail="Text must not be empty.")

    try:
        return ai_service.build_deck_from_text(request)
    except DeckGenerationError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail="Deck generation failed.") from exc


@app.post("/api/deck/from-url", response_model=DeckBuildResponse)
def build_deck_from_url(request: DeckFromURLRequest):
    """
    Fetch a webpage, extract main text (no images), and build an EN<->DE deck.
    """
    try:
        return ai_service.build_deck_from_url(request)
    except WebExtractError as e:
        raise HTTPException(status_code=422, detail=str(e)) from e
    except DeckGenerationError as exc:
        raise HTTPException(status_code=503, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(status_code=500, detail="Deck generation failed.") from exc


@app.get("/health")
def health_check():
    return {"status": "healthy", "service": "Zenocab Hybrid Edge AI Engine"}
