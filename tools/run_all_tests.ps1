param(
	[string]$GodotExe = "E:\Godot_v4.8-stable\Godot_v4.8-stable_win64_console.exe"
)

if (-not (Test-Path $GodotExe)) {
	Write-Error "Godot console executable not found at: $GodotExe"
	exit 1
}

$tests = Get-ChildItem -Path "tests" -Filter "*.gd" | Sort-Object Name
if ($tests.Count -eq 0) {
	Write-Error "No test scripts found under tests/."
	exit 1
}

$passCount = 0
$failCount = 0
$results = @()

foreach ($testFile in $tests) {
	$resPath = "res://tests/" + $testFile.Name
	$rawOutput = & $GodotExe --headless --path . --script $resPath 2>&1 | Out-String
	$exitCode = $LASTEXITCODE

	$reasons = @()
	if ($exitCode -ne 0) {
		$reasons += "ExitCode=$exitCode"
	}
	if ($rawOutput -match "SCRIPT ERROR") {
		$reasons += "SCRIPT ERROR"
	}
	if ($rawOutput -match "Parse Error") {
		$reasons += "Parse Error"
	}
	if ($rawOutput -match "\bERROR:") {
		$reasons += "Godot ERROR"
	}
	if ($rawOutput -match "ObjectDB instances were leaked") {
		$reasons += "ObjectDB leak"
	}
	if ($rawOutput -match "resources still in use") {
		$reasons += "Resources in use"
	}
	if ($rawOutput -match "(?m)^\s*FAIL\b") {
		$reasons += "FAIL assertion"
	}

	if ($reasons.Count -eq 0) {
		$passCount++
		$status = "PASS"
		$details = ""
	} else {
		$failCount++
		$status = "FAIL"
		$snippet = ($rawOutput -split "`r?`n" | Where-Object {
			$_ -match "SCRIPT ERROR|Parse Error|\bERROR:|leaked|still in use|^\s*FAIL\b"
		} | Select-Object -First 3) -join " | "
		$details = ($reasons -join ", ")
		if ($snippet) {
			$details += " :: " + $snippet
		}
	}

	$results += [PSCustomObject]@{
		Test    = $testFile.Name
		Status  = $status
		Details = $details
	}
}

$results | Format-Table -AutoSize -Wrap
Write-Host ("TOTAL PASS: {0} | FAIL: {1} | TOTAL: {2}" -f $passCount, $failCount, $tests.Count)

if ($failCount -gt 0) {
	exit 1
}
exit 0
