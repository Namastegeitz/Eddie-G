# Build One: assessment for gate 1

> Correction, same day: the lighter monkey's "8 to 9%" below was measured on the beach only.
> Finished and measured on all four maps it saves about 5% on average (1 to 10%). See `REPORT.md`.

Game: Monkey See, Monkey Do 1.1.0 build 2, source `0f855f5`. Measured 31 December 2026.
All times come from a software renderer with no graphics card (SwiftShader, 4 CPU cores).
They are good for comparing one version with another, **not** for predicting a phone or PC.

## What the game is made of

| Part | Size | Notes |
|---|---|---|
| Web build (the whole game) | 1.22 MB (0.46 MB gzipped) | 17 files |
| Code | 1.01 MB | 0.65 MB of the source is three.js |
| Fonts | 0.05 MB | |
| Icons | 0.11 MB | app icons only |
| Texture, model and sound files | **none** | textures are painted, models built and sounds synthesised in code |
| Windows installer | 98.4 MB | nearly all Electron (the built-in browser) |

In memory with all four maps built: textures about 14.6 MB, geometry 7.0 MB, JavaScript 25.6 MB.

## Baseline (three benchmark runs, `results/baseline-bench-*.json`)

| Measure | Run 1 / 2 / 3 |
|---|---|
| Page open to playable | 2,503 / 2,943 / 3,036 ms |
| Frame draw time, all 8 map and quality pairs | 536 / 552 / 560 ms |
| Playing level 1 on Low, average frame | 73.3 / 72.7 / 72.9 ms |
| Worst first look at a map, prepared ahead | 121 / 121 / 127 ms |
| JavaScript memory after a level | 22.0 / 21.4 / 22.0 MB |

Sound delay was not measured: this machine has no audio output.

## Lanes

| Lane | Kind | Measured | Recommendation |
|---|---|---|---|
| Neural upscaler | neural | Tiny net (1,027 numbers) ties with ordinary bicubic: 34.6 against 34.7 dB. Bigger net (5,523) gains 0.3 dB. Drawing at 70% saves 97 ms a frame; the nets cost 385 and 1,190 ms. | **Cut** |
| Neural texture compression | neural | No texture files to compress. A decoder would add size. | **Cut** |
| Neural audio | neural | No sound files; everything is synthesised. | **Cut** |
| Gaussian splatting | adjacent | Splats need megabytes a scene; all four maps are code in a 1.2 MB game. Would also change the art. Not prototyped. | **Cut** |
| Virtualized geometry | adjacent | At most about 194,000 triangles a frame; aimed at millions. Not prototyped. | **Cut** |
| Streaming | adjacent | Nothing big to stream. Maps are already prepared ahead. | **Keep as is** |
| Procedural generation | procedural | Already how the game is made. | **Keep as is** |
| Adaptive quality | conventional | High at 70% sharpness: 145 ms, 34.0 dB. Medium (today's next step): 118 ms, 30.4 dB. | **Build**, behind a setting |
| Lighter monkey mesh | conventional | Two-thirds detail: 8 to 9% less frame time, 41 to 44 dB against today's picture. | **Build** for Low and Medium, behind a setting |
| Number packing (quantization) | conventional | Could save about 2.8 MB of graphics memory (worked out, not built). No visible gain. | **Not now** |
| Installer trim | packaging | Unused languages already removed (106 to 98 MB). `dxcompiler.dll` is about 6.4 MB more. | **Wait** for a real Windows test |

dB is how close a picture is to the reference (High at 100%, or today's monkey): higher is
closer, and above about 40 is very hard to see.

### What the two recommended lanes do

- **Adaptive quality.** On Auto, a slow device drops High to Medium to Low. Medium loses shadows
  and some scenery. The new steps would first try High at 85%, then High at 70% sharpness.
  Average over the maps: High 242 ms, High 85% 191, High 70% 145, Medium 118, Low 55.
  Risk: a very slow device takes two more steps (a few seconds each) to settle, so it should
  skip straight to Medium when frames are far off target.
- **Lighter monkey.** Same shapes with fewer triangles (beach on Low: 92,800 to 70,500 in the whole frame).
  Risk: round edges can look slightly faceted close up. High and Ultra stay as they are.

Fallback for both: a setting that restores exactly what the game does today.

## Mistakes caught while measuring

- The first upscaler test showed the nets winning by 3 to 4 dB. The 70% and 100% frames were up
  to a pixel apart (70% of that height wasn't a whole number), and the nets had learned to undo
  the offset. Redone at a size that divides exactly.
- The first mesh comparison had no control. Two runs of the same game scored 18 to 20 dB because
  the monkey's pose differed. Redone with the loop frozen; the control now matches exactly.

## Not known

- Speed on any real phone or graphics card. Nets may cost relatively less there.
- FSR's edge-aware upscaling was not tried, only bicubic and contrast-adaptive sharpening.
- Shimmer in motion: only still frames were compared.
