---
name: godot-test-and-verify
description: >-
  Use when verifying GDScript edits, running the headless Godot 4.8 test
  suite, running an individual test script, linting with gdlint, or capturing
  visual verification frames with capture_frame.gd.
---

# Godot Test, Lint, and Visual Verification

Run verification using the console Godot executable so stdout, script errors,
and ObjectDB leak warnings are captured reliably.

## 1. Static Lint (GDScript)

- Single file:
  `gdlint "<relative-or-absolute-path>.gd"`
- Main gameplay & test directories (uses project `.gdlintrc`):
  `gdlint scripts core scenes ui arenas tests`

## 2. Headless Unit & Integration Tests

- Run a targeted test script first during iteration:
  `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --script "res://tests/<test_name>.gd"`
- Run the full suite before finishing significant changes:
  `powershell -ExecutionPolicy Bypass -File tools\run_all_tests.ps1`
- A run is only considered passing if exit code is `0` and output contains no
  `SCRIPT ERROR`, `Parse Error`, `ERROR:`, `ObjectDB instances were leaked`,
  `resources still in use`, or `FAIL` lines.

## 3. Headless Main-Scene Smoke Check

- Boot main menu scene for 200 frames at fixed 60 FPS:
  `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --headless --path . --fixed-fps 60 --quit-after 200`

## 4. Visual Frame Capture (Requires Windowed Mode, Not `--headless`)

- Capture a scene frame to `%APPDATA%\Godot\app_userdata\Deus Ex Code\<out>.png`:
  `E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe --path . --resolution 1600x900 --script res://tools/capture_frame.gd -- --scene=res://scenes/intro/deus_intro_screen.tscn --after=5 --out=intro.png`
