import sys
import os
import argparse
import asyncio

# Ensure the parent directory is in the PYTHONPATH
sys.path.insert(0, os.path.abspath(os.path.join(os.path.dirname(__file__), '..')))

from src.services.ai_service import AIService

def main():
    parser = argparse.ArgumentParser(description="CLI tool to extract vocabulary using Zenocab AI Engine.")
    parser.add_argument("--text", type=str, required=True, help="Text to extract vocabulary from.")
    args = parser.parse_args()

    service = AIService()
    print(f"Analyzing text: '{args.text}'...")
    
    try:
        response = service.extract_vocabulary(args.text)
        print("\nExtracted Vocabulary:")
        for item in response.items:
            print(f"- {item.word} (Difficulty: {item.difficulty_score})")
            print(f"  Definition: {item.definition}")
            print(f"  Synonyms: {', '.join(item.synonyms)}")
            print(f"  Context: \"{item.original_sentence}\"")
            print()
    except Exception as e:
        print(f"Error during extraction: {e}")

if __name__ == "__main__":
    main()
