# Build + publish signed-ready K-Pax Windows 2.0.3 installer (K-Pax only).
# Requires: flutter, Inno Setup 6 (ISCC), gh auth, provisioned sing-box 1.13.21.
[CmdletBinding()]
param(
    [switch]$SkipPublish
)
$ErrorActionPreference = 'Stop'
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (!$SkipPublish) {
        if (!(Get-Command gh -ErrorAction SilentlyContinue)) {
            throw 'GitHub CLI (gh) not found. Use -SkipPublish or install gh.'
        }
        & gh auth status
        if ($LASTEXITCODE -ne 0) { throw 'GitHub CLI is not authenticated. Use -SkipPublish or run gh auth login.' }
    }

    $manifest = Get-Content 'pubspec.yaml' -Raw
    if ($manifest -notmatch '(?m)^version:\s*2\.0\.3\+203\s*$') {
        throw 'Expected pubspec.yaml version 2.0.3+203. Update source before release.'
    }

    $versionFile = 'third_party/sing-box/windows/VERSION'
    if (!(Test-Path $versionFile) -or ((Get-Content $versionFile -Raw).Trim() -ne '1.13.21')) {
        throw 'sing-box Windows binary is not 1.13.21. Run scripts/provision-windows-native.ps1 first.'
    }

    $isccCandidates = @(
        (Join-Path $env:LOCALAPPDATA 'Programs\Inno Setup 6\ISCC.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Inno Setup 6\ISCC.exe'),
        (Join-Path $env:ProgramFiles 'Inno Setup 6\ISCC.exe')
    )
    $iscc = $isccCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (!$iscc) { throw 'ISCC.exe not found. Install Inno Setup 6.' }

    $vcvars = 'C:\Program Files (x86)\Microsoft Visual Studio\2022\BuildTools\VC\Auxiliary\Build\vcvars64.bat'
    if (!(Test-Path $vcvars)) { throw "vcvars64.bat not found at $vcvars" }
    $rcCandidates = @(
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin\10.0.22621.0\x64\rc.exe'),
        (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin\10.0.26100.0\x64\rc.exe')
    )
    $rcExe = $rcCandidates | Where-Object { Test-Path $_ } | Select-Object -First 1
    if (!$rcExe) {
        $rcExe = Get-ChildItem -LiteralPath (Join-Path ${env:ProgramFiles(x86)} 'Windows Kits\10\bin') -Recurse -Filter 'rc.exe' -ErrorAction SilentlyContinue |
            Where-Object { $_.FullName -match '\\x64\\rc\.exe$' } |
            Sort-Object FullName -Descending |
            Select-Object -First 1 -ExpandProperty FullName
    }
    if (!$rcExe) { throw 'Windows SDK rc.exe not found.' }

    $notes = @'
2.0.3: Full-Review 19-screen K-Pax space shell (Windows). Rollback: v1.0.70 / v2.0.2-windows.
'@

    $item = @{
        Key = 'kpax'
        DartBrand = 'kpax'
        Exe = 'KPax.exe'
        Iss = 'windows\installer\k-pax.iss'
        File = 'K-Pax-Setup-2.0.3.exe'
        Tag = 'v2.0.3-windows'
        Name = 'K-Pax 2.0.3 Windows'
    }

    New-Item -ItemType Directory -Path 'build\release' -Force | Out-Null

    function Clear-WindowsBuildTree {
        param([string]$Path = 'build\windows')
        if (!(Test-Path -LiteralPath $Path)) { return }
        $prevEap = $ErrorActionPreference
        $ErrorActionPreference = 'Continue'
        try {
            Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue |
                ForEach-Object {
                    Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
                }
            Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -LiteralPath $Path) {
                $parkName = "windows.old.$((Get-Date).ToString('yyyyMMddHHmmss'))"
                Rename-Item -LiteralPath $Path -NewName $parkName -ErrorAction SilentlyContinue
            }
        } finally {
            $ErrorActionPreference = $prevEap
        }
    }

    Clear-WindowsBuildTree

    $cmd = @"
@echo off
call "$vcvars" >nul
cd /d "%CD%"
set APP_BRAND=
set "RC=$rcExe"
set "CMAKE_RC_COMPILER=$rcExe"
call flutter build windows --release --dart-define=BRAND=kpax --build-name=2.0.3 --build-number=203
exit /b %ERRORLEVEL%
"@
    $tmp = Join-Path $env:TEMP 'kpax-win-build-2.0.3.cmd'
    Set-Content -Path $tmp -Value $cmd -Encoding ASCII
    try {
        & cmd.exe /c $tmp
        if ($LASTEXITCODE -ne 0) { throw 'Windows build failed for kpax' }
    } finally {
        Remove-Item $tmp -Force -ErrorAction SilentlyContinue
    }

    $releaseDir = 'build\windows\x64\runner\Release'
    $exePath = Join-Path $releaseDir $item.Exe
    if (!(Test-Path $exePath)) { throw "Missing exe after build: $exePath" }
    Copy-Item 'third_party\sing-box\windows\sing-box.exe' (Join-Path $releaseDir 'sing-box.exe') -Force
    Copy-Item 'third_party\sing-box\windows\wintun.dll' (Join-Path $releaseDir 'wintun.dll') -Force

    & $iscc $item.Iss
    if ($LASTEXITCODE -ne 0) { throw 'ISCC failed for kpax' }

    $setup = Join-Path 'build\windows\installer' $item.File
    if (!(Test-Path $setup)) { throw "Installer missing: $setup" }
    $dest = Join-Path 'build\release' $item.File
    Copy-Item $setup $dest -Force
    Write-Host "Built $($item.File)"

    Remove-Item Env:APP_BRAND -ErrorAction SilentlyContinue

    if ($SkipPublish) {
        Write-Host 'SkipPublish set: installer staged under build/release/.'
        return
    }

    $prevEap = $ErrorActionPreference
    $ErrorActionPreference = 'Continue'
    & gh release view $item.Tag --repo uvarov89/k-pax 1>$null 2>$null
    $viewExit = $LASTEXITCODE
    $ErrorActionPreference = $prevEap
    if ($viewExit -eq 0) {
        & gh release upload $item.Tag $dest --repo uvarov89/k-pax --clobber
    } else {
        & gh release create $item.Tag $dest --repo uvarov89/k-pax --target main --title $item.Name --notes $notes --latest=$false
    }
    if ($LASTEXITCODE -ne 0) { throw 'GitHub Windows release failed for kpax' }
    Write-Host "Published $($item.Name)"
} finally {
    Remove-Item Env:APP_BRAND -ErrorAction SilentlyContinue
    Pop-Location
}
