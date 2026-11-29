# Build brand-specific WFP watchdog (requires VS Build Tools / cl.exe on PATH).
# Set APP_BRAND=xplm for X-Plm; default is K-Pax.
# Output: windows/wfp_service/wfp_watchdog.exe — copy into Flutter ReleaseDir for Inno.
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
Push-Location $here
try {
  $defs = @('/DUNICODE', '/D_UNICODE')
  if ($env:APP_BRAND -eq 'xplm') {
    $defs += '/DAPP_BRAND_XPLM'
  }
  cl /nologo /EHsc /O2 $defs wfp_watchdog_main.cpp /Fe:wfp_watchdog.exe /link fwpuclnt.lib rpcrt4.lib advapi32.lib
  Write-Host "OK: $here\wfp_watchdog.exe"
} finally {
  Pop-Location
}
