import argparse
import os
import sys

# Support running this script directly from the repository root.
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), "..")))

from src.models.vocab import DeckBuildRequest
from src.services.ai_service import AIService
from src.services.openrouter import DeckGenerationError


def main() -> int:
    parser = argparse.ArgumentParser(description="Build a German–English vocabulary deck from text.")
    parser.add_argument("--text", required=True, help="Text to extract vocabulary from.")
    text = parser.parse_args().text.strip()
    if not text:
        parser.error("--text must contain a passage")

    try:
        deck = AIService().build_deck_from_text(DeckBuildRequest(text=text))
    except DeckGenerationError as exc:
        print(str(exc), file=sys.stderr)
        return 1

    if not deck.cards:
        print("No vocabulary pairs were generated.", file=sys.stderr)
        return 1

    for card in deck.cards:
        print(f"{card.source_text} — {card.target_text}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
