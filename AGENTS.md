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
| **Godot Editor (GUI)** | `4.7.2.stable.official` | `C:\godot\Godot_v4.7.2-stable_win64.exe` (in User `PATH`) |
| **Godot Console (Headless / CLI)** | `4.7.2.stable.official` | `C:\godot\Godot_v4.7.2-stable_win64_console.exe` (use for stdout/tests) |
| **Export Templates** | `4.7.2.stable` | `%APPDATA%\Godot\export_templates\4.7.2.stable` |
| **Godot LSP / Remote Debugger** | LSP `127.0.0.1:6005`, Debug `6007` | Configured in `.vscode/settings.json` and `.vscode/launch.json` |
| **Test Suite Runner** | 34 `.gd` scripts (`tests/`) | `powershell -ExecutionPolicy Bypass -File tools\run_all_tests.ps1` |
| **Windows Release Exporter** | Preset `"Windows Desktop"` | `powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1` |
| **Visual Frame Capture** | Windowed frame capture to `user://` | `Godot_v4.7.2-stable_win64_console.exe --path . --resolution 1600x900 --script res://tools/capture_frame.gd -- --scene=<res://...> --after=5 --out=out.png` |

### 2. CLI Tools & Runtimes (`PATH`)
| Tool / Command | Version | Purpose |
| :--- | :--- | :--- |
| `python` / `pip` | `3.13.15` / `26.2.1` | Scripting, asset generators (`tools/*.py`), `gdtoolkit` |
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
| **Env Vars (names only)** | `GEMINI_API_KEY`, `OPENAI_API_KEY` | Set in system/user environment (never log or print values) |
