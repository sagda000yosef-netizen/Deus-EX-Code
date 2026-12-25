---
name: godot-asset-pipeline
description: >-
  Use when generating or post-processing faction buildings, units, arenas,
  parallax backgrounds, or weapon SFX under tools/ while keeping original
  assets unchanged and preserving transparency and aspect ratio.
---

# Godot Asset Generation & Processing Pipeline

Follow all art and safety constraints in `Gemini.md` (no overwriting existing
assets without approval, keep originals untouched, preserve aspect ratio, and
never strip dark interior sprite details).

## 1. Generation Scripts (`tools/*.py`)

- Always inspect or dry-run before hitting paid image APIs (`GEMINI_API_KEY` /
  `OPENAI_API_KEY`):
  - `python tools/generate_arenas_nano_banana.py --list`
  - `python tools/generate_arenas_nano_banana.py --dry-run --use-refs`
- Other generators in `tools/`:
  - `tools/generate_gaia_buildings.py`
  - `tools/generate_gaia_units_gemini.py`
  - `tools/generate_gaia_units_openai.py`
  - `tools/generate_oracle_prometheus_assets.py`
  - `tools/generate_weapon_sfx.py` (procedural WAV synthesis via Python stdlib)

## 2. Godot Headless Image Post-Processing (`tools/*.gd`)

Post-processing uses `addons/openai_image_asset_generator/image_post_processor.gd`
inside Godot headless mode and outputs final PNGs with alpha channel:

- Arenas & backgrounds:
  `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/process_arenas_and_bgs.gd`
- Faction units & buildings:
  - `res://tools/process_deus_units.gd`
  - `res://tools/process_ares_units.gd`
  - `res://tools/process_ares_buildings.gd`
  - `res://tools/process_gaia_units.gd`
  - `res://tools/process_gaia_buildings.gd`
  - `res://tools/process_oracle_prometheus_assets.gd`
- Preview sheets:
  `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --script res://tools/render_faction_preview_sheets.gd`

## 3. Verification

- After generating or moving `.png` assets, ensure Godot imports them cleanly
  (headless `--quit`) and run relevant tests in `tests/` (for example
  `gaia_buildings_test.gd`, `oracle_buildings_test.gd`, `prometheus_buildings_test.gd`).
