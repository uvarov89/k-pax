# Local k6 against mock ops metrics (roadmap #29). Never production hosts.
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Set-Location $RepoRoot

$K6 = Get-Command k6 -ErrorAction SilentlyContinue
$MockProc = $null

function Start-MockServer {
    $existing = Get-NetTCPConnection -LocalPort 9108 -ErrorAction SilentlyContinue
    if ($existing) { return $null }
    $MockProc = Start-Process -FilePath python -ArgumentList @(
        "tools/monitoring/mock_ops_metrics_server.py",
        "--host", "127.0.0.1",
        "--port", "9108"
    ) -PassThru -WindowStyle Hidden
    Start-Sleep -Seconds 2
    return $MockProc
}

try {
    $MockProc = Start-MockServer
    if ($K6) {
        Write-Host "Running k6..."
        & k6 run tools/load/k6_localhost.js
        exit $LASTEXITCODE
    }
    Write-Host "k6 not found — using Python fallback load runner."
    python tools/load/py_localhost_load.py
    exit $LASTEXITCODE
}
finally {
    if ($MockProc -and -not $MockProc.HasExited) {
        Stop-Process -Id $MockProc.Id -Force -ErrorAction SilentlyContinue
    }
}