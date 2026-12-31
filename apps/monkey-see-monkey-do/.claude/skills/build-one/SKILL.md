---
name: build-one
description: "Build One: Neural Rendering + Neural Compression for Monkey See Monkey Do. Use when Ed says Build One, or when assessing, optimising or rebuilding this game through neural rendering, neural compression or an adjacent lane (splats, virtualized geometry, streaming, quantization, neural audio, procedural, adaptive quality, asset pipeline). Measured baseline first, budgets, tested fallbacks, and Ed decides at every gate."
---

# Build One — Neural Rendering + Neural Compression Skill

<!-- Ed's text, 31 Dec 2026, saved word for word. Project-specific paths, commands,
     budgets and the decision log live in ../../../build-one/, not here. -->

Do not treat this as a cosmetic pass: audit the whole game, apply the skill end to end, rebuild, test, and report measured results.

## 1. ASSESS FIRST, PROMPT ED AT GATES
- Before changing architecture, assets, or build targets, assess the current game: rendering path, asset inventory and sizes, loading/streaming, audio, platform targets, performance hot spots, and existing tests.
- Stop and prompt Ed at decision gates: any irreversible or destructive change, any material tradeoff (quality vs. size vs. performance vs. compatibility), any new dependency or paid/external service, any change to gameplay, art direction, or supported hardware, and before declaring a lane production-ready. Present options, costs, risks, and a recommendation; do not silently choose for Ed at a gate.
- Outside those gates, proceed autonomously and keep a written decision log.

## 2. MEASURE THE BASELINE BEFORE OPTIMIZING
- Record a reproducible baseline first: build/package size, per-asset-class sizes, load times, frame time / FPS on defined scenes, memory use, draw calls, texture/geometry counts, and audio size/latency where applicable.
- Use the same scenes, seeds, settings, and hardware profile for before/after comparisons. No improvement claim without a measured before/after number.

## 3. FALLBACK ALWAYS
- Every neural or compressed path must have a conventional, working fallback (standard rendering, standard textures/geometry/audio, uncompressed or conventionally compressed assets).
- If a model, codec, GPU feature, or asset fails to load, decode, or meet quality/perf thresholds, fall back automatically, log why, and keep the game playable. The fallback path must be tested, not just present in code.
- Never make the game depend on a network call or external inference service at runtime unless Ed approves that gate.

## 4. BUDGETS
- Set explicit budgets before implementation and enforce them in the build/tests where feasible: total package size, per-lane asset size, runtime memory, frame-time, load-time, decode-time, and model size.
- Report budget vs. actual for every lane. A lane that blows its budget does not ship by default; it goes back to Ed at a gate.

## 5. OFFLINE ENCODE, LIGHT RUNTIME
- Do heavy work offline/at build time: training, encoding, compression, quantization, baking, and validation belong in the asset pipeline, not on the player's machine.
- Ship only the encoded artifacts and the smallest runtime decoder/inference needed. Version every encoded artifact with its source, encoder settings, and a checksum so builds are reproducible.

## 6. LANES STAY SEPARATE
- Keep lanes independent so each can be measured, toggled, rolled back, and shipped or cut on its own merits:
  a) Neural rendering (e.g. upscaling/denoising/reconstruction where genuinely applicable).
  b) Neural compression of textures/assets.
  c) Adjacent techniques, each its own lane: Gaussian splatting, virtualized geometry, streaming, quantization, neural audio, procedural generation, adaptive quality, and the asset pipeline itself.
- No lane may silently depend on another lane's success. Shared interfaces are fine; shared failure modes are not.

## 7. HONEST LABELING
- Label everything truthfully in code, docs, UI, and reports: what is actually neural, what is conventional compression, what is procedural, what is a fallback, and what is experimental.
- Do not call conventional techniques "neural/AI" for marketing. Report quality losses, artifacts, and unsupported hardware plainly. If a technique does not beat the baseline, say so and keep the baseline.

## 8. AGENT ROLES
- Auditor: inventories the game, measures the baseline, identifies where each lane could help or hurt, and writes the assessment for Ed's first gate.
- Encoder: builds/runs the offline encode pipeline, produces versioned artifacts, and records settings, sizes, and quality metrics.
- Integrator: wires lanes into the game behind toggles with fallbacks, without breaking existing gameplay or saves.
- Verifier: independently reruns builds and tests, checks before/after measurements, exercises every fallback, and tries to break each lane (missing/corrupt assets, unsupported features, low-memory/low-end profiles).
- Gatekeeper: enforces budgets and honest labeling, maintains the decision log, prompts Ed at every gate, and has authority to block a lane that misses its budget, lacks a tested fallback, or overclaims its results.

## 9. REBUILD THE ENTIRE GAME WITH THIS STRUCTURE
- After saving Build One as the build prompt, rebuild the entire game under it: apply the assessment, implement only the lanes that clear their gates and budgets, keep fallbacks working, run the full test suite plus smoke/desktop tests, rebuild the distributable build/installer, and verify the rebuilt game matches expectations.
- Deliver a final report: baseline vs. final measurements, per-lane status (shipped / experimental / cut and why), budget table, fallback test results, honest labels for every technique used, open gates awaiting Ed, and exact commands to reproduce the build.
