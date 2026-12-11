---
name: godot-release-export
description: >-
  Use when exporting or verifying a Windows Desktop release build of Deus Ex
  Code using export_presets.cfg and tools/build_release_windows.ps1.
---

# Godot Windows Release Export

## 1. Preflight Checks

1. Run the headless test suite first:
   `powershell -ExecutionPolicy Bypass -File tools\run_all_tests.ps1`
2. Verify export templates exist at:
   `%APPDATA%\Godot\export_templates\4.7.2.stable`
3. Verify `export_presets.cfg` contains the `"Windows Desktop"` preset
   targeting `build/windows/DeusExCode.exe` (note `/build/` is gitignored).

## 2. Build Release

Run:
`powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1`

## 3. Output Verification

Confirm the script reports `EXPORTED:` with non-zero file sizes for both:
- `build\windows\DeusExCode.exe`
- `build\windows\DeusExCode.pck`
