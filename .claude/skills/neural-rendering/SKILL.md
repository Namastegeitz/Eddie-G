---
name: neural-rendering
description: Use when rebuilding, upgrading or optimising any of Eddie's games or apps with neural rendering, neural compression or the adjacent layer (texture compression and streaming, LOD, impostors, instancing, Gaussian splats, virtualized geometry, model quantization, neural audio, adaptive quality, asset pipelines). Gated: assess, measure and ask Eddie before applying anything.
---

# Neural rendering and neural compression

A gated pilot method for rebuilding a whole game or app through the neural
rendering / neural compression layer and the techniques next to it. Written
for Godot 4 (web, Android, iOS, desktop); the rules apply to any engine.

## Eddie's directive (2026-12-31)

For every game or project this skill goes into: **re-update, re-upgrade and
rebuild the entire game** through this layer. A full rebuild of the assets,
the pipeline, the rendering and the models, not a patch on one screen.
Preserve the game's identity, gameplay, art direction and lane. Everything
is measured against the baseline, every change has a fallback tier, and each
gate stops for Eddie's okay.

## The layer

| Area | What it is | Where it really runs today |
|---|---|---|
| Neural rendering | Small networks evaluated in shaders: neural textures and materials, radiance caches, upscaling, denoising | Native GPUs with matrix hardware (tensor cores, cooperative vectors on Vulkan/D3D12). A tiny MLP (tens to hundreds of weights) fits in any fragment shader, WebGL included, at a measurable cost per pixel |
| Neural compression | Textures stored as learned latents plus a small decoder, decoded per sample or on load. Vendors claim up to 7-8x over block compression | Vendor SDKs on native Vulkan/D3D12. No browser or Godot path ships it. Measure your own ratio and quality before quoting any number |
| Texture compression and streaming | Block formats the GPU reads directly (ETC2/ASTC on phones, S3TC/BPTC on desktop), Basis Universal (one file, transcoded on load), mipmaps, atlases, loading by distance | Everywhere. In Godot: per-texture import settings (VRAM Compressed, Basis Universal, mipmaps); streaming is your own loading code |
| Geometry | LOD chains, impostors (camera-facing cards baked from the model), instancing (MultiMesh), virtualized geometry and mesh shaders (Nanite-style clusters) | LOD, impostors and MultiMesh everywhere. Mesh shaders and virtualized geometry only on native APIs, not WebGL |
| Gaussian splatting | Scenes as millions of soft splats, sorted per frame | WebGL viewers exist, but sorting costs phones a lot. Rarely right for a game's live view |
| Models | Quantization (8-bit or 4-bit weights), pruning, distillation into a smaller student | Any learned part you ship (an MLP in a shader, an on-device model) |
| Neural audio | Learned codecs and generated sound | Offline generation is fine; learned decoders at runtime are not available in Godot web |
| Procedural plus learned | Procedural rules with a few learned parameters (palettes, densities, noise weights) | Everywhere; the learning happens offline |
| Adaptive quality | Tiers picked by device and measured frame time, changed while running | Everywhere |
| Asset pipeline | Offline tools that encode, bake, compress and check every asset reproducibly | Everywhere; all heavy encoding runs offline |

WebGPU: treat it as a flag-only experiment. Ship nothing that needs it until the
engine's web export supports it and the fallback is proven.

## Rules

1. **Assess and ask before applying.** Nothing changes until Eddie approves
   the assessment for that project.
2. **Measure, don't claim.** Every number in a report comes from this
   project's own measurement, with the command that produced it. Vendor
   figures are labelled as vendor claims.
3. **Fallback always.** Every enhancement sits behind a remote switch and a
   graphics tier. The original asset or path stays in the build and comes back
   when the switch is off, the device is weak, or the feature fails.
4. **Budget gates.** Download size, memory, frame time, draw calls and
   quality each have a number. A change that breaks one does not ship.
5. **Encode offline.** Training, encoding and baking run in tools, never on
   the player's device at start-up, unless measured as cheap.
6. **Lanes stay separate.** Each project's pilot lives in its own folder and
   branch notes. Never copy code or assets between projects (NeuroForged
   included); only this skill's text is shared.
7. **Honest labels.** Name each technique by what it is. Basis Universal is
   texture compression, not neural compression. Only call something neural
   when a trained network runs or was trained for it.
8. **Identity first.** Gameplay, controls, art direction, sounds and the
   game's character stay as they are, unless Eddie asks for a change.

## Gates

0. **Blockers first.** Fix what stops Eddie testing (a camera, a control),
   with acceptance screenshots.
1. **Inventory and baseline (read-only).** Every asset by type, format, size
   and import settings; the package and download; load time; frame time,
   draw calls, objects, primitives and memory per view; which of
   compression, mipmaps, atlases, LOD, instancing and streaming are used.
2. **Assessment: stop and ask Eddie, apply nothing.** What is honestly
   possible on each platform the game ships on, what is not and why, the
   rebuild plan with the expected gain written as a range to be measured,
   the risks and the fallback for each item.
3. **Rebuild (only after Eddie's second okay).** Flagged tiers, baseline vs
   new for every number, budgets enforced by tests, exact figures in the
   report.

Each gate ends with a link Eddie can open on his phone and one plain question.

## Agent roles

| Role | One job | Writes |
|---|---|---|
| Auditor | Inventory and baseline, read-only | The baseline report |
| Encoder | Offline encodes and bakes (compression, LODs, impostors, atlases, any trained weights) | Generated assets and the tool that makes them |
| Integrator | Wires encoded assets and tiers into the game behind switches | Game code, remote switches |
| Verifier | Measures new vs baseline: size, load, frame time, memory, visual quality (PSNR/SSIM vs the source, screenshot diffs) | The before/after table and test checks |
| Gatekeeper | Holds the gates: nothing ships without the budgets passing and Eddie's okay | The question for Eddie |

One session can play several roles, but the Verifier never grades its own
encodes without the measurement script, and the Gatekeeper never skips a gate.

## Measuring (Godot)

- Download and package: sizes of the exported `.pck` and `.wasm`, and per
  asset type from the export or the import cache.
- Load: time from page open to first game frame in a fixed test browser,
  plus the bytes fetched.
- Frame: draw calls, objects and primitives per view (`Performance`
  monitors via a benchmark scene), CPU frame time, texture and video memory
  (`RENDER_TEXTURE_MEM_USED`, `RENDER_VIDEO_MEM_USED`).
- Quality: PSNR and SSIM of each re-encoded texture against its source;
  screenshot diffs of key views.
- A software renderer in CI only gives relative numbers; real frame rates
  come from a phone, and the report says which is which.

## Report

Each gate writes `docs/neural/<gate>.md` in the project, with: what was
measured and how, the numbers, what changed (nothing before gate 3), the
link to test, and the question for Eddie.
