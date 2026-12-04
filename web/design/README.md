# Zenocab design references

The captures cover the studio, guided tutorial, and picture matching at desktop (1440 × 1000) and mobile (390 × 844) sizes. The capture script uses the built-in sample deck and reduced motion so the important states are easy to compare. The tutorial capture shows a selected source word. The matching capture shows picture clues.

To regenerate from the web directory, build and start a local preview:

```sh
npm ci
npx playwright-core install chromium --only-shell
npm run build
npm run preview
```

From another terminal in the same directory, run `node design/capture.mjs`. An optional argument sets the preview URL.
