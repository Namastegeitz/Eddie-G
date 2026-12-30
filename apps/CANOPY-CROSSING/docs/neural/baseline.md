# Canopy Crossing: neural-rendering pilot, gate 1 - inventory and baseline

Gate 1 of the neural-rendering skill (`.claude/skills/neural-rendering/SKILL.md`), role Auditor. Read-only: no game file, setting, save
or remote switch was changed. Written 2026-12-30. Gate 2 (assessment) has not started.

## Summary

The shipped web build is **75.03 MB on a first visit: the engine is 39.51 MB and the game data 35.19 MB**. Inside the game data,
textures take 41% (14.38 MB), model meshes 37% (12.93 MB) and audio 18% (6.47 MB); 71% of it comes from `assets/models` (the 40
Meshy models and their 117 textures). Nothing in the game is neural today. The only texture compression in use is Basis Universal
(block texture compression, not neural), on the 117 model textures; in the game data those are stored as UASTC with Zstd and take
12.03 MB, 2.56 times their 4.70 MB WebP sources. No texture uses Godot's VRAM-compressed mode, there are no texture atlases,
MultiMesh instancing is used only for small fauna and particles, 13 of the 40 models ended up with LOD levels, and all loading is
synchronous on first use. The benchmark matches `tests/perf_baseline.json` within 3% (PERF OK): about 317-334 draw calls per frame
in every view, 0.64-0.66 million primitives per frame in the two 3D views against 0.05 million in bird's-eye, and about 52 MB of
texture memory in every view (the 3D world is already built while you play in bird's-eye). In a phone-sized test browser served from
this machine, Home reported itself 5.0 s after the page opened (cold cache) and 4.5 s (warm). All times here come from software
renderers (llvmpipe for the game, SwiftShader in the browser) on a 4-core container that another job was also using: they compare
runs here, they are not a phone's.

## Headline numbers

| What | Number | How measured |
|---|---|---|
| Engine (`index.wasm`, shipped as `index.part0-2.wasm`) | **39.51 MB** (39,514,754 B), plus 0.29 MB of `index.js` and audio worklets | file sizes, `SIZES` in `canopy-crossing.html` |
| Game data (`index.pck`, shipped as `index-gamedata0-2.wasm`) | **35.19 MB** (35,194,832 B), 915 files | file sizes; pack parsed by `tools/neural/pck_list.py` |
| First visit, all files | **75.03 MB** in 11 requests | bytes served, `tools/neural/load_time.js` |
| Textures | 148 shipped images, **6.64 MB** as source files, **14.38 MB** in the game data | `inventory.py`, `pck_list.py` |
| 3D models | 40 `.glb`, **23.92 MB** as source (4.70 MB of it embedded textures), **12.93 MB** of meshes in the game data | `inventory.py`, `pck_list.py` |
| Audio | 73 Ogg Vorbis files, **5.73 MB**, 30.9 minutes; **6.47 MB** in the game data | `inventory.py`, `pck_list.py` |
| Load to Home (Chromium + SwiftShader, served from this machine) | **cold 5.0 s, warm 4.5 s** (a second warm run 4.2 s) | `load_time.js` |
| Draw calls per frame, bird / chase / fpv | **317.0 / 318.0 / 333.6** (worst frame 357 / 334 / 346) | benchmark, Medium, 720x1280 |
| Primitives per frame, bird / chase / fpv | **50,358 / 636,157 / 655,894** | benchmark |
| Texture memory, bird / chase / fpv | **51.8 / 52.2 / 52.2 MB** (video memory 67.8 / 68.9 / 68.6 MB) | `RENDER_TEXTURE_MEM_USED`, `RENDER_VIDEO_MEM_USED` (llvmpipe) |
| Frame time, bird / chase / fpv (llvmpipe, relative only) | 86 / 714 / 463 ms | benchmark wall clock |

## What was measured, and on what

- **Web package**: `build/web_artifact/` as it is, page label "Build 2026-12-30 - 28cfce34", files dated 2026-12-30 19:26 UTC. The
  three game-data parts joined are byte-identical to `build/web/index.pck` (sha256 `d5ed9e328f77...` for both).
- **Source inventory and benchmark**: a clean copy of the committed project at HEAD `1a09708a`, made with `git archive` in the
  scratch folder, with the project's own import cache (`.godot/`) copied in. Reason: while this audit ran, another job had uncommitted
  changes in the working tree (`content/onboarding.json`, `content/remote_config.json`, `scripts/ui/game_screen.gd`,
  `scripts/ui/settings_screen.gd`, `scripts/view/world_view_3d.gd`, `tests/phase_audit.gd`, new `tools/look_sheet.*`). Assets are
  identical between HEAD and the working tree (`git diff --quiet 1a09708a -- apps/CANOPY-CROSSING/assets`). The copy used its own
  user-data folder (`custom_user_dir_name="canopy_neural_bench"` in the copy's `project.godot`), so no save or setting of the project
  was touched.
- **Machines**: this container, 4 cores, Godot 4.7.2 stable. The game ran on Mesa llvmpipe 25.2.8 (OpenGL 4.5 core, software) under
  `xvfb-run`; the browser was Playwright Chromium with ANGLE on SwiftShader (software WebGL 2). Another job's phase audits were
  running at the same time (load average 2.4 to 7.6), which affects times, not counts.
- **Software renderer**: every time in this report (frame times, load times) is relative: it compares runs on this machine. Draw
  calls, objects, primitives, bytes and memory are what the engine was asked to do and hold. Real frame rates and load times come
  from a phone; none was available here.

### Commands

`S` is any scratch folder (here `/tmp/claude-0/s/062069017596/scratchpad/neural`); commands run from `apps/CANOPY-CROSSING` unless
they `cd`.

```sh
# 0. a clean copy of the committed project (HEAD 1a09708a) with the project's import cache
cd /home/user/Eddie-G && git archive 1a09708a apps/CANOPY-CROSSING | tar -x -C $S/head
P=$S/head/apps/CANOPY-CROSSING; cp -a apps/CANOPY-CROSSING/.godot $P/.godot
mkdir -p $P/tools/neural && cp apps/CANOPY-CROSSING/tools/neural/* $P/tools/neural/
# (then in $P/project.godot: config/use_custom_user_dir=true, config/custom_user_dir_name="canopy_neural_bench")

# 1. assets by type (in the clean copy; also run in the working tree, same exported numbers)
(cd $P && python3 tools/neural/inventory.py --json $S/inventory_head.json --md $S/inventory_head.md)

# 2. package: join the game data, check it, list it
cat build/web_artifact/index-gamedata0.wasm build/web_artifact/index-gamedata1.wasm build/web_artifact/index-gamedata2.wasm > $S/index.pck
sha256sum $S/index.pck build/web/index.pck
python3 -I tools/neural/pck_list.py $S/index.pck --deflate --json $S/pck.json --md $S/pck.md
gzip -6 -c build/web/index.wasm | wc -c; gzip -6 -c build/web/index.pck | wc -c

# 3. load time: cold, warm, warm with --assume-gpu
node tools/neural/load_time.js build/web_artifact $S/load.json $S/chrome_profile --gpu-home

# 4. frame and memory: the project's benchmark (tools/benchmark.gd, inherited unchanged) plus memory monitors, as run_tests.sh runs it
(cd $P && timeout 1800 xvfb-run -a -s "-screen 0 800x1400x24" godot --path . --rendering-driver opengl3 --audio-driver Dummy \
  --resolution 720x1280 --fixed-fps 60 res://tools/neural/bench_mem.tscn -- --no-boot --graphics=medium --frames=90 \
  --out=$S/bench.json --neural-out=$S/neural.json)
python3 tools/bench_check.py $S/bench.json            # compare with tests/perf_baseline.json (no --record)
python3 tools/neural/frame_tables.py $S/bench.json $S/neural.json --inventory $S/inventory_head.json --pck $S/pck.json

# 5. what is already used (each line's hits are in section 5)
G='--include=*.gd --include=*.tscn --include=*.tres --include=*.gdshader --include=*.godot --include=*.cfg'
for pat in 'AtlasTexture' 'sprite_sheet\|spritesheet\|hframes\|vframes' 'visibility_range' 'lod_bias' 'lod_threshold\|mesh_lod' \
  'generate_lods' 'MultiMesh' 'load_threaded_request\|load_threaded_get' 'ResourceLoader\.' 'preload(' '_bake\b\|func _bake' \
  'ImageTexture\.' 'ViewportTexture\|SubViewport' 'cast_shadow' 'texture_filter\|anisotropic' 'msaa\|MSAA' 'scaling_3d\|scale_3d' \
  'Engine.max_fps\|fps_cap' 'occlusion\|OccluderInstance' 'instance_shader_parameter\|instance uniform'; do
  grep -rn $G -e "$pat" scripts autoload scenes assets addons project.godot; done
grep -rniE "impostor|billboard|neural|onnx|tflite|mlp\b|tensor" scripts autoload assets/shaders addons --include=*.gd --include=*.gdshader --include=*.cfg
grep -rn "get_frames_per_second\|adaptive\|downgrade" scripts autoload --include=*.gd
grep -rh '"sprite": *"[^"]' content | wc -l
```

The helpers are in `tools/neural/` (not exported: `tools/*` is in every preset's exclude filter):

| File | What it does |
|---|---|
| `inventory.py` | Walks the project, counts files and bytes per type, reads each texture's pixel size and `.import`, parses each `.glb` (JSON chunk: accessors, images), Ogg durations |
| `pck_list.py` | Parses a Godot 4.7 `.pck` (format 4) and each `.ctex` header; by type, by source folder, texture storage, biggest entries; `--deflate` shows how much each kind still compresses |
| `load_time.js` | Serves `build/web_artifact` with cache headers, opens the page as a first-time visitor in a 390x844 touch browser, times the page's own loader marks, counts bytes |
| `bench_mem.tscn` / `.gd` | Extends `tools/benchmark.gd` unchanged and adds per-view memory and render-time monitors, the GPU format of sample textures, and each model's meshes as the renderer holds them |
| `frame_tables.py` | Formats the benchmark output next to `tests/perf_baseline.json` |

## 1. Assets by type

Source tree, committed state (HEAD `1a09708a`), leaving out `build/`, `BUILDS/`, `.godot/`, `upgrade-shots/`, `tests/visual/`, `docs/`,
`store-kit/`, `LAUNCH/`, `tools/neural/` (this audit) and `android/` (Godot's generated Gradle template, 1.4 GB, a copy of the exported
game; not in git). "Exported" leaves out what the export presets exclude (`tools/*`, `tests/*`, ...) and folders with a `.gdignore`.
(The working tree also holds a local, uncommitted `tools/meshy/raw/fauna_elephant.glb`, 10.69 MB, not exported.)

| Type | Files | MB | Files exported | MB exported |
|---|---:|---:|---:|---:|
| texture | 192 | 11.35 | 148 | 6.64 |
| model | 40 | 23.92 | 40 | 23.92 |
| audio | 73 | 5.73 | 73 | 5.73 |
| font | 2 | 0.03 | 2 | 0.03 |
| shader | 6 | 0.04 | 6 | 0.04 |
| scene | 10 | 0.00 | 1 | 0.00 |
| script | 101 | 1.16 | 92 | 0.96 |
| json | 198 | 0.35 | 191 | 0.29 |
| other | 68 | 0.46 | 18 | 0.19 |
| import/uid sidecar | 370 | 0.23 | 361 | 0.23 |
| **all** | 1060 | 43.28 | 932 | 38.04 |

Folders left out of the export by a `.gdignore`: `android_plugins/`, `tests/visual/`, `tools/meshy/`, `tools/web_artifact/`

### Textures

Exported source images by folder and format:

| Folder | Format | Files | MB | Pixels (sum, Mpx) |
|---|---|---:|---:|---:|
| `assets/models` | .webp | 117 | 4.70 | 68.42 |
| `assets/world/earth/close` | .jpg | 22 | 0.94 | 9.01 |
| `assets/world` | .png | 2 | 0.61 | 2.11 |
| `assets/world/earth` | .jpg | 1 | 0.28 | 2.10 |
| `assets/icons` | .png | 6 | 0.11 | 2.77 |

Import mode of the 148 exported textures:

| compress/mode | Textures | Source MB | Mipmaps on | Size limit set | detect_3d/compress_to=1 (not yet flagged) |
|---|---:|---:|---:|---:|---:|
| 0 (lossless) | 8 | 0.71 | 2 | 0 | 8 |
| 1 (lossy) | 23 | 1.22 | 23 | 0 | 23 |
| 4 (Basis Universal) | 117 | 4.70 | 117 | 113 | 117 |

process/size_limit values: 0: 35, 128: 39, 512: 35, 64: 39

The six icons are the only shipped textures without mipmaps. No texture uses mode 2 (VRAM compressed) or 3 (VRAM uncompressed),
and no `.import` lists `imported_formats` (the per-platform VRAM files). `detect_3d/compress_to` is still 1 on all 148: none was
switched by the editor's 3D detection; the 117 Basis Universal textures were set by `tools/meshy/godot_textures.py` (Basis, RDO
quality loss 2.0, size limits 512 / 128 / 64 px, the four starter animals' colour maps kept at 1024 px). In the game data the
`.ctex` header's "detect 3D" bit is set on all 148 for the same reason.

The 30 largest exported textures (source files; pixel size read with Pillow):

detect_3d = the importer's `detect_3d/compress_to` (1: still waiting to be detected in 3D; the editor switches the mode and sets it to 0 when it sees the texture used in 3D).

| # | File | KB | Pixels | Import mode | Mipmaps | Size limit | detect_3d | VRAM formats |
|---:|---|---:|---|---|---|---|---|---|
| 1 | `assets/world/globe_map.png` | 583 | 2048x1024 | 0 lossless | true | 0 | 1 | - |
| 2 | `assets/world/earth/earth.jpg` | 284 | 2048x1024 | 1 lossy | true | 0 | 1 | - |
| 3 | `assets/models/fauna_snake_0.webp` | 270 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 4 | `assets/models/animal_ring_tailed_lemur_0.webp` | 247 | 1024x1024 | 4 Basis Universal | true | 0 | 1 | - |
| 5 | `assets/models/fauna_land_crab_0.webp` | 220 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 6 | `assets/models/fauna_croc_0.webp` | 214 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 7 | `assets/models/fauna_monitor_0.webp` | 214 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 8 | `assets/models/fauna_eagle_0.webp` | 206 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 9 | `assets/models/fauna_tiger_0.webp` | 205 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 10 | `assets/models/fauna_elephant_0.webp` | 178 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 11 | `assets/models/fauna_wild_dog_0.webp` | 167 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 12 | `assets/models/animal_western_gorilla_0.webp` | 146 | 1024x1024 | 4 Basis Universal | true | 0 | 1 | - |
| 13 | `assets/models/fauna_boar_0.webp` | 146 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 14 | `assets/models/animal_ring_tailed_lemur_2.webp` | 90 | 1024x1024 | 4 Basis Universal | true | 64 | 1 | - |
| 15 | `assets/models/fauna_snake_2.webp` | 90 | 1024x1024 | 4 Basis Universal | true | 64 | 1 | - |
| 16 | `assets/models/fauna_cassowary_0.webp` | 86 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 17 | `assets/world/earth/close/xishuangbanna.jpg` | 80 | 640x640 | 1 lossy | true | 0 | 1 | - |
| 18 | `assets/models/scene_bromeliad_0.webp` | 74 | 512x512 | 4 Basis Universal | true | 512 | 1 | - |
| 19 | `assets/world/earth/close/sundarbans.jpg` | 73 | 640x640 | 1 lossy | true | 0 | 1 | - |
| 20 | `assets/models/fauna_eagle_2.webp` | 73 | 1024x1024 | 4 Basis Universal | true | 64 | 1 | - |
| 21 | `assets/models/animal_poison_dart_frog_0.webp` | 69 | 1024x1024 | 4 Basis Universal | true | 0 | 1 | - |
| 22 | `assets/models/animal_orangutan_0.webp` | 67 | 1024x1024 | 4 Basis Universal | true | 0 | 1 | - |
| 23 | `assets/models/fauna_tiger_2.webp` | 65 | 1024x1024 | 4 Basis Universal | true | 64 | 1 | - |
| 24 | `assets/models/fauna_buffalo_0.webp` | 63 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 25 | `assets/models/scene_palm_0.webp` | 58 | 512x512 | 4 Basis Universal | true | 512 | 1 | - |
| 26 | `assets/models/scene_logging_truck_0.webp` | 54 | 512x512 | 4 Basis Universal | true | 512 | 1 | - |
| 27 | `assets/world/earth/close/bwindi.jpg` | 53 | 640x640 | 1 lossy | true | 0 | 1 | - |
| 28 | `assets/models/fauna_land_crab_2.webp` | 52 | 1024x1024 | 4 Basis Universal | true | 64 | 1 | - |
| 29 | `assets/models/fauna_soldier_ant_0.webp` | 51 | 1024x1024 | 4 Basis Universal | true | 512 | 1 | - |
| 30 | `assets/models/animal_ring_tailed_lemur_1.webp` | 51 | 1024x1024 | 4 Basis Universal | true | 128 | 1 | - |

Not exported (tool and page files): `tools/meshy/thumbnails` 40 files 4.60 MB, `tools/web_artifact/icons` 4 files 0.11 MB

### 3D models

Exported: 40 files, 23.92 MB; 544,688 vertices, 286,737 triangles; 117 embedded images, 4.70 MB of them. Not exported (tools/meshy/raw etc.): 0 files, 0.00 MB.

glTF extensions used: EXT_texture_webp (39)  
Generators: glTF-Transform v4.5.1 (40)  
Embedded image formats: image/webp: 117 images, 4.70 MB  
Embedded image pixel sizes: 512x512: 69, 1024x1024: 48

Model import settings across the exported .glb files (value: count):

- `_subresources`: {}: 40
- `animation/import`: true: 40
- `animation/import_rest_as_RESET`: false: 40
- `gltf/embedded_image_handling`: 1: 40
- `gltf/naming_version`: 2: 40
- `gltf/texture_map_mode`: 1: 40
- `meshes/create_shadow_meshes`: true: 40
- `meshes/ensure_tangents`: true: 40
- `meshes/force_disable_compression`: false: 40
- `meshes/generate_lods`: true: 40
- `meshes/light_baking`: 1: 40
- `meshes/lightmap_texel_size`: 0.2: 40

Each model is one mesh with one primitive and one material (the kangaroo has none): a colour map (`_0`), a roughness/metal map (`_1`) and a normal map (`_2`), all WebP inside
the `.glb` (glTF-Transform `EXT_texture_webp`), extracted next to it on import (`gltf/embedded_image_handling=1`). No model has a
skin or an animation: creatures walk in a vertex shader (`scripts/view/walk_3d.gd`). The kangaroo has no textures. As Godot holds
them (measured in the benchmark run, section 4): 544,688 vertices for 286,737 triangles (1.9 vertices per triangle), vertex and
attribute buffers 11.89 MB, indices 1.72 MB, LOD indices 0.40 MB. Attribute compression is on in the import settings, but only 24 of
the 40 meshes are held compressed (16.0 bytes per vertex, 280,480 vertices, 4.49 MB); 16 meshes are held uncompressed (28.0 bytes
per vertex, 264,208 vertices, 7.40 MB). LOD generation is on for all 40; 13 models got LOD levels (1 to 4), 27 got none. All 40 have
a shadow mesh. Per model: Appendix A.

### Audio

| Folder | Format | Importer | Files | MB | Minutes | Sample rates | Channels |
|---|---|---|---:|---:|---:|---|---|
| `assets/audio/music` | .ogg | oggvorbisstr | 24 | 2.13 | 7.9 | 22050 | 1 |
| `assets/audio/music/calm` | .ogg | oggvorbisstr | 23 | 3.47 | 22.8 | 22050 | 1 |
| `assets/audio/sfx` | .ogg | oggvorbisstr | 26 | 0.13 | 0.2 | 22050 | 1 |

Exported audio: 73 files, 5.73 MB, 30.9 minutes (average 25 kbit/s).

All 73 are imported as streamed Ogg Vorbis (`oggvorbisstr`), sound effects included; none loops in its import settings (`loop=false`).

### Fonts, shaders, scenes, scripts, content

Two Fredoka WOFF2 fonts (0.03 MB, `.fontdata` in the game data); six shaders (0.04 MB: `earth`, `globe`, `ground`, `water` for
2D canvas items, `ground3d` and `water3d` spatial; further shaders are written in code, e.g. `Walk3D`, `Monarch3D`); one exported
scene file (`scenes/main.tscn`; the screens are built in code); 92 exported scripts (0.96 MB of source, 0.78 MB as compressed
`.gdc` tokens); 191 exported JSON content files (0.29 MB).

## 2. Package

### The web build

| File | Bytes | MB |
|---|---:|---:|
| `canopy-crossing.html` (page and loader) | 11,740 | 0.01 |
| `index.js` (engine loader) | 279,815 | 0.28 |
| `index.audio.worklet.js`, `index.audio.position.worklet.js` | 7,298 + 2,973 | 0.01 |
| `index.png` (boot picture) | 21,443 | 0.02 |
| `index.part0/1/2.wasm` = engine `index.wasm` | 13,171,585 + 13,171,585 + 13,171,584 = 39,514,754 | **39.51** |
| `index-gamedata0/1/2.wasm` = game data `index.pck` | 11,731,611 + 11,731,611 + 11,731,610 = 35,194,832 | **35.19** |
| **All** | 75,032,855 | **75.03** |

The engine is 52.7% of a first visit. The page fetches every part before Godot starts (its `fetch` wrapper stitches the parts into
one buffer); no game file is fetched later. (The game also asks GitHub Pages for its remote switches, `remote_config/url`; that small
request is not part of these numbers: in section 3 every response came from the local server.) Compressibility, measured on the files with `gzip -6`: the engine shrinks to 10,142,423 B
(10.14 MB, 26% of its size); the game data to 33,489,702 B (33.49 MB, 95%). Whether the claude.ai host compresses or caches these
files was not measured (the local server in section 3 sent them uncompressed).

**Size budget** (`tests/size_budget.json`): `web_pck_mb` 39.2 with 5% tolerance, so `tools/build_web.sh` fails above 41.16 MB. The
game data is 35.19 MB: 89.8% of the budget figure, 5.97 MB below the fail line. The budget covers the game data only, not the engine.

### Inside the game data

Godot 4.7 pack, format 4 ("GDPC", offsets relative to a file base of 112 B, directory of 915 entries at the end, 80 KB). 35.11 MB of
file data.

| Type | Files | MB | Share |
|---|---:|---:|---:|
| texture (.ctex) | 148 | 14.38 | 41.0% |
| scene/mesh (.scn) | 40 | 12.93 | 36.8% |
| audio (.oggvorbisstr) | 73 | 6.47 | 18.4% |
| script (.gdc) | 92 | 0.78 | 2.2% |
| JSON | 191 | 0.29 | 0.8% |
| .remap/.import stubs | 355 | 0.06 | 0.2% |
| other (.png) | 1 | 0.05 | 0.1% |
| other (.ico) | 1 | 0.04 | 0.1% |
| shader | 6 | 0.04 | 0.1% |
| font (.fontdata) | 2 | 0.03 | 0.1% |
| binary (other) | 1 | 0.02 | 0.1% |
| config | 1 | 0.01 | 0.0% |
| text | 2 | 0.01 | 0.0% |
| other (.binary) | 1 | 0.00 | 0.0% |
| scene text (.tscn) | 1 | 0.00 | 0.0% |

How much each kind still compresses (zlib level 6, file by file):

| Kind | Files | MB | MB after zlib-6 | Left |
|---|---:|---:|---:|---:|
| scene/mesh (.scn) | 40 | 12.93 | 12.56 | 97% |
| texture Basis | 117 | 12.03 | 12.00 | 100% |
| audio (.oggvorbisstr) | 73 | 6.47 | 5.64 | 87% |
| texture WebP | 31 | 2.35 | 2.35 | 100% |
| script (.gdc) | 92 | 0.78 | 0.77 | 99% |
| JSON | 191 | 0.29 | 0.10 | 34% |
| .remap/.import stubs | 355 | 0.06 | 0.05 | 85% |
| other (.png) | 1 | 0.05 | 0.05 | 99% |

zlib takes 3% off the meshes (`.scn`) and nothing off the Basis and WebP textures: all three are stored as compressed data already.
The `.oggvorbisstr` audio files are 6.47 MB for 5.73 MB of source `.ogg` (0.74 MB more), and zlib takes them to 5.64 MB.

By source folder (each texture and mesh counted under the folder of its source file; the 20 biggest folders):

| Source folder | Files | MB | Share |
|---|---:|---:|---:|
| `assets/models` | 314 | 24.99 | 71.2% |
| `assets/audio/music/calm` | 46 | 3.99 | 11.4% |
| `assets/audio/music` | 48 | 2.34 | 6.7% |
| `assets/world/earth/close` | 44 | 1.19 | 3.4% |
| `assets/world` | 4 | 0.74 | 2.1% |
| `assets/world/earth` | 2 | 0.37 | 1.0% |
| `scripts/view` | 38 | 0.35 | 1.0% |
| `scripts/ui` | 46 | 0.26 | 0.7% |
| `assets/audio/sfx` | 52 | 0.16 | 0.5% |
| `assets/icons` | 14 | 0.15 | 0.4% |
| `content/maps` | 22 | 0.11 | 0.3% |
| `autoload` | 22 | 0.07 | 0.2% |
| `scripts/sim` | 14 | 0.06 | 0.2% |
| `content/animals` | 50 | 0.05 | 0.1% |
| `content/hazards` | 99 | 0.05 | 0.1% |
| `content` | 11 | 0.04 | 0.1% |
| `assets/shaders` | 6 | 0.04 | 0.1% |
| `assets/fonts` | 4 | 0.03 | 0.1% |
| `content/store` | 4 | 0.03 | 0.1% |
| `.godot` | 2 | 0.03 | 0.1% |

Textures in the game data (`.ctex`) by how they are stored:

| Stored as | Basis container | Files | MB in pack | Decoded MB if uncompressed (arithmetic) | Stored pixel sizes |
|---|---|---:|---:|---:|---|
| Basis Universal, RGB8 | KTX2 UASTC + Zstd | 117 | 12.03 | 56.67 | 128x128: 39, 64x64: 39, 512x512: 35, 1024x1024: 4 |
| WebP lossy (VP8), RGB8 | - | 23 | 1.55 | 44.43 | 640x640: 22, 2048x1024: 1 |
| WebP lossless (VP8L), RGB8 | - | 2 | 0.72 | 11.53 | 2048x1024: 1, 1024x1024: 1 |
| WebP lossless (VP8L), RGBA8 | - | 6 | 0.09 | 6.97 | 432x432: 2, 512x512: 1, 1024x1024: 1, 192x192: 1, 128x128: 1 |

"Decoded MB" is arithmetic from the stored pixel sizes (3 or 4 bytes per pixel, plus a third for mipmaps), not a measurement. What
the GPU really holds is in section 4: on llvmpipe the Basis textures became BPTC (1 byte per pixel), the WebP ones RGB8/RGBA8. The
Basis data is KTX2 with Zstd supercompression, which is the UASTC flavour of Basis Universal (ETC1S would use BasisLZ).

The 30 biggest entries are in Appendix B: 10 textures and 20 meshes; the four starter animals' 1024 px colour maps alone are 3.35 MB
(lemur 1.19, gorilla 0.99, frog 0.66, orangutan 0.51).

## 3. Load time

`tools/neural/load_time.js`: the page `canopy-crossing.html` with no launch arguments (a first-time visitor), Chromium (Playwright)
with `--use-gl=angle --use-angle=swiftshader --enable-unsafe-swiftshader`, viewport 390x844, `isMobile`, `hasTouch`,
`deviceScaleFactor` 3 (the page caps the canvas at 2x: 780x1688 px). The local server sent `Cache-Control: public, max-age=86400`
for the parts and scripts (the parts carry a `?v=` fingerprint) and `no-cache` for the page. Times are `performance.now()` inside the
page (from the moment it was opened) at the instant the page's own loader object changed.

| Run | All bytes fetched | Download finished | Home reported (`__canopy.home` set, Play card laid out) | `startGame()` resolved (`__canopy.done`) |
|---|---|---:|---:|---:|
| Cold (empty browser profile) | 75,032,855 B served in 11 requests (75,056,086 B on the wire with headers), 0 from cache | 1.51 s | **5.02 s** | 9.42 s |
| Warm (same profile) | 11,740 B served (the page only); 10 of 11 responses from the browser's disk cache | 0.62 s | **4.55 s** | 7.71 s |
| Warm again, `--assume-gpu` | 11,759 B served; 10 of 11 from cache | 0.83 s | **4.24 s** | 6.82 s |

- Home was the live 3D jungle in all three runs (`{"layout":"live","live":true}`), so this browser was not treated as a software
  renderer and `--assume-gpu` changed nothing: the third run is a second warm sample.
- In every run Home reported itself before `startGame()`'s promise resolved; both marks are as measured.
- "Download finished" is on localhost and says nothing about a phone's network. For scale only (arithmetic, not measured): 75.03 MB
  at 20 Mbit/s is 30 s.
- The marks show when Home first ran its `_process` with the Play card placed, not when the live jungle's first full picture was
  drawn; that was not measured.
- The test browser's WebGL 2 offers `EXT_texture_compression_bptc`, `EXT_texture_compression_rgtc`, `WEBGL_compressed_texture_astc`,
  `WEBGL_compressed_texture_etc`, `WEBGL_compressed_texture_etc1`, `WEBGL_compressed_texture_s3tc(_srgb)`; maximum texture 8192 px.
- JS heap after Home: 14.4 MB used (cold), from the DevTools `Performance.getMetrics`. The WebAssembly heap was not measured.

## 4. Frame and memory per view

`tools/neural/bench_mem.tscn` runs `tools/benchmark.gd` unchanged (it extends it), with the same arguments `tools/run_tests.sh`
uses: Medium graphics, 720x1280, fixed 60 fps, Journey Amazon stage 5, seed 777, the bot playing the poison dart frog, 60 warm-up
and 90 measured frames per view, in the order bird, first person, from behind. `tools/bench_check.py` on its output: **PERF OK**,
every gated number within 3% of `tests/perf_baseline.json` (chase primitives -2.7%, chase worst-frame draw calls -2.6%, the rest
within 1.0%).

| Per view | bird | chase | fpv |
|---|---:|---:|---:|
| Draw calls (avg) | 317.0 | 318.0 | 333.6 |
| Draw calls (worst frame) | 357.0 | 334.0 | 346.0 |
| Objects drawn | 2,600.2 | 612.3 | 722.6 |
| Primitives | 50,358 | 636,157 | 655,894 |
| Draw calls (avg): perf_baseline.json | 317.5 | 321.2 | 335.1 |
| Draw calls (worst frame): perf_baseline.json | 358.0 | 343.0 | 348.0 |
| Objects drawn: perf_baseline.json | 2,600.7 | 615.4 | 724.1 |
| Primitives: perf_baseline.json | 50,369 | 653,563 | 656,038 |
| Frame time avg, ms (wall) | 86.47 | 714.45 | 463.3 |
| 1% low, fps | 7.8 | 1.1 | 1.5 |
| Worst frame, ms | 127.81 | 922.22 | 668.18 |
| Game code per frame, ms (TIME_PROCESS) | 103.33 | 728.56 | 482.33 |
| Physics per frame, ms | 0.04 | 0.04 | 0.04 |
| Render CPU per frame, ms (all viewports) | 27.25 | 610.06 | 467.82 |
| Render GPU per frame, ms (driver timer) | 66.83 | 615.63 | 473.74 |
| Frame setup CPU, ms | 0.04 | 0.43 | 0.38 |
| Texture memory, MB (end of view) | 51.8 | 52.2 | 52.2 |
| Texture memory, MB (most seen) | 51.8 | 52.2 | 52.2 |
| Buffer memory, MB (end) | 16.0 | 16.7 | 16.5 |
| Video memory, MB (end) | 67.8 | 68.9 | 68.6 |
| Video memory, MB (most seen) | 67.8 | 69.0 | 68.6 |
| CPU static memory, MB | 70.6 | 71.6 | 71.3 |
| Objects alive | 3,002 | 3,235 | 3,174 |
| Resources alive | 158 | 167 | 167 |
| Nodes | 817 | 1,001 | 960 |

Notes on these numbers:
- Startup (engine start until Home has drawn twice, native, llvmpipe): 4,242 ms. Peak CPU-side static memory over the whole run
  (`MEMORY_STATIC_MAX`): 112.9 MB.
- Memory is the value at the end of each view and the most seen while it was measured. Texture memory barely moves between views;
  the game builds the 3D view and compiles its shaders right after a level starts, while bird's-eye is showing (`fpv_warm` in
  `scripts/ui/game_screen.gd`).
- "Game code per frame" is the benchmark's `cpu_ms` (`Performance.TIME_PROCESS`). On llvmpipe it is as large as the whole frame
  (728.56 against 714.45 ms from behind), so on this machine it cannot be read as the scripts' own cost.
- The render CPU/GPU rows are indicative only: in this run the sampler of an earlier view kept running into the later ones, so the
  chase and first-person averages include their warm-up frames (the script was fixed afterwards; draw calls, objects, primitives,
  frame times and memory come from the benchmark's own loop or end-of-view reads and are not affected).
- llvmpipe reports `s3tc`, `bptc`, `rgtc` and `astc` support and no `etc`/`etc2`. A phone's browser offers a different set, so the
  format Basis turns into there (and so its texture memory) was not measured.

GPU format of sample textures on this driver, read back with `Texture2D.get_image()`:

| Texture | Size | Format on the GPU | Mipmaps | Bytes on the GPU |
|---|---|---|---|---:|
| `assets/models/animal_poison_dart_frog_0.webp` | 1024x1024 | BPTC_RGBA | True | 1,398,128 |
| `assets/models/scene_palm_0.webp` | 512x512 | BPTC_RGBA | True | 349,552 |
| `assets/models/scene_palm_1.webp` | 128x128 | BPTC_RGBA | True | 21,872 |
| `assets/world/globe_map.png` | 2048x1024 | RGB8 | True | 8,388,609 |
| `assets/world/earth/earth.jpg` | 2048x1024 | RGB8 | True | 8,388,609 |
| `assets/world/monarch_wing.png` | 128x128 | RGBA8 | True | 87,380 |

Arithmetic from these measured sizes (not a measurement of residency): all 117 Basis textures at 1 byte per pixel with mipmaps
(BPTC here; ASTC 4x4 is also 1 byte per pixel) come to 18.89 MB; decompressed to RGBA8 they would be 75.56 MB. The two 2048x1024
earth textures are 8.39 MB each as RGB8; each 640x640 close-up is 1.64 MB as RGB8. Which textures were resident in each view was not
listed: Godot 4.7.2 does not expose `texture_debug_usage()` to scripts.

## 5. What is already used

| Technique | Used? | Where | How much |
|---|---|---|---|
| Neural rendering, neural compression, any trained network | No | grep for neural/onnx/tflite/tensor/MLP in scripts, shaders, addons: none | 0 |
| Basis Universal (texture compression) | Yes | `assets/models/*.webp.import` (mode 4), set by `tools/meshy/godot_textures.py` | 117 of 148 shipped textures; 12.03 MB in the game data (UASTC + Zstd, RDO 2.0); BPTC on the GPU on llvmpipe |
| VRAM compressed (mode 2: ETC2/ASTC, S3TC/BPTC files) | No | `project.godot` has `import_etc2_astc=true`, Web preset has `vram_texture_compression/for_desktop` and `for_mobile` on | 0 textures |
| Lossy WebP | Yes | `assets/world/earth/earth.jpg` and the 22 `close/*.jpg` (quality 0.8) | 23 textures, 1.55 MB in the game data; RGB8 on the GPU (8.39 MB for `earth.jpg`) |
| Lossless WebP | Yes | `assets/world/globe_map.png`, `assets/world/monarch_wing.png`, 6 icons | 8 textures, 0.81 MB in the game data; `globe_map` 8.39 MB on the GPU as RGB8 |
| Mipmaps | Yes | `mipmaps/generate=true` | 142 of 148 (not the 6 icons) |
| Texture size limits | Yes | `process/size_limit` in the model textures' `.import` | 113 textures: 35 at 512, 39 at 128, 39 at 64 px |
| Atlases, sprite sheets | No | no `AtlasTexture`, `hframes`/`vframes`; every `"sprite"` field in `content/hazards` is empty; 2D is drawn as vector shapes | 0 |
| 2D batching | Yes | `Draw.begin_batch`/`end_batch` in `scripts/view/draw.gd` (switch `canopy/render/batch_2d`, on) | one draw call per painted figure |
| Engine mesh LOD | Partly | `meshes/generate_lods=true` in all 40 `.glb.import`; no `lod_bias`, `visibility_range` or LOD threshold set in code (engine defaults) | 13 of 40 models have 1 to 4 LOD levels (0.40 MB of LOD indices); 27 have none |
| Own distance limits | Yes | `scripts/view/world_view_3d.gd`: rows built from 2 behind (`BEHIND`, 4 in chase) to 22 ahead (`AHEAD`), freed outside; far rows at most one per frame; `cam.far = AHEAD + 6`; fog | 25 to 27 rows of lanes alive |
| Impostors | No | (billboards only for text signs: `world_view_3d.gd`, `film_screen.gd`) | 0 |
| Instancing (MultiMesh) | Partly | `scripts/view/scenery_3d.gd` `_fauna_node` (2 to 4 per node, monarchs 4) and `_particle_node` (10 to 40) | small fauna and particles only; each Meshy scenery placement is its own `MeshInstance3D` sharing the model's mesh (`Scenery3D.model_node`), one draw call each |
| Per-instance shader values | Yes | `walk_3d.gd` (`walk`), `monarch_3d.gd` (`wing_tint`, `wing_edge`, seeds) | no extra draw calls |
| Baking / merging | Yes | `world_view_3d.gd` `_bake()` merges a moving thing's opaque parts into one vertex-coloured mesh cached per key (`_baked`); `scenery_3d.gd` builds each row as one opaque + one glow mesh and keeps up to 160 in `_row_cache`; `models_3d.gd` `_cache` for built creatures | per hazard / row type |
| Mesh attribute compression | Partly | `meshes/force_disable_compression=false` on all 40 | held compressed in 24 of 40 meshes (16 B/vertex); 16 meshes uncompressed (28 B/vertex, 7.40 MB) |
| Shadow meshes | Generated, little used | `meshes/create_shadow_meshes=true` on all 40 | shadows are drawn only on High (`Gfx.shadows()`), and only scenery models taller than 2 units (`height > 2.0`) cast them |
| Streaming / background loading | No | no `ResourceLoader.load_threaded_request` anywhere; `load()` on first use, kept in static caches (`Models3D._scenes`, `Scenery3D._units`, `Sfx._cache`, the globe and earth in `widgets.gd`); the page downloads all game data before start | 0 threaded loads |
| Audio streaming | Yes | all `.ogg` imported as `oggvorbisstr` | 73 files, 22.05 kHz mono, about 25 kbit/s |
| Anisotropic filtering | Yes | `Models3D.sharpen()` on model materials | every model material |
| Graphics tiers | Yes | `scripts/view/gfx.gd`: auto (High on desktop, Medium on phones and the web), ultra, high, medium, low. 3D scale: ultra 1.5-2x, high 1-2x, medium 1-1.5x, low 0.75x (times the `res_3d` setting 100/75/50%). MSAA in 3D: high 4x, medium 2x but none when `software()` (adapter name llvmpipe/SwiftShader/softpipe/"software"), low none. Shadows: high only; ultra adds soft shadows, a 4096 shadow atlas and ambient occlusion. Low draws no models (`Models3D.model_def` returns nothing when `Draw.detail <= 0`). Frame cap: max/60/30 | 5 levels |
| Adaptive quality by measured frame time | No | tiers come from the device class and the setting; the only frame-rate code is an fps label in `game_screen.gd` | 0 |
| WebGPU | No | Web export uses GL Compatibility; the page's Godot config has `"experimentalVK": false` | 0 |

## 6. Observations for gate 2

Facts from the numbers above, no recommendations:

1. The 117 model textures are 12.03 MB of the 35.19 MB game data (34%), stored as Basis UASTC + Zstd, 2.56 times their 4.70 MB WebP
   sources. The four starter animals' 1024 px colour maps are 3.35 MB of that. On the GPU they are 1 byte per pixel (BPTC on llvmpipe);
   all 117 together come to 18.89 MB at that rate.
2. The 40 model meshes are 12.93 MB of game data (37%) and are already compressed (zlib finds 3%). 16 of the 40 are held without
   attribute compression (7.40 MB of vertex buffers at 28 B/vertex against 16 B/vertex for the others). The models have 1.9 vertices
   per triangle. 27 of 40 have no LOD levels even though LOD generation is on. All 40 carry shadow meshes; shadows are drawn only on High.
3. The two 2048x1024 earth pictures (`globe_map.png` lossless, `earth.jpg` lossy) are 1.08 MB in the game data and 8.39 MB each on the
   GPU as uncompressed RGB8; the 22 close-ups are 1.19 MB in the game data and 1.64 MB each on the GPU (arithmetic). No texture uses
   VRAM compression.
4. Audio is 6.47 MB (18%) for 30.9 minutes at 22.05 kHz mono; the calm songs are 3.99 MB (22.8 minutes) of it, the 26 sound effects
   0.16 MB.
5. The engine is 39.51 MB, 52.7% of a 75.03 MB first visit, and compresses to 10.14 MB with gzip; the game data compresses to 33.49 MB
   (-4.8%). With cache headers, a second visit fetched only the 11.7 KB page.
6. The 3D views draw 0.64-0.66 million primitives per frame, 12.6-13 times bird's-eye (50,358), at about the same number of draw calls
   (317-334). On llvmpipe their frames take 5.4-8.3 times longer than bird's-eye (463 and 714 ms against 86 ms).
7. Texture memory is about 52 MB and video memory about 68-69 MB in every view, bird's-eye included.
8. Instancing covers only small fauna and particles; every placed scenery model is its own draw call. Nothing loads in the background
   and no quality setting reacts to measured frame time.

## Not measured, and why

- **A phone**: no phone or real GPU here, so no real frame rate, load time, battery or memory, and not which compressed format Basis
  becomes in a phone browser (ASTC or ETC2 decides its texture memory).
- **Network**: loads were served from this machine, so the download times say nothing about a phone's connection; whether the
  claude.ai artifact host compresses or caches the parts was not checked.
- **Which textures are resident in each view**: `RenderingServer.texture_debug_usage()` is not exposed to scripts in Godot 4.7.2;
  totals per view and six sample textures were measured instead.
- **Home's first full picture**: the load marks show when Home first reported itself, not when the live jungle finished drawing.
- **WebAssembly heap in the browser**: only the JS heap (14.4 MB) was read.
- **Render CPU/GPU time per view**: measured, but averaged over warm-up frames too (see section 4); indicative only.
- **Visual quality** (PSNR/SSIM of textures, screenshot diffs): not part of gate 1; nothing was re-encoded.
- **Android / iOS packages**: only the web build was measured; the same `.pck` content goes into the other exports, but their engine
  sizes and texture formats differ.

## Link to test

Nothing changed at gate 1: the beta link in `CLAUDE.md` still plays the same build.

## Appendix A: per model

Source `.glb` size, what ships in the game data, and the mesh as Godot holds it (benchmark run). Sorted by triangles.

| Model | GLB KB | Shipped .scn KB | Shipped textures KB | Vertices | Triangles | LOD triangle counts | Attr. compressed | Vertex+attr KB | Index KB | LOD index KB | Shipped px: _0 colour, _1 rough/metal, _2 normal |
|---|---:|---:|---:|---:|---:|---|---|---:|---:|---:|---|
| `animal_orangutan.glb` | 1060 | 715 | 522 | 27,686 | 12,678 | - | no | 775 | 76 | 0 | 0:1024x1024, 1:128x128, 2:64x64 |
| `animal_western_gorilla.glb` | 869 | 461 | 996 | 18,932 | 11,714 | 7,666 | yes | 303 | 70 | 46 | 0:1024x1024, 1:128x128, 2:64x64 |
| `fauna_cassowary.glb` | 965 | 658 | 210 | 23,865 | 11,453 | - | no | 668 | 69 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `animal_ring_tailed_lemur.glb` | 1181 | 419 | 1210 | 22,650 | 11,109 | - | yes | 362 | 67 | 0 | 0:1024x1024, 1:128x128, 2:64x64 |
| `fauna_tiger.glb` | 963 | 439 | 313 | 18,696 | 11,109 | 7,413 | yes | 299 | 67 | 44 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_buffalo.glb` | 822 | 582 | 191 | 20,720 | 10,682 | - | no | 580 | 64 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_croc.glb` | 861 | 392 | 331 | 15,937 | 9,683 | 6,745 | yes | 255 | 58 | 40 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_soldier_ant.glb` | 638 | 379 | 186 | 15,673 | 9,580 | 6,308 | yes | 251 | 57 | 38 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_eagle.glb` | 962 | 336 | 336 | 18,297 | 9,467 | - | yes | 293 | 57 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_logging_truck.glb` | 767 | 505 | 293 | 19,691 | 9,311 | - | no | 551 | 56 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_ruin_temple.glb` | 702 | 475 | 288 | 18,117 | 9,254 | - | no | 507 | 56 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_elephant.glb` | 489 | 274 | 302 | 6,660 | 8,400 | 4,200, 2,100, 1,050, 566 | yes | 107 | 50 | 47 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_safari_jeep.glb` | 678 | 454 | 252 | 17,665 | 8,352 | - | no | 495 | 50 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_waterfall_cliff.glb` | 580 | 415 | 216 | 15,077 | 8,230 | - | no | 422 | 49 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_land_crab.glb` | 822 | 270 | 317 | 14,504 | 7,920 | - | yes | 232 | 48 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_karst_tower.glb` | 618 | 428 | 159 | 16,954 | 7,724 | - | no | 475 | 46 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_monitor.glb` | 624 | 277 | 313 | 9,190 | 7,518 | 3,758, 2,686 | yes | 147 | 45 | 39 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_longboat.glb` | 618 | 278 | 256 | 16,350 | 7,451 | - | yes | 262 | 45 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_strangler_fig.glb` | 683 | 429 | 252 | 17,902 | 7,409 | - | no | 501 | 44 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_boar.glb` | 747 | 283 | 272 | 15,397 | 7,362 | - | yes | 246 | 44 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_giant_tree.glb` | 616 | 413 | 78 | 17,490 | 7,264 | - | no | 490 | 44 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `animal_poison_dart_frog.glb` | 411 | 257 | 676 | 8,176 | 7,150 | 3,574, 2,426 | yes | 131 | 43 | 36 | 0:1024x1024, 1:128x128, 2:64x64 |
| `scene_mangrove.glb` | 541 | 375 | 216 | 14,704 | 6,046 | 2,968 | no | 412 | 36 | 18 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_undergrowth.glb` | 497 | 326 | 189 | 13,417 | 5,958 | - | no | 376 | 36 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_kangaroo.glb` | 249 | 209 | 0 | 6,703 | 5,626 | 2,812, 2,080 | yes | 107 | 34 | 29 | - |
| `fauna_snake.glb` | 633 | 186 | 342 | 6,081 | 5,537 | 2,767, 827 | yes | 97 | 33 | 22 | 0:512x512, 1:128x128, 2:64x64 |
| `fauna_wild_dog.glb` | 468 | 182 | 294 | 6,588 | 5,330 | 2,664 | yes | 105 | 32 | 16 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_palm.glb` | 490 | 303 | 314 | 11,971 | 5,299 | - | no | 335 | 32 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_bamboo.glb` | 494 | 303 | 261 | 13,035 | 5,195 | - | no | 365 | 31 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_mossy_log.glb` | 382 | 181 | 223 | 9,897 | 5,153 | - | yes | 158 | 31 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_mossy_boulder.glb` | 388 | 180 | 190 | 10,225 | 4,936 | - | yes | 164 | 30 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_stump.glb` | 385 | 178 | 208 | 9,949 | 4,843 | - | yes | 159 | 29 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_stela.glb` | 378 | 173 | 257 | 9,423 | 4,658 | - | yes | 151 | 28 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_tree_fern.glb` | 395 | 268 | 180 | 10,530 | 4,558 | - | no | 295 | 27 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_monstera.glb` | 326 | 160 | 265 | 7,833 | 4,416 | 822 | yes | 125 | 26 | 5 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_heliconia.glb` | 309 | 172 | 249 | 7,199 | 4,128 | 3,044 | yes | 115 | 25 | 18 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_bromeliad.glb` | 401 | 160 | 303 | 8,732 | 4,078 | - | yes | 140 | 24 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_river_stones.glb` | 355 | 161 | 90 | 9,845 | 3,986 | - | yes | 158 | 24 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_lily_pads.glb` | 335 | 141 | 258 | 7,543 | 3,880 | - | yes | 121 | 23 | 0 | 0:512x512, 1:128x128, 2:64x64 |
| `scene_fern.glb` | 222 | 132 | 216 | 5,384 | 2,290 | - | no | 151 | 14 | 0 | 0:512x512, 1:128x128, 2:64x64 |

## Appendix B: the 30 biggest entries in the game data

| # | Source file | Stored as | KB | Texture: stored size, encoding, format, mip levels |
|---:|---|---|---:|---|
| 1 | `assets/models/animal_ring_tailed_lemur_0.webp` | texture (.ctex) | 1190 | 1024x1024, KTX2 UASTC + Zstd, RGB8, 11 levels |
| 2 | `assets/models/animal_western_gorilla_0.webp` | texture (.ctex) | 985 | 1024x1024, KTX2 UASTC + Zstd, RGB8, 11 levels |
| 3 | `assets/models/animal_orangutan.glb` | mesh (.scn) | 715 | - |
| 4 | `assets/world/globe_map.png` | texture (.ctex) | 711 | 2048x1024, WebP lossless (VP8L), RGB8, 12 levels |
| 5 | `assets/models/animal_poison_dart_frog_0.webp` | texture (.ctex) | 664 | 1024x1024, KTX2 UASTC + Zstd, RGB8, 11 levels |
| 6 | `assets/models/fauna_cassowary.glb` | mesh (.scn) | 658 | - |
| 7 | `assets/models/fauna_buffalo.glb` | mesh (.scn) | 582 | - |
| 8 | `assets/models/animal_orangutan_0.webp` | texture (.ctex) | 513 | 1024x1024, KTX2 UASTC + Zstd, RGB8, 11 levels |
| 9 | `assets/models/scene_logging_truck.glb` | mesh (.scn) | 505 | - |
| 10 | `assets/models/scene_ruin_temple.glb` | mesh (.scn) | 475 | - |
| 11 | `assets/models/animal_western_gorilla.glb` | mesh (.scn) | 461 | - |
| 12 | `assets/models/scene_safari_jeep.glb` | mesh (.scn) | 454 | - |
| 13 | `assets/models/fauna_tiger.glb` | mesh (.scn) | 439 | - |
| 14 | `assets/models/scene_strangler_fig.glb` | mesh (.scn) | 429 | - |
| 15 | `assets/models/scene_karst_tower.glb` | mesh (.scn) | 428 | - |
| 16 | `assets/models/animal_ring_tailed_lemur.glb` | mesh (.scn) | 419 | - |
| 17 | `assets/models/scene_waterfall_cliff.glb` | mesh (.scn) | 415 | - |
| 18 | `assets/models/scene_giant_tree.glb` | mesh (.scn) | 413 | - |
| 19 | `assets/models/fauna_croc.glb` | mesh (.scn) | 392 | - |
| 20 | `assets/models/fauna_soldier_ant.glb` | mesh (.scn) | 379 | - |
| 21 | `assets/models/scene_mangrove.glb` | mesh (.scn) | 375 | - |
| 22 | `assets/world/earth/earth.jpg` | texture (.ctex) | 366 | 2048x1024, WebP lossy (VP8), RGB8, 12 levels |
| 23 | `assets/models/fauna_eagle.glb` | mesh (.scn) | 336 | - |
| 24 | `assets/models/fauna_snake_0.webp` | texture (.ctex) | 327 | 512x512, KTX2 UASTC + Zstd, RGB8, 10 levels |
| 25 | `assets/models/scene_undergrowth.glb` | mesh (.scn) | 326 | - |
| 26 | `assets/models/fauna_eagle_0.webp` | texture (.ctex) | 319 | 512x512, KTX2 UASTC + Zstd, RGB8, 10 levels |
| 27 | `assets/models/fauna_croc_0.webp` | texture (.ctex) | 318 | 512x512, KTX2 UASTC + Zstd, RGB8, 10 levels |
| 28 | `assets/models/scene_palm.glb` | mesh (.scn) | 303 | - |
| 29 | `assets/models/scene_bamboo.glb` | mesh (.scn) | 303 | - |
| 30 | `assets/models/scene_palm_0.webp` | texture (.ctex) | 301 | 512x512, KTX2 UASTC + Zstd, RGB8, 10 levels |
