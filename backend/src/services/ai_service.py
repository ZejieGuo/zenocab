import os
from google import genai
from google.genai import types
from src.models.vocab import EnrichRequest, EnrichResponse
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
