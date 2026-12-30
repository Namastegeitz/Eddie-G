# Canopy Crossing: neural-rendering pilot, gate 2 - assessment and rebuild plan

Gate 2 of the neural-rendering skill (`.claude/skills/neural-rendering/SKILL.md`), role Gatekeeper with the Auditor's
numbers from `docs/neural/baseline.md`. **Nothing here is applied.** Gate 3 starts only after Eddie's second okay.
Written 2026-12-31.

Eddie's directive: rebuild the **whole** game through the neural rendering / neural compression layer and the techniques
next to it (assets, pipeline, rendering, models), not a patch. The game's identity, gameplay, controls, art direction,
sounds and lane stay as they are. Every number is measured against the baseline, every change has a fallback, and each
gate stops for his okay.

## 1. What is honestly possible here

Canopy Crossing ships on the web (Godot 4.7.2, GL Compatibility = WebGL 2), Android and iOS (same renderer), and desktop.

| Technique | On this game | Why |
|---|---|---|
| Neural texture compression (learned latents decoded per sample) | **Not shippable.** An offline measurement only | Vendor SDKs (NVIDIA RTX NTC and similar) need native Vulkan/D3D12 with matrix hardware (cooperative vectors). No browser and no Godot renderer runs them. The "up to 7-8x vs block compression" figure is a **vendor claim**, not ours. Decoding on load in a browser would leave the textures uncompressed in GPU memory (4 bytes/pixel instead of today's 1), so it would cost memory to save download |
| Neural rendering (a small network in a shader) | **One honest experiment**: a learned upscaler for the 3D view | WebGL 2 has no compute shaders and no matrix hardware, but a tiny network (a few hundred to a few thousand weights) runs in ordinary fragment-shader passes. Whether it pays on a phone is unknown until measured |
| Mesh shaders, virtualized geometry (Nanite-style) | **No** | Need native APIs; WebGL 2 has neither. The honest substitute is LOD chains, impostors and instancing |
| Gaussian splatting | **No** | Per-frame sorting of many splats is heavy on phones without compute; nothing in a lane-crossing game needs a captured scene |
| Neural audio (learned codecs) | **No** at run time | Godot's web export has no learned decoder; Vorbis at about 25 kbit/s mono is already small |
| WebGPU | **Flag only, nothing built** | Godot 4.7.2's web export has no WebGPU renderer (`"experimentalVK": false`). Revisit when the engine ships one |
| Texture compression, mipmaps, size limits | **Yes**, the biggest real lever for memory | Basis Universal is already on 117 textures; 31 others are stored uncompressed on the GPU |
| LOD, impostors, instancing (MultiMesh) | **Yes** | 27 of 40 models have no LOD; nothing far away is an impostor; every placed scenery model is its own draw call |
| Background loading and split packs | **Yes** | Today the page downloads all 35 MB of game data before Home |
| Model quantization | **Yes**, for vertex data and for any network we ship | 16 meshes are held at 28 bytes/vertex instead of 16; any shipped weights go 8-bit or half precision |
| Adaptive quality | **Yes** | Tiers exist but none reacts to measured frame time |
| Offline asset pipeline | **Yes** | One reproducible command for every encode, with a manifest the tests check |

Labels used in the game and the reports: Basis Universal, VRAM compression, LOD, impostors, MultiMesh and split packs are
**compression and rendering techniques, not neural**. Only the learned upscaler (a trained network runs) and the
texture-codec measurement (a network is trained) are called neural.

## 2. The baseline it is measured against (gate 1)

| What | Baseline |
|---|---|
| First visit | 75.03 MB: engine 39.51 MB (52.7%), game data 35.19 MB |
| Game data by type | textures 14.38 MB, meshes 12.93 MB, audio 6.47 MB |
| Load to Home (test browser, local) | cold 5.0 s, warm 4.5 s |
| Draw calls per frame, bird / chase / fpv | 317.0 / 318.0 / 333.6 |
| Primitives per frame | 50,358 / 636,157 / 655,894 |
| Texture memory / video memory | about 52 MB / 68-69 MB in every view |
| Frame time (llvmpipe, relative only) | 86 / 714 / 463 ms |

## 3. The rebuild, subsystem by subsystem

Each item: what it is (honest label), the expected gain **as a range to be measured**, the risk, the fallback, and its
remote switch. "Classic" means today's exact assets and code path.

### A. Delivery: engine and download

| # | Item | Expected gain (to be measured) | Risk | Fallback | Switch |
|---|---|---|---|---|---|
| A1 | **Pre-compressed engine.** Store the 39.51 MB engine gzip-compressed (measured 10.14 MB) and unpack it in the page with the browser's own `DecompressionStream`, part by part as it streams | **0 to -29.4 MB** on a first visit: the full saving if the host serves `.wasm` uncompressed today, about nothing if it already compresses in transit (not yet known) | Unpacking time on a phone (expected well under a second; measured); browsers without `DecompressionStream` | The raw parts stay in the artifact; the page uses them when unpacking is missing or fails | page setting `packed_engine` |
| A2 | **Split game data.** A core pack (Home, menus, sounds, the first levels of each starter jungle) loads before Home; the other jungles and the long songs download in the background after Home, each its own pack (`ProjectSettings.load_resource_pack`) | Game data **before Home 35.19 MB -> 12-20 MB**; total about the same | A jungle opened before its pack arrives (a short "getting the jungle ready" card); offline play needs the packs already fetched | One pack, as today | `split_packs` |
| A3 | (Optional, **needs its own yes: an engine change**) A custom web template with unused engine modules off and size optimisation | Engine **39.5 MB -> roughly 25-32 MB** raw, before A1 | Building Godot 4.7.2 from source with Emscripten in CI (hours); a module the game needs turned off by mistake | The official template | build setting |

### B. Textures

| # | Item | Expected gain | Risk | Fallback | Switch |
|---|---|---|---|---|---|
| B1 | **Re-encode the 117 model textures by role.** The 78 small ones (64 and 128 px) in Basis ETC1S, the 39 large ones (512 and 1024 px) in UASTC with tuned rate-distortion. Each texture keeps a quality floor (PSNR and SSIM against its source); the player's animals get a stricter one | Game data **12.03 MB -> 5-9 MB**; GPU memory for them **18.9 MB -> 10-19 MB** (ETC1S becomes a 4-bit-per-pixel format where the device has one) | Blockier small textures; Godot 4.7.2 may not offer ETC1S in its import settings (then the Encoder encodes offline with the Basis tool and the game loads KTX2 files) | The current encodes in a fallback pack, fetched only when the switch is off | `lean_textures` |
| B2 | **Compress the globe and earth pictures** (`earth.jpg`, `globe_map.png`, 22 close-ups) on the GPU, which hold them uncompressed today | GPU memory on Home/World/flight **-12 to -15 MB** (8.39 MB each for the two big ones today); download about the same | Banding on oceans and coastlines | Today's pictures, by switch | `lean_textures` |

### C. Geometry

| # | Item | Expected gain | Risk | Fallback | Switch |
|---|---|---|---|---|---|
| C1 | **Mesh quantization**: attribute compression for the 16 meshes held at 28 bytes/vertex (find why Godot skipped them); shadow meshes only for the models that cast shadows | Vertex memory **-2.5 to -3.2 MB**; game data **-1 to -3 MB** | A model's normals or UVs visibly shift | Today's import settings | `lean_meshes` |
| C2 | **LOD chains for the 27 models without LOD**, generated offline (mesh simplification), and LOD thresholds set for the phone's screen | 3D primitives **-20 to -45%** | Popping between levels (tuned with screenshots) | Full meshes at every distance | `lean_meshes` |
| C3 | **Impostors**: far scenery (about 12 rows ahead and beyond) drawn as camera-facing cards baked offline from 8 directions per model | 3D primitives a further **-10 to -30%**; game data **+1 to +3 MB** for the atlases | A flat look at a glance; must be invisible in fog at normal play speed | Models at every distance | `impostors` |
| C4 | **MultiMesh instancing** for placed scenery (one draw per model per row group instead of one per placement) | Draw calls **-10 to -30%** in the 3D views | Per-placement variety (tint, sway) must move to per-instance data | One node per placement, as today | `scenery_instancing` |

### D. Rendering

| # | Item | Expected gain | Risk | Fallback | Switch |
|---|---|---|---|---|---|
| D1 | **Adaptive quality by measured frame time** on the Auto graphics setting: if frames run over budget for 3 seconds, lower the 3D resolution (100 -> 75 -> 60%), then MSAA, then detail; raise again after 10 seconds of headroom. Never changes a setting the player picked | Keeps a steady frame rate on weak phones; the size depends on the phone | Visible resolution steps (no flashing; changes are gradual) | Fixed tiers, as today | `adaptive_quality` |
| D2 | **Learned upscaler (neural, experimental)**: a tiny convolutional network (about 1-3 thousand weights, 8-bit) trained **offline** on the game's own frames (each view rendered at full and reduced resolution), run as two or three fragment-shader passes where the 3D view is scaled up today | Goal: the 3D view at 60-75% resolution looking closer to full resolution than plain bilinear scaling (target +1 dB PSNR or better at equal cost) | It may cost a phone more than the lower resolution saves. **If it fails its gate it does not ship**, and the report says so | Bilinear scaling, as today | `learned_upscaler` (off by default; Settings "Experimental graphics") |
| D3 | WebGPU | Nothing to build now | - | - | none |

### E. Models (learned parts) and audio

| # | Item | Expected gain | Risk | Fallback | Switch |
|---|---|---|---|---|---|
| E1 | **Neural texture codec measurement**: a small learned codec (latent grid plus a tiny decoder network) trained offline on the four starter animals' 1024 px colour maps, compared at equal size with Basis ETC1S and UASTC | A measured answer, not a feature: bits per pixel and quality of each. Ships only if a per-sample decode in a WebGL shader also passes the frame budget on a phone (unlikely, said up front) | Time spent with no shipped gain | Nothing changes in the game | none |
| E2 | **Quantization of any shipped network** (D2): 8-bit weights, pruning of near-zero weights, distilled from a larger teacher | The upscaler's cost per pixel | Quality loss, measured | The unquantized weights | part of D2 |
| E3 | **Audio**: the long songs move into a background pack (A2). No re-encode (Godot's web export has no Opus; no learned decoder) | Before-Home download **-4 MB** (part of A2) | A song starts silent until its pack arrives (then plays) | One pack | `split_packs` |

### F. Pipeline and proof

| # | Item |
|---|---|
| F1 | **One offline encode command** (`tools/neural/encode.py`): reproduces every encode, LOD, impostor atlas and trained weight from the sources, and writes `docs/neural/manifest.json` (size, format, PSNR/SSIM per asset). No encoding or training on the player's device |
| F2 | **Verifier** (`tools/neural/verify.py`): baseline vs new for every number in section 2, plus screenshot comparisons of the key views (the existing `tools/visual_check.py`). It never grades an encode without the script |
| F3 | **Budget gates in the tests**: `run_tests.sh` checks the manifest against the budgets below and fails the run on a miss |
| F4 | **A phone test page**: a hidden "graphics test" on the web build (`?bench=1`) that runs the benchmark on Eddie's phone and shows frame time, draw calls and memory to screenshot, so real phone numbers are possible without a lab |

## 4. Budgets for gate 3 (a change that breaks one does not ship)

| Budget | Limit | Target |
|---|---|---|
| First-visit download before Home | never above 75.03 MB | 30-45 MB |
| Game data in the first download | never above the current size budget (`tests/size_budget.json`) | 12-20 MB |
| Load to Home (test browser) | no slower than +5% (5.25 s cold) | -20% |
| Draw calls, objects, primitives | never above +5% of `tests/perf_baseline.json` (decreases re-recorded on purpose, said in the commit) | primitives -30% in 3D |
| Texture memory | never above 52.2 MB | -25% |
| Texture quality | PSNR >= 38 dB and SSIM >= 0.95 vs source; the player's animals >= 42 dB and 0.98 | - |
| Key views | SSIM >= 0.97 against today's screenshots at Medium, every view | - |
| Frame time | llvmpipe no slower than baseline; on Eddie's phone (F4) no slower than today | steadier on weak phones |
| Gameplay | the 220 Journey levels identical and beatable (level sweep), all tests green, controls unchanged | - |

## 5. Tiers and fallbacks

| Tier | What it is |
|---|---|
| **Classic** | Every switch above off: today's assets and code path exactly (the originals come from a fallback pack, so they cost nothing on a normal first visit) |
| **Lean** (default when the switches are on) | Rebuilt textures and meshes, LOD, impostors, instancing, split packs, the pre-compressed engine |
| **Adaptive** | Lean plus the frame-time governor, on the Auto graphics setting |
| **Experimental** | The learned upscaler, only with Settings "Experimental graphics", until it passes its phone gate |

Reduce motion, left-handed and colourblind settings are untouched; nothing flashes. Free look (gate 0) is unaffected.

## 6. Order of work in gate 3 (each step its own commit, tests and report line)

1. Verifier, phone test page, encode command skeleton (F1, F2, F4): measure before changing anything.
2. Pre-compressed engine (A1).
3. Textures (B1, B2).
4. Meshes, LOD, impostors, instancing (C1-C4).
5. Split packs and background loading (A2, E3).
6. Adaptive quality (D1).
7. Learned upscaler experiment (D2, E2) and the texture-codec measurement (E1).
8. `docs/neural/rebuild.md`: baseline vs new for every number, what passed, what failed and was dropped.

A3 (custom engine template) only with its own separate yes.

## 7. Gate 0 (done in this round)

Free look in both 3D views: hold a finger still for a third of a second, then drag up or down, from -85 degrees (down at
the animal's feet) to +85 degrees (up into the canopy and sky); letting go eases back behind the animal. Taps and swipes
hop exactly as before. Pictures in portrait and landscape: `upgrade-shots/2026-12-31-free-look/`. Tests: phase audit
`--only=look` (44 checks).

## 8. The question for Eddie

Approve the gate 3 rebuild as planned in section 3 (everything except A3, the custom engine template, which would need its
own yes)?
