# Zenocab Web

Zenocab’s React and TypeScript app for building English–German vocabulary decks and practicing with a timed matching game. The sample deck works without the API. Saved sessions and practice history live in the current browser. Sessions share vocabulary records and keep their own language direction. Existing browser saves migrate when you next change a deck.

Practice supports translations, definitions, synonyms, and locally illustrated picture clues when those are available for a card. The first time you select **Play sample**, it opens with one untimed match before the timed deck. Later visits start the timed deck immediately. Adaptive difficulty uses per-pair FSRS stability to shorten the match window for practiced vocabulary. The design captures and regeneration command are in [design](design/README.md).

## Run locally

Use Node.js 22.18+ and npm. From this directory:

```sh
npm ci
npm run dev
```

Open the Local URL printed by Vite. To generate decks from pasted text, a webpage link, or an imported TXT/CSV file, start the existing backend in a second terminal. From the repository root:

```sh
cd backend
uv sync --locked
.venv/bin/python -m uvicorn scripts.run_server:app --host 127.0.0.1 --port 8000
```

Set `OPENROUTER_API_KEY` in `backend/.env` using [OpenRouter API Keys](https://openrouter.ai/settings/keys). The default `OPENROUTER_MODEL=openrouter/free` uses OpenRouter’s rate-limited [free models router](https://openrouter.ai/docs/guides/routing/routers/free-router). The backend keeps the key on the server.

To switch models, edit `OPENROUTER_MODEL` in `backend/.env` and restart the backend. For a one-off comparison, override the setting in the launch command:

```sh
OPENROUTER_MODEL=mistralai/mistral-small-3.2-24b-instruct \
  .venv/bin/python -m uvicorn scripts.run_server:app --host 127.0.0.1 --port 8000
```

Use the [structured-output model catalog](https://openrouter.ai/models?supported_parameters=structured_outputs) for model IDs and current prices. The backend requests a strict deck schema and asks OpenRouter to prioritize lower-priced compatible providers for the selected model.

Vite proxies `/api` to `http://127.0.0.1:8000` by default. Set `ZENOCAB_API_TARGET` in the Vite process environment or `web/.env.local` to override it.

## Code structure

- `src/main.tsx` mounts React. `src/app/` owns the shell, navigation, and shared styles.
- `src/features/studio/` owns import, deck generation, and session management UI.
- `src/features/decks/` defines the vocabulary model and the browser storage format.
- `src/features/practice/` owns the matching game, tutorial, practice history, and sample deck.
- `src/shared/` contains utilities used across features. Node tests in `test/` cover the API request shape, storage migration and failure, and gameplay rules.

## Check and build

```sh
npm test
npm run build
npm run preview
```

The static build goes in `dist/`. For deployment, serve `/api` from the same origin by proxying to the Python backend. A separate API origin can be configured at build time with `VITE_ZENOCAB_API_BASE` and must allow requests from the frontend origin.
