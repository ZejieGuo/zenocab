from pydantic import BaseModel, Field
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
