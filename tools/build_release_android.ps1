param(
    [string]$GodotExe = "E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe",
    [string]$Preset = "Android",
    [ValidateSet("debug", "release")]
    [string]$Mode = "debug",
    [string]$OutPath = "build\android\DeusExCode.apk",
    [switch]$Install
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
$tplName = if ($Mode -eq "release") { "android_release.apk" } else { "android_debug.apk" }
$tplApk = Join-Path $tplDir $tplName
if (-not (Test-Path $tplApk)) {
    Write-Warning "Godot 4.8.stable Android export template missing at: $tplApk"
    Write-Output "1. Open Godot 4.8 Editor -> Editor -> Manage Export Templates -> Download and Install."
    Write-Output "2. Re-run: powershell -ExecutionPolicy Bypass -File tools\build_release_android.ps1 -Mode $Mode"
    exit 2
}

$outDir = Split-Path -Parent $OutPath
if ($outDir -and -not (Test-Path $outDir)) {
    New-Item -ItemType Directory -Path $outDir -Force | Out-Null
}

$exportFlag = if ($Mode -eq "release") { "--export-release" } else { "--export-debug" }
& $GodotExe --headless --path . $exportFlag $Preset $OutPath
if ($LASTEXITCODE -ne 0) {
    Write-Error "Android export failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}

if (Test-Path $OutPath) {
    $mb = [math]::Round(((Get-Item $OutPath).Length / 1MB), 2)
    Write-Output "EXPORTED: $OutPath ($mb MB)"
}

if ($Install) {
    & powershell -ExecutionPolicy Bypass -File "tools\android_helper.ps1" -Action install -ApkPath $OutPath
    exit $LASTEXITCODE
}
