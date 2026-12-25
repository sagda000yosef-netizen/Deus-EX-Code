param(
    [string]$GodotExe = "E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe",
    [string]$Preset = "Windows Desktop",
    [string]$OutExe = "build\windows\DeusExCode.exe"
)

$ErrorActionPreference = "Stop"

if (-not (Test-Path "export_presets.cfg")) {
    Write-Error "Missing export_presets.cfg in project root."
    exit 1
}

if (-not (Test-Path $GodotExe)) {
    Write-Error "Godot executable not found: $GodotExe"
    exit 1
}

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"
$tplExe = Join-Path $tplDir "windows_release_x86_64.exe"
$tplFiles = if (Test-Path $tplDir) { Get-ChildItem $tplDir -File -ErrorAction SilentlyContinue } else { @() }
if (-not (Test-Path $tplDir) -or $tplFiles.Count -eq 0 -or -not (Test-Path $tplExe)) {
    Write-Warning "Godot 4.8.stable export templates are missing or empty at: $tplDir"
    Write-Output "To export the Windows EXE:"
    Write-Output "1. Open Godot 4.8 Editor -> Editor -> Manage Export Templates -> Download and Install."
    Write-Output "2. Re-run: powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1"
    exit 2
}

$outDir = Split-Path -Parent $OutExe
if (-not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

& $GodotExe --headless --path . --export-release $Preset $OutExe
if ($LASTEXITCODE -ne 0) {
    Write-Error "Export failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

$pckPath = [System.IO.Path]::ChangeExtension($OutExe, ".pck")
foreach ($f in @($OutExe, $pckPath)) {
    if (Test-Path $f) {
        $mb = [math]::Round(((Get-Item $f).Length / 1MB), 2)
        Write-Output "EXPORTED: $f ($mb MB)"
    }
}
