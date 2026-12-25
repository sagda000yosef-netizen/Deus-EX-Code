param(
    [ValidateSet("check", "devices", "logcat", "gen-keystore", "install")]
    [string]$Action = "check",
    [string]$ApkPath = "",
    [string]$KeystorePath = "build\android\deus_debug.keystore"
)

$ErrorActionPreference = "Stop"

$sdkRoot = $env:ANDROID_HOME
if (-not $sdkRoot -or -not (Test-Path $sdkRoot)) { $sdkRoot = $env:ANDROID_SDK_ROOT }
if (-not $sdkRoot -or -not (Test-Path $sdkRoot)) { $sdkRoot = "E:\Android\Sdk" }
if (-not (Test-Path $sdkRoot)) { $sdkRoot = Join-Path $env:LOCALAPPDATA "Android\Sdk" }
$adbExe = Join-Path $sdkRoot "platform-tools\adb.exe"
if (-not (Test-Path $adbExe)) {
    $adbCmd = Get-Command adb -ErrorAction SilentlyContinue
    if ($adbCmd) { $adbExe = $adbCmd.Source }
}

$keytoolExe = "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe"
if (-not (Test-Path $keytoolExe)) {
    $ktCmd = Get-Command keytool -ErrorAction SilentlyContinue
    if ($ktCmd) { $keytoolExe = $ktCmd.Source }
}

$tplDir = Join-Path $env:APPDATA "Godot\export_templates\4.8.stable"

switch ($Action) {
    "check" {
        Write-Host "=== Android Toolchain Check ==="
        Write-Host ("Android SDK : " + ($(if (Test-Path $sdkRoot) { "OK ($sdkRoot)" } else { "MISSING" })))
        Write-Host ("ADB         : " + ($(if (Test-Path $adbExe) { "OK ($adbExe)" } else { "MISSING" })))
        Write-Host ("Keytool     : " + ($(if (Test-Path $keytoolExe) { "OK ($keytoolExe)" } else { "MISSING" })))
        $ndkDir = Join-Path $sdkRoot "ndk"
        $ndkVers = if (Test-Path $ndkDir) { (Get-ChildItem $ndkDir -Directory | Select-Object -ExpandProperty Name) -join ", " } else { "" }
        Write-Host ("Android NDK : " + ($(if ($ndkVers) { "OK ($ndkVers)" } else { "MISSING" })))
        $hasApkTpl = (Test-Path (Join-Path $tplDir "android_release.apk")) -or (Test-Path (Join-Path $tplDir "android_debug.apk"))
        Write-Host ("Godot Tpls  : " + ($(if ($hasApkTpl) { "OK ($tplDir)" } else { "MISSING Android export templates in $tplDir" })))
        if (Test-Path $adbExe) {
            Write-Host "=== Connected ADB Devices ==="
            & $adbExe devices
        }
        exit 0
    }
    "devices" {
        if (-not (Test-Path $adbExe)) { Write-Error "adb.exe not found."; exit 1 }
        & $adbExe devices -l
        exit $LASTEXITCODE
    }
    "logcat" {
        if (-not (Test-Path $adbExe)) { Write-Error "adb.exe not found."; exit 1 }
        & $adbExe logcat -s godot:V AndroidRuntime:E
        exit $LASTEXITCODE
    }
    "gen-keystore" {
        if (-not (Test-Path $keytoolExe)) { Write-Error "keytool.exe not found."; exit 1 }
        if (Test-Path $KeystorePath) {
            Write-Warning "Keystore already exists (refusing to overwrite): $KeystorePath"
            exit 0
        }
        $ksDir = Split-Path -Parent $KeystorePath
        if ($ksDir -and -not (Test-Path $ksDir)) {
            New-Item -ItemType Directory -Path $ksDir -Force | Out-Null
        }
        & $keytoolExe -genkey -v -keystore $KeystorePath -alias deus_ex_code `
            -keyalg RSA -keysize 2048 -validity 10000 `
            -storepass android -keypass android `
            -dname "CN=CR86 Studio,O=DeusExCode,C=EG"
        exit $LASTEXITCODE
    }
    "install" {
        if (-not (Test-Path $adbExe)) { Write-Error "adb.exe not found."; exit 1 }
        if (-not $ApkPath -or -not (Test-Path $ApkPath)) {
            Write-Error "Provide a valid -ApkPath to install."
            exit 1
        }
        & $adbExe install -r $ApkPath
        exit $LASTEXITCODE
    }
}
