# Alien Protocol on Google Play: the simple checklist

12 steps in plain words, from a support Gmail to the app live on Google Play. Each step
links to its long version on the Go Live page (`../go-live/`), where every form answer is.

- Phone: https://claude.ai/artifact/MFetL1xxJZZUkWACgAGukB (private to the owner; ticks are saved
  to the owner's Claude account through the page's database, `ticks/<step id>`).
- Desktop: `index.html` saved anywhere and opened in a browser (ticks stay in that browser).
- Email: `email.html` is the same list as an email body; `small.html` (no header picture) is
  the file attached to it as `Alien-Sudoku-Google-Play-Checklist.html`.

Files:
- `steps.mjs`: the 12 steps. Keep them in step with `../go-live/steps.mjs` and `../STEP-BY-STEP.md`.
- `page.html`: the page template. `build.mjs` fills it in.
- `artifact.json`: where the page is published.

Rebuild and republish:
```bash
SIMPLE_URL=https://claude.ai/artifact/MFetL1xxJZZUkWACgAGukB node build.mjs
```
Then publish `index.html` to the slug in `artifact.json` (base_version = the live version).
