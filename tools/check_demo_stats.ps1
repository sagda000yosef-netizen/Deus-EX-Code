param(
    [string]$ProjectId = "deus-ex-code-cr86"
)

$ErrorActionPreference = "Stop"

$rawJson = & firebase database:get /telemetry --project $ProjectId --non-interactive 2>&1 | Out-String
if ($LASTEXITCODE -ne 0) {
    Write-Error "Failed to read telemetry from Firebase: $rawJson"
    exit $LASTEXITCODE
}

$tmpFile = Join-Path $env:TEMP "deus_telemetry_stats.json"
$startIdx = $rawJson.IndexOf("{")
if ($startIdx -lt 0) {
    Write-Host "=== Deus Ex Code Demo Stats ($ProjectId) ==="
    Write-Host "No telemetry sessions recorded yet (database returned null)."
    Write-Host "Open https://deus-ex-code-cr86.web.app once to record the first session."
    exit 0
}

$cleanJson = $rawJson.Substring($startIdx).Trim()
[System.IO.File]::WriteAllText($tmpFile, $cleanJson, [System.Text.UTF8Encoding]::new($false))

python -c "
import json, datetime
from collections import Counter
from pathlib import Path

data = json.loads(Path(r'$tmpFile').read_text(encoding='utf-8')) or {}
players = data.get('unique_players') or {}
sessions_by_uid = data.get('sessions') or {}

total_sessions = 0
loaded_count = 0
platforms = Counter()
hosts = Counter()
recent = []

for uid, smap in sessions_by_uid.items():
    if not isinstance(smap, dict):
        continue
    for sid, s in smap.items():
        if not isinstance(s, dict):
            continue
        total_sessions += 1
        if s.get('loaded_game'):
            loaded_count += 1
        platforms[str(s.get('platform', 'unknown'))] += 1
        hosts[str(s.get('host', 'unknown'))] += 1
        ts = s.get('started_at') or 0
        recent.append((ts, s.get('platform', '?'), s.get('host', '?'), bool(s.get('loaded_game')), s.get('screen', '?')))

recent.sort(key=lambda x: x[0], reverse=True)
print('=== Deus Ex Code Demo Stats ($ProjectId) ===')
print(f'Unique Players     : {len(players)}')
print(f'Total Opens/Tries  : {total_sessions}')
print(f'Full Game Loads    : {loaded_count}')
print('By Platform        :', dict(platforms) if platforms else 'none')
print('By Host            :', dict(hosts) if hosts else 'none')
if recent:
    print('--- Last 5 Sessions ---')
    for ts, plat, host, loaded, scr in recent[:5]:
        dt = datetime.datetime.fromtimestamp(ts / 1000.0).strftime('%Y-%m-%d %H:%M:%S') if ts else 'n/a'
        print(f'  {dt} | {plat:7s} | loaded={str(loaded):5s} | {scr:9s} | {host}')
"

Remove-Item $tmpFile -ErrorAction SilentlyContinue
