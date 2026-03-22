import os
import hashlib
from src.models.vocab import (
    EnrichRequest,
    EnrichResponse,
    DeckBuildRequest,
    DeckBuildResponse,
    DeckCard,
    DeckFromURLRequest,
)
from dotenv import load_dotenv

load_dotenv()

class AIService:
    def __init__(self):
        # Assumes GEMINI_API_KEY is defined in the environment.
        # We initialize lazily so the server can start without the key.
        self._client = None
        self.model_id = "gemini-2.5-flash"

    @property
    def client(self):
        if self._client is None:
            try:
                from google import genai
            except ImportError as exc:
                raise ValueError("google-genai is not installed. Run `uv sync` in backend/.") from exc

            api_key = os.environ.get("GEMINI_API_KEY")
            if not api_key:
                raise ValueError("GEMINI_API_KEY environment variable is not set. Please add it to your .env file.")
            self._client = genai.Client(api_key=api_key)
        return self._client

    def enrich_words(self, request: EnrichRequest) -> EnrichResponse:
        """
        Enriches a list of German words. Lemmatizes them, gets definitions,
        and provides example sentences (using context_text if provided).
        """
        from google.genai import types

        words_list = ", ".join(request.words)
        context_prompt = ""
        if request.context_text:
            context_prompt = f"\n\nContext where these words appeared (use this to help define and construct sentences if applicable):\n{request.context_text}"
            
        prompt = f"""
        You are a German language expert. Enrich the following list of German words:
        {words_list}
        {context_prompt}
        
        For each word, provide:
        1. The original word as provided.
        2. The lemma: the base/lemmatized dictionary form (e.g. 'fuhren' -> 'fahren').
        3. A clear definition in English.
        4. An example sentence in German using the lemma. If context was provided, try to use the original sentence or a variation of it.
        5. The English translation of the example sentence.
        """

        response = self.client.models.generate_content(
            model=self.model_id,
            contents=prompt,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                response_schema=EnrichResponse,
                temperature=0.1,
            ),
        )
        
        return EnrichResponse.model_validate_json(response.text)

    def build_deck_from_text(self, request: DeckBuildRequest) -> DeckBuildResponse:
        """
        Builds an EN<->DE deck from pasted text.
        """
        from google.genai import types

        source_hint = (request.source_language or "auto").lower()
        if source_hint not in {"auto", "en", "de"}:
            source_hint = "auto"

        prompt = f"""
        You are a bilingual German-English vocabulary tutor.
        Build a compact vocabulary deck from the input text.

        Requirements:
        - Infer source language when source_language is "auto".
        - source_lang and target_lang must be either "en" or "de".
        - target_lang must be the opposite of source_lang.
        - Extract useful vocabulary entries from the text (single words or short phrases).
        - Normalize obvious inflections to useful learning entries where appropriate.
        - Deduplicate near-identical entries.
        - Return at most {request.max_cards} cards.
        - Keep text concise and natural for learners.
        - id should be short and stable for the pair.

        Input:
        source_language={source_hint}
        text:
        {request.text}
        """

        response = self.client.models.generate_content(
            model=self.model_id,
            contents=prompt,
            config=types.GenerateContentConfig(
                response_mime_type="application/json",
                response_schema=DeckBuildResponse,
                temperature=0.2,
            ),
        )

        raw = DeckBuildResponse.model_validate_json(response.text)
        normalized_cards = []
        seen = set()

        for card in raw.cards:
            source_text = card.source_text.strip()
            target_text = card.target_text.strip()
            if not source_text or not target_text:
                continue

            source_lang = card.source_lang.lower().strip()
            target_lang = card.target_lang.lower().strip()
            if source_lang not in {"en", "de"} or target_lang not in {"en", "de"} or source_lang == target_lang:
                if source_hint == "de":
                    source_lang, target_lang = "de", "en"
                elif source_hint == "en":
                    source_lang, target_lang = "en", "de"
                else:
                    source_lang, target_lang = "de", "en"

            dedupe_key = (source_text.casefold(), target_text.casefold(), source_lang, target_lang)
            if dedupe_key in seen:
                continue
            seen.add(dedupe_key)

            stable_id = card.id.strip()
            if not stable_id:
                digest = hashlib.sha1(f"{source_text}|{target_text}|{source_lang}|{target_lang}".encode("utf-8")).hexdigest()
                stable_id = digest[:12]

            normalized_cards.append(
                DeckCard(
                    id=stable_id,
                    source_text=source_text,
                    target_text=target_text,
                    source_lang=source_lang,
                    target_lang=target_lang,
                )
            )

            if len(normalized_cards) >= request.max_cards:
                break

        return DeckBuildResponse(cards=normalized_cards)

    def build_deck_from_url(self, request: DeckFromURLRequest) -> DeckBuildResponse:
        from src.services.web_extract import fetch_and_extract_text

        url_str = str(request.url)
        text = fetch_and_extract_text(url_str)
        inner = DeckBuildRequest(
            text=text,
            source_language=request.source_language,
            max_cards=request.max_cards,
        )
        return self.build_deck_from_text(inner)
