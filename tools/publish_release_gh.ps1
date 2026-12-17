param(
    [string]$Version = "v1.0.0-rc1",
    [switch]$DryRun,
    [switch]$SkipTests,
    [switch]$Draft
)

$ErrorActionPreference = "Stop"

$ghCmd = Get-Command gh -ErrorAction SilentlyContinue
if (-not $ghCmd) {
    Write-Error "GitHub CLI (gh) not found in PATH."
    exit 1
}

$prevErrPref = $ErrorActionPreference
$ErrorActionPreference = "Continue"
& gh auth status 2>$null | Out-Null
$ghAuthed = ($LASTEXITCODE -eq 0)
$ErrorActionPreference = $prevErrPref
if (-not $ghAuthed) {
    if ($DryRun) {
        Write-Warning "GitHub CLI is not authenticated yet (dry-run continuing)."
    } else {
        Write-Error "GitHub CLI is not authenticated. Run 'gh auth login' first."
        exit 1
    }
}

if (-not $SkipTests) {
    Write-Host "=== Step 1: Running Godot headless test suite ==="
    & powershell -ExecutionPolicy Bypass -File "tools\run_all_tests.ps1"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Tests failed; aborting release."
        exit $LASTEXITCODE
    }
} else {
    Write-Host "=== Step 1: Skipping tests (-SkipTests) ==="
}

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.7.2.stable"
$tplExe = Join-Path $tplDir "windows_release_x86_64.exe"
$hasTemplates = (Test-Path $tplDir) -and (Test-Path $tplExe)

$zipPath = "build\DeusExCode-$Version-win64.zip"
if ($DryRun -and -not $hasTemplates) {
    Write-Warning "Godot 4.7.2.stable export templates are missing at: $tplDir"
    Write-Host "[DRY-RUN] Would run: powershell -ExecutionPolicy Bypass -File tools\build_release_windows.ps1"
    Write-Host "[DRY-RUN] Would package: build\windows\* -> $zipPath"
} else {
    Write-Host "=== Step 2: Building Windows release ==="
    & powershell -ExecutionPolicy Bypass -File "tools\build_release_windows.ps1"
    if ($LASTEXITCODE -ne 0) {
        Write-Error "Windows export failed with exit code $LASTEXITCODE"
        exit $LASTEXITCODE
    }
    if (-not (Test-Path "build\windows\DeusExCode.exe")) {
        Write-Error "Missing build\windows\DeusExCode.exe after export."
        exit 1
    }
    if ($DryRun) {
        Write-Host "[DRY-RUN] Would package: build\windows\* -> $zipPath"
    } else {
        if (Test-Path $zipPath) {
            Remove-Item $zipPath -Force
        }
        Compress-Archive -Path "build\windows\*" -DestinationPath $zipPath -Force
        Write-Host "PACKAGED: $zipPath"
    }
}

$ghArgs = @(
    "release", "create", $Version, $zipPath,
    "--title", "DEUS EX CODE $Version",
    "--notes-file", "CHANGELOG.md"
)
if ($Draft) {
    $ghArgs += "--draft"
}

if ($DryRun) {
    Write-Host ("[DRY-RUN] Planned command: gh " + ($ghArgs -join " "))
    exit 0
}

Write-Host "=== Step 3: Publishing GitHub Release $Version ==="
& gh @ghArgs
if ($LASTEXITCODE -ne 0) {
    Write-Error "gh release create failed with exit code $LASTEXITCODE"
    exit $LASTEXITCODE
}
Write-Host "PUBLISHED: $Version"
exit 0
