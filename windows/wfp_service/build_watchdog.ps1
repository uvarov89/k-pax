# Build KpaxWfpWatchdog (requires VS Build Tools / cl.exe on PATH).
# Output: windows/wfp_service/wfp_watchdog.exe — copy into Flutter ReleaseDir for Inno.
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $here
try {
  cl /nologo /EHsc /O2 /DUNICODE /D_UNICODE wfp_watchdog_main.cpp /Fe:wfp_watchdog.exe /link fwpuclnt.lib rpcrt4.lib advapi32.lib
  Write-Host "OK: $here\wfp_watchdog.exe"
} finally {
  Pop-Location
}
