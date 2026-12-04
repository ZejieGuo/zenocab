from pydantic import BaseModel, Field, HttpUrl
from typing import List, Optional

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
    definition_en: Optional[str] = Field(None, description="Brief English definition of this sense")
    definition_de: Optional[str] = Field(None, description="Brief German definition of this sense")
    synonym_en: Optional[str] = Field(None, description="A different English word or phrase with the same meaning")
    synonym_de: Optional[str] = Field(None, description="A different German word or phrase with the same meaning")


class DeckBuildResponse(BaseModel):
    cards: List[DeckCard] = Field(description="Deck cards for the Chill Session bubble matcher")
