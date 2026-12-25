# Project Rules: Deus Ex Code (Godot 4.x)
- Engine: Godot 4 (strictly use Godot 4 GDScript syntax: `@export`, `@onready`, `CharacterBody2D`, `move_and_slide()` with no arguments, typed arrays `Array[Node2D]`).
- Theme: Clean Sci-Fi / Cyber-Olympics (Non-violent tactical mind-sport).
- Core Mechanics:
  1. No health/death: Use `sync_level` (0.0 to 100.0). At 0, unit enters `STANDBY` state for 5 seconds to recalibrate.
  2. Architecture: Strict separation between `KineticUnit` (CharacterBody2D physics/movement) and `AvatarBrain` (Node handling AI state machine & decisions).
  3. Data-Driven: AI Avatar archetypes and gadget parameters must be loaded from JSON or Custom Resources (`Resource`).
  4. Universal Depth & Hero Motion Standard (Mandatory for ALL stages and ALL moving entities):
     - Every moving entity (Hero, units, vehicles, drones, enemies, shuttles) in every stage/screen MUST apply continuous inward/outward perspective depth scaling (`RTSDepthPerspective` / `DepthScaler`: smaller when moving inward/upward, larger when moving outward/downward) with Y-sorted rendering.
     - The DEUS Hero Commander (`hero_sprite_frames.tres` via `RTSHeroCommander`) MUST support full movement, inward/outward depth, 360° mouse aiming, 3-weapon switching (`1/2/3` & Right-Click), Left-Click firing, Jump (`Space`), Crouch (`Shift`), and Crawl (`Ctrl`) across all stages.
  5. Universal Collapsible HUD & Unobstructed Battlefield Standard (Mandatory for ALL stages):
     - Every HUD overlay, panel, dock, bar, and **minimap/radar** (`TacticalMinimapPanel`, `ObjectivesPanel`, `CyberWarfareBar`, `RTSSquadCommandBar` details, build/production docks, scenario controls) MUST start **collapsed (`visible = false`)** behind compact dropdown/toggle icon buttons so the battlefield remains completely unobstructed by default and opens only when clicked (or via hotkey).

---

## Available Environment, Packages & Tooling Inventory
Quick reference for AI agents so every session immediately knows what binaries, libraries, MCP servers, addons, skills, and configs exist on this workstation and in this repository.

### 1. Godot Engine, Testing & Export
| Item | Version / Spec | Path / Command |
| :--- | :--- | :--- |
| **Godot Editor (GUI)** | `4.8.stable.official` | `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64.exe` (in User `PATH`) |
| **Godot Console (Headless / CLI)** | `4.8.stable.official` | `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe` (use for stdout/tests) |
| **Export Templates** | `4.8.stable` | `%APPDATA%\Godot\export_templates\4.8.stable` (directory may exist empty; download official template binaries before exporting) |
| **Workstation Hardware** | `AMD A6 PRO-7400B` (2 logical cores) | `7 GB RAM`, `AMD Radeon R5 (~1 GB VRAM)` — close Godot/Blender before running local LLM inference |
| **Godot LSP / Remote Debugger** | LSP `127.0.0.1:6005`, Debug `6007` | Configured in `.vscode/settings.json` and `.vscode/launch.json` |
| **Test Suite Runner** | 34 `.gd` scripts (`tests/`) | `powershell -ExecutionPolicy Bypass -File tools\run_all_tests.ps1` |
| **Windows Release Exporter** | Preset `"Windows Desktop"` | `powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1` |
| **Visual Frame Capture** | Windowed frame capture to `user://` | `Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --script res://tools/capture_frame.gd -- --scene=<res://...> --after=5 --out=out.png` |

### 2. CLI Tools & Runtimes (`PATH`)
| Tool / Command | Version | Purpose |
| :--- | :--- | :--- |
| `python` / `pip` | `3.13.15` / `26.2.1` | Scripting, asset generators (`tools/*.py`), `gdtoolkit` |
| `blender` | `5.3.0` (Python `3.13.13`) | `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe` (not in `PATH`; use `CYCLES` `CPU` headless since `BLENDER_EEVEE` hits `HW_UNSUPPORTED` on `AMD Radeon(TM) R5 Graphics`) |
| `gdlint` / `gdformat` / `gdparse` | `4.5.0` | GDScript linting (uses `.gdlintrc`), formatting, AST parsing |
| `rg` (`ripgrep`) | `16.0.0` | Ultra-fast codebase search (prefer over slow recursive scans) |
| `fd` | `10.5.2` | Fast file discovery |
| `git` | `2.55.0.windows.5` | Version control (`origin` on GitHub) |
| `gh` (`GitHub CLI`) | `2.106.1` | GitHub PRs, issues, repo operations |
| `magick` (`ImageMagick`) | `7.1.2-37 Q16-HDRI` | Image inspection, trimming, alpha/size ops, `.ico` export icons |
| `ffmpeg` / `ffprobe` | `9.1-full_build` | Audio/video conversion and media probing |
| `node` / `npm` / `npx` | `v24.22.0` / `12.2.0` | JS runtime & MCP servers |
| `firebase` (`firebase-tools`) | `15.34.0` | Firebase CLI (`deus-ex-code-cr86` in `.firebaserc`) |
| `agy` (`Antigravity CLI`) | `1.5.19` | Antigravity CLI & agent hub |
| `tools/optimize_audio_ffmpeg.py` | Python + `ffmpeg`/`ffprobe` | Audit `.wav`/`.ogg`, convert long/BGM tracks to `.ogg`, assemble MP4/GIF showcases |
| `tools/build_icons_and_audit_assets.py` | Python + `magick`/Pillow | Build `assets/icons/deus_app.ico`, audit texture dimensions (>1024px VRAM guard) & alpha, montage sheets |
| `tools/publish_release_gh.ps1` | PowerShell + `gh` | Run tests, build Windows release, zip package, publish GitHub Release (`-DryRun` supported) |
| `tools/android_helper.ps1` | PowerShell + `adb`/`keytool` | Check Android SDK/NDK/ADB, generate debug keystore, inspect `logcat`, install APKs |
| `tools/ollama_offline_helper.py` | Python + Ollama HTTP API | Offline JSON audit & flashpoint drafting (`qwen2.5-coder:3b`; never auto-starts daemon) |

### 3. Python 3.13.15 Installed Packages
| Package | Version | Role / Usage |
| :--- | :--- | :--- |
| `gdtoolkit` | `4.5.0` | `gdlint`, `gdformat`, `gdparse`, `gd2py` (`lark 1.2.2`, `PyYAML 6.0.3`, `radon 6.0.1`, `docopt-ng 0.9.0`, `mando 0.7.1`) |
| `pillow` (`PIL`) | `13.0.0` | PNG inspection, cropping, alpha bounds checks, sprite-sheet ops |
| `numpy` | `2.5.5` | Fast pixel/array analysis and image post-processing |
| `google-genai` | `3.9.0` | Official Gemini API SDK (`google-auth 2.63.5`, `pydantic 2.14.4`, `httpx2 2.18.1`, `websockets 17.4`, `requests 2.34.2`, `tenacity 9.1.4`, `anyio 4.16.0`) |
| `openai` | `3.66.0` | Official OpenAI SDK (`jiter 0.19.0`, `distro 1.9.0`) |
| `git-filter-repo` | `2.47.0` | Git history inspection/cleanup |
| *Other installed deps* | — | `annotated-types 0.8.0`, `certifi 2026.11.20`, `cffi 2.1.1`, `charset_normalizer 3.5.3`, `colorama 0.4.6`, `cryptography 51.0.1`, `h11 0.16.0`, `httpcore2 2.18.1`, `idna 3.22`, `pyasn1 0.6.5`, `pyasn1-modules 0.4.2`, `pycparser 3.12`, `pydantic-core 2.50.5`, `regex 2026.9.29`, `setuptools 84.0.0`, `six 1.17.0`, `sniffio 1.3.1`, `truststore 0.10.5`, `typing_extensions 4.16.0`, `typing-inspection 0.4.5`, `urllib3 2.8.0` |

### 4. Godot Project Addons & Workspace Skills
| Type | Name | Version / Scope | Location |
| :--- | :--- | :--- | :--- |
| **Godot Addon** | `@icons` | `1.5.0` | `addons/at-icons/` (custom node icon browser) |
| **Godot Addon** | `OpenAI Image Asset Generator` | `1.0.0` | `addons/openai_image_asset_generator/` (includes `image_post_processor.gd`) |
| **Agent Skill** | `godot-test-and-verify` | Testing, `gdlint`, `capture_frame.gd` | `.agents/skills/godot-test-and-verify/SKILL.md` |
| **Agent Skill** | `godot-asset-pipeline` | `tools/generate_*.py` & `process_*.gd` | `.agents/skills/godot-asset-pipeline/SKILL.md` |
| **Agent Skill** | `godot-release-export` | Windows Desktop release build | `.agents/skills/godot-release-export/SKILL.md` |

### 5. MCP Servers, Antigravity Plugins & IDE Extensions
| Category | Identifier | Details |
| :--- | :--- | :--- |
| **MCP (`godot`)** | `Coding-Solo/godot-mcp` | `C:\tools\godot-mcp\build\index.js` (registered in `C:\Users\CR_86\.gemini\config\mcp_config.json`; 14 tools: `launch_editor`, `run_project`, `get_debug_output`, `stop_project`, `get_godot_version`, `list_projects`, `get_project_info`, `create_scene`, `add_node`, `load_sprite`, `export_mesh_library`, `save_scene`, `get_uid`, `update_project_uids`) |
| **MCP (Builtin / Active)** | `vscode_vscode-controller`, `codegpt`, `gemini-api_gemini-api-docs` | VS Code automation/extensions, editor state/semantic search, live Gemini API docs |
| **Antigravity Plugins** | `firebase`, `gemini-api`, `vscode`, `context7`, `chrome-devtools-plugin`, `gdocs`, `gsheets`, `gdrive`, `gmail`, `figma`, `canva`, `cloudflare`, `mobbin`, `wordpress`, `android-cli-plugin`, `flutter`, `google-antigravity-sdk` | Installed in `C:\Users\CR_86\.gemini\config\plugins\` (some require OAuth sign-in or network access) |
| **VS Code Extensions** | `geequlim.godot-tools@2.7.1`, `google.google-antigravity@1.14.0`, `ms-python.python@2026.14.0`, `ms-python.vscode-pylance@2026.4.1`, `ms-python.debugpy@2026.6.0`, `ms-python.vscode-python-envs@1.46.0`, `eamodio.gitlens@19.7.0`, `usernamehw.errorlens@3.30.0`, `github.vscode-pull-request-github@0.186.0`, `github.vscode-github-actions@0.32.3`, `streetsidesoftware.code-spell-checker@4.10.0`, `gruntfuggly.todo-tree@0.0.226`, `pkief.material-icon-theme@5.41.0`, `aaron-bond.better-comments@3.2.0`, `jebbs.plantuml@2.18.1`, `yzhang.markdown-all-in-one@3.6.3` | Configured with `.vscode/settings.json`, `.vscode/launch.json`, `.vscode/tasks.json` |
| **Env Vars (names only)** | `GEMINI_API_KEY`, `OPENAI_API_KEY`, `BLENDER_EXE` | Set in system/user environment (`BLENDER_EXE` optional override for `tools/blender_bridge.py`; never log or print API key values) |

---

### 6. Isolated Blender + Python Procedural Asset Pipeline (Zero-Impact Sandbox)
Sidecar asset-generation system in `tools/` that builds and exports modular 2D/2.5D/isometric RTS sprites, technical maps, and procedural SFX without modifying `project.godot`, scenes, or existing approved assets.

#### A. Pipeline Variables, Projections & Variants
| Variable / Flag | Default / Values | Role & Behavior |
| :--- | :--- | :--- |
| `BLENDER_EXE` (env var) | Optional override | Custom path to `blender.exe`; otherwise `tools/blender_bridge.py` checks `PATH` then `C:\Program Files\Blender Foundation\Blender 5.3\blender.exe`. |
| `--dirs` (`blender_bridge.py render`) | `"0,90,180,270"` | Rotates 3D geometry around Z in true world space with fixed top-left key sun (`{prefix}_iso_dir{deg}.png`), avoiding broken 2D flip lighting. |
| `--ortho-scale` | `2.828427` (`0` = auto-fit) | Exact `2:1` isometric grid (`128x64` diamond tile inside `256x256` RGBA, ground anchor `(128, 174)` = `0.68 * 256`). |
| `--horiz` | Flag | Adds `2.5D` horizontal side-stage render (`{prefix}_horiz.png`, `18°` tilt in Blender / `20°` in NumPy SDF). |
| `--maps` | Flag | Adds `2`-sample camera-space `{prefix}_normal.png` and isolated unclipped `{prefix}_emissive.png` (`Emission Strength = 1.0`, shadow catchers hidden). |
| `--variants` | Flag | Synthesizes fast NumPy/Pillow state variants from `lit` + `emissive` without re-rendering Cycles: `{prefix}_amber.png` (alert/festival), `{prefix}_standby.png` (0 `sync_level` dimmed), `{prefix}_worn.png` (scuffed/maintenance). |
| `--samples` / `--size` | `14` / `256` | Cycles `CPU` samples (Adaptive Sampling + OIDN denoising) and square RGBA output resolution. |
| `--no-shadow` / `--keep-lights` | Flags | Disable ground `ShadowCatcher` or preserve lights already stored inside the `.blend` file. |
| `--no-gdignore` / `--force` | Flags (`false` by default) | By default, `.gdignore` is written into output folders and existing files are **not** overwritten unless `--force` is passed. |
| `damage` (`prototype_deus_modular_sdf.py`) | `0.0` (sample `0.85`) | Carves physical 3D craters/notches directly into SDF geometry + surface scorch/cracks. |

#### B. Generating Assets
1. **Verify Blender link:**
   `python tools/blender_bridge.py check` (or `--check`)
2. **Generate built-in modular Blender kit (`train-park`):**
   `python tools/blender_bridge.py kit --name train-park --samples 12`
   - Worker: `tools/blender_deus_modular_kit.py` -> outputs `23` transparent `256x256` RGBA sprites + source `.blend` files into `assets/originals/scenarios/silent_eclipse/blender_prototype/`.
3. **Export ANY `.blend` file or specific Collection:**
   `python tools/blender_bridge.py render --blend <path.blend> --collection <name> --out-dir <dir> --dirs 0,90,180,270 --horiz --maps --variants --samples 14`
   - Worker: `tools/blender_render_blend.py` runs headless with `--factory-startup -b` and never overwrites the source `.blend`.
4. **Generate fast pure-Python NumPy 3D SDF + DSP Audio sample:**
   `python tools/prototype_deus_modular_sdf.py`
   - Outputs `19` transparent `256x256` RGBA DEUS fortress modules + `44.1 kHz` stereo PCM WAVs (`sfx/sfx_deus_module_lock.wav`, `sfx/sfx_deus_armor_deflect.wav`) into `assets/originals/scenarios/silent_eclipse/modular_prototype/`.

#### C. Modifying Existing or Generated Assets
- **Visual 3D editing in Blender GUI:** Open saved source `.blend` files (e.g., `assets/originals/scenarios/silent_eclipse/blender_prototype/blend/deus_train_and_park_kit.blend`) in Blender 5.3, modify meshes/materials/collections, save, then run `blender_bridge.py render ... --force` to re-export all angles and maps cleanly.
- **Parametric code editing:** Edit mesh builders in `tools/blender_deus_modular_kit.py` or SDF/DSP parameters in `tools/prototype_deus_modular_sdf.py`, then re-run with `--force`.
- **Fast state tweaks:** Adjust or re-run `generate_fast_state_variants()` in `tools/blender_bridge.py` (`amber`, `standby`, `worn`) in milliseconds without re-rendering Cycles.

#### D. Inspecting & Previewing Assets
- **Inspect `.blend` structure (Collections, mesh counts, 3D bounding boxes):**
  `python tools/blender_bridge.py inspect --blend <path.blend>`
- **Visual contact sheets generated automatically:**
  - Blender kit & live Y-sorted assembly: `assets/originals/scenarios/silent_eclipse/blender_prototype/preview_01_train_and_park_kit.png` & `preview_02_blender_extensibility.png`
  - Generic `render` command sheet: `<out-dir>/preview_<prefix>.png`
  - NumPy SDF kit & live castle assembly: `assets/originals/scenarios/silent_eclipse/modular_prototype/preview_01_modular_kit_and_castle.png` & `preview_02_directions_horizontal_states.png`

#### E. Sandbox Isolation & Importing into This or Any External Project
- **Sandbox Isolation (`.gdignore`):** Draft folders (`assets/originals/scenarios/silent_eclipse/blender_prototype/` and `modular_prototype/`, plus any `--out-dir` created by `blender_bridge.py` unless `--no-gdignore` is passed) include `.gdignore` so Godot ignores raw `.blend` files, preview sheets, and unapproved drafts.
- **Promoting into Deus Ex Code:** Copy only approved individual sprite PNGs (`*_iso_dir*.png`, `*_horiz.png`, `*_normal.png`, `*_emissive.png`) or WAVs into `assets/originals/<faction>/...`, process via `tools/process_*.gd` (`addons/openai_image_asset_generator/image_post_processor.gd`) into `assets/processed/<faction>/...`, and verify with `Godot_v4.8-stable_win64_console.exe --headless --path . --quit`. Never promote `.blend` files or `preview_*.png` sheets into `assets/processed/`.
- **Fetching / Reusing in ANY External Project:**
  1. **Direct Asset Export:** Copy the self-contained individual `256x256` RGBA PNGs (isometric tile size `128x64`, ground anchor `(128, 174)`, Y-sorted by `gx + gy`) and `sfx/*.wav` directly into any Godot, Unity, Unreal, or custom 2D/2.5D engine.
  2. **On-Demand Cross-Project Rendering:** Run `python tools/blender_bridge.py render --blend <external.blend> --out-dir <external_project/assets> ...` from this repo (or copy `tools/blender_bridge.py` + `tools/blender_render_blend.py` into any project with Python `3.13`, `pillow`, `numpy`, and Blender `5.3`).

---

### 7. Reference Stage Blueprint: Mission 1 (`SYSTEM REBOOT`) — Floor Tiling, Camera & Movement Standard
Approved gold-standard implementation for isometric RTS stages in **Deus Ex Code** (seen in `المهمة 1: SYSTEM REBOOT`). New stages should inherit `RTSMissionBase` and reuse these exact systems so terrain visuals, camera feel, and unit motion stay consistent.

#### A. Stage Inheritance & Lifecycle
- **Entry Scene & Scripts:** `scenes/battlefield/mission_01_system_reboot.tscn` -> `scripts/quests/mission_01_system_reboot.gd` (`Mission01SystemReboot`) extending `scripts/quests/rts_mission_base.gd` (`RTSMissionBase`).
- **Initialization Order (`RTSMissionBase._ready()`):**
  1. `_get_mission_config()` (Mission 1 sets `enable_fog = false`, `arena_plate_path = "res://assets/environment/terrain/arena_deus_reboot_citadel.png"`, `arena_rim_color = Color("#00D4FF")`, `starting_alloys = 420`).
  2. `_build_objective_specs()` -> `_setup_audio()` -> `_setup_world_systems()` (instantiates `RTSIsoMap`, `RTSCamera`, `RTSEconomyManager`, `RTSBuildingManager`, `RTSSelectionManager`, `RTSAudioDeck`, `RTSOffscreenIndicators`).
  3. `_spawn_mission_entities()` -> `_build_mission_hud()` (mounts `RTSHeroStageBridge`, collapsible `TacticalMinimapPanel`, `ObjectivesPanel`, `RTSAudioDeckPanel`, `CyberWarfareBar`, `RTSSquadCommandBar` — all starting `visible = false`).
  4. `_update_fog_and_visibility()` -> `_refresh_objectives_ui()`.

#### B. Isometric Floor Tile Distribution & Classic 1998 Splat-Blended Terrain
- **Core Files:** `scripts/core/iso_grid.gd` (`IsoGrid`), `scripts/managers/rts_iso_map.gd` (`RTSIsoMap`), `assets/shaders/classic_1998_terrain.gdshader`.
- **Isometric Grid Math (`IsoGrid`):**
  - Default map: `map_size = Vector2i(48, 48)`, tile dimensions `TILE_WIDTH = 96.0`, `TILE_HEIGHT = 48.0` (`HALF_W = 48.0`, `HALF_H = 24.0`), `TileSet.TILE_SHAPE_ISOMETRIC` + `TILE_LAYOUT_DIAMOND_DOWN`.
  - Grid-to-world: `Vector2((cell.x - cell.y) * 48.0, (cell.x + cell.y) * 24.0)`.
  - World-to-grid: inverse projection rounded with `roundi()`.
- **Terrain Cell Classification (`RTSIsoMap.TerrainType`):**
  - `FLOOR (0)`, `CONDUIT (1)`, `DEUS_PAD (2)`, `ALLOY_NODE (3)`, `BLOCKED_PILLAR (4)`, `OUTER_FLOOR (5)`.
- **Seamless Splat-Blended Surface (`use_classic_1998_terrain = true`):**
  - Keeps `IsoTileMapLayer` hidden (`visible = false`) for logical coordinates only, and renders a single world-space `Polygon2D` (`ArenaSurface`, `_world_bounds.grow(2200.0)`, `z_index = -5`) with `classic_1998_terrain.gdshader`.
  - Paints a `64×64` `RGBA8` `splat_mask` texture in `_build_splat_texture()`:
    - `R` channel: `DEUS_PAD` & `CONDUIT` rock-road plateaus (soft radial discs, `radius = 2`).
    - `G` channel: `ALLOY_NODE` mineral resource fields (`radius = 3`).
    - `B` channel: Water & shore ponds (`radius = 6`, enabled in `aoe_grassland`).
    - `A` channel: Procedural multi-frequency trigonometric macro-noise (`nv ∈ [0, 1]`) driving organic edge breakup (`n_edge = (splat.a - 0.5) * 0.24`) and subtle tonal variation (`macro_variation = 0.07`).
  - Shader samples seamless world-tiled textures (`tile_world_size = 512.0`, `repeat_enable`, `filter_linear_mipmap`), blends layers via `smoothstep` (no visible diamond seams), animates water UVs with `TIME`, and softly darkens outside the playable perimeter (`outer_darken = 0.22`).
  - **4 Switchable Biomes (`biome_id`):** `dune_desert` (Mission 1 default: `terrain_dune_sand.png`, `terrain_dune_rock_plateau.png`, `terrain_dune_alloy_field.png`), `aoe_grassland`, `volcanic_wastes`, `tundra_highlands`.
- **Y-Sorted 2.5D Environment Props (`ClassicEnvironmentProps`, `y_sort_enabled = true`, `z_index = 1`):**
  - Places biome props on every `BLOCKED_PILLAR` (`prop_dune_rock_mesa.png`, `prop_dune_cliff_rocks.png`), ore nodes on alternating `ALLOY_NODE` cells (`prop_alloy_ore_node.png`), and 20 framing props around the outer border (`-6..map_size+5`).
  - Each prop combines a procedural elliptical `GroundShadow` (`64×32`, max alpha `0.42`, `z_index = -1`), a bottom-anchored `Sprite2D` (`offset.y = -height * 0.42`, `TEXTURE_FILTER_LINEAR_WITH_MIPMAPS`), and a matching `StaticBody2D` obstacle collider on blocked cells.

#### C. Free-Roaming RTS Camera System (`scripts/managers/rts_camera.gd`)
- **Multi-Modal Panning:**
  - `WASD` / Arrow keys (`pan_speed = 1180.0`, zoom-compensated by `1 / max(zoom.x, 0.35)`, `Shift` boosts by `fast_pan_multiplier = 1.65`).
  - **8-Way Edge Scrolling:** `edge_scroll_enabled = true`, `edge_scroll_margin = 18.0` px (auto-disabled when window is unfocused, dragging, or headless).
  - **Middle-Mouse Drag:** `MOUSE_BUTTON_MIDDLE` pans directly with zoom-compensated pointer delta and clears `follow_target`.
- **Zoom-to-Cursor & Stage Calibration:**
  - Mouse wheel adjusts `_target_zoom` by `zoom_step = 0.12` clamped to `[0.36, 1.65]`.
  - When `zoom_to_cursor = true`, shifts `_desired_position` by `mouse_offset * (1.0 / old_z - 1.0 / new_z)` so the world point under the cursor stays anchored.
  - `configure_bounds(bounds, focus_pos)` auto-calibrates initial zoom by map height (`0.94` for `<= 1850`, `0.84` for `<= 2650`, `0.72` for larger maps).
- **Smoothing, Clamping & Bookmarks:**
  - Exponential frame-rate-independent damping: `1.0 - exp(-pan_smoothing * delta)` (`pan_smoothing = 22.0`) and `1.0 - exp(-zoom_smoothing * delta)` (`zoom_smoothing = 16.0`).
  - `_clamp_pos()` keeps the camera inside `map_bounds.grow(420.0)` with dynamic zoom-aware viewport insets (`0.35 * vp_half`).
  - **Hotkeys:** `Home` returns to `home_position`; `Ctrl+F1..F4` saves camera bookmarks; `F1..F4` recalls them.

#### D. Movement, A* Navigation, Formations & Depth Scaling
- **A* Pathfinding (`scripts/core/rts_navigation_grid.gd`, `RTSNavigationGrid`):**
  - `AStarGrid2D` over `48×48` (`cell_size = Vector2(1, 1)`, `DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES`, `HEURISTIC_EUCLIDEAN`, `MAX_WAYPOINTS = 96`).
  - Baked once via `bake_from_map(iso_map)` and updated dynamically as buildings are placed/removed (`add_dynamic_block` / `remove_dynamic_block`). Unreachable goals automatically snap to the nearest walkable cell.
- **Selection, Formations & Orders (`scripts/managers/rts_selection_manager.gd`, `z_index = 25`):**
  - Left-click / drag marquee (`DRAG_THRESHOLD = 8.0`, `Shift` to append); `Ctrl+1..5` / `1..5` control groups; `X` / `H` Hold Position.
  - Right-click issues formation move orders (`IsoGrid.compute_formation_offsets(unit_count, spacing = 52.0)` with `0.65` Y-squash for isometric spacing); **double right-click** (`<= 380 ms`, `<= 48 px`) triggers sprint/run move; right-clicking an enemy issues a targeted attack order; Attack-Move mode supported.
- **Entity Physics & Universal Depth:**
  - Combat units (`scripts/combat/rts_combat_unit.gd`, `CharacterBody2D` + `move_and_slide()`) follow `RTSNavigationGrid` world waypoints with `RTSCombatBrain` AI separation and Y-sorted rendering.
  - Hero Commander (`RTSHeroCommander` via `RTSHeroStageBridge`) supports full movement, 360° mouse aim, 3-weapon switching, Jump/Crouch/Crawl, and continuous `RTSDepthPerspective` inward/outward scaling.
