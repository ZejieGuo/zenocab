from pydantic import BaseModel, Field, HttpUrl
from typing import List, Optional

class EnrichRequest(BaseModel):
    words: List[str] = Field(..., description="List of raw German words to enrich")
    context_text: Optional[str] = Field(None, description="Optional original text where these words appeared to help with context sentences")

class EnrichedWord(BaseModel):
    original_word: str = Field(..., description="The original word as passed in")
    lemma: str = Field(..., description="The base/lemmatized form of the German word (e.g., 'fuhren' -> 'fahren')")
    definition: str = Field(..., description="Clear, concise definition of the word in English")
    sentence: str = Field(..., description="An example sentence in German using the lemma (or the original sentence from context_text if provided)")
    translation: str = Field(..., description="English translation of the example sentence")

class EnrichResponse(BaseModel):
    items: List[EnrichedWord] = Field(description="List of enriched vocabulary items")


class DeckBuildRequest(BaseModel):
    text: str = Field(..., min_length=1, description="Raw pasted source text in English or German")
    source_language: Optional[str] = Field(
        "auto",
        description="Language hint: auto, en, or de",
    )
    max_cards: int = Field(12, ge=1, le=30, description="Maximum number of deck cards to generate")


class DeckFromURLRequest(BaseModel):
    url: HttpUrl = Field(..., description="HTTP(S) page to fetch; main text is extracted for the deck")
    source_language: Optional[str] = Field(
        "auto",
        description="Language hint: auto, en, or de",
    )
    max_cards: int = Field(12, ge=1, le=30, description="Maximum number of deck cards to generate")


class DeckCard(BaseModel):
    id: str = Field(..., description="Stable identifier for a source-target pair")
    source_text: str = Field(..., description="Text shown on the source-language bubble")
    target_text: str = Field(..., description="Matching translation bubble text")
    source_lang: str = Field(..., description="Source language code, en or de")
    target_lang: str = Field(..., description="Target language code, en or de")


class DeckBuildResponse(BaseModel):
    cards: List[DeckCard] = Field(description="Deck cards for the Chill Session bubble matcher")
