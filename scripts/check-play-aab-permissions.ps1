# Verify Play AABs: no REQUEST_INSTALL_PACKAGES; QUERY_ALL_PACKAGES present.
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot -Parent
Set-Location $root

$bundles = @(
    @{
        Name = 'K-Pax'
        Path = 'build\app\outputs\bundle\kpaxPlayRelease\app-kpax-play-release.aab'
    },
    @{
        Name = 'X-Plm'
        Path = 'build\app\outputs\bundle\xplmPlayRelease\app-xplm-play-release.aab'
    }
)

Add-Type -AssemblyName System.IO.Compression.FileSystem

function Get-AabManifestText([string]$aabPath) {
    $bt = Get-Command bundletool -ErrorAction SilentlyContinue
    if ($bt) {
        return & $bt.Source dump manifest --bundle $aabPath 2>&1 | Out-String
    }

    $tmp = Join-Path $env:TEMP ('play-aab-' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        $zip = [System.IO.Compression.ZipFile]::OpenRead((Resolve-Path $aabPath))
        try {
            $entry = $zip.Entries |
                Where-Object { $_.FullName -eq 'base/manifest/AndroidManifest.xml' } |
                Select-Object -First 1
            if (-not $entry) {
                $entry = $zip.Entries |
                    Where-Object { $_.FullName -like '*AndroidManifest.xml' } |
                    Select-Object -First 1
            }
            if (-not $entry) {
                throw "AndroidManifest.xml not found in $aabPath"
            }
            $out = Join-Path $tmp 'AndroidManifest.xml'
            [System.IO.Compression.ZipFileExtensions]::ExtractToFile($entry, $out, $true)
            $bytes = [System.IO.File]::ReadAllBytes($out)
            # Binary XML — string-scan permission names.
            return (
                [System.Text.Encoding]::ASCII.GetString($bytes) + "`n" +
                [System.Text.Encoding]::Unicode.GetString($bytes)
            )
        } finally {
            $zip.Dispose()
        }
    } finally {
        Remove-Item -Recurse -Force $tmp -ErrorAction SilentlyContinue
    }
}

$failed = $false
$checked = 0
foreach ($b in $bundles) {
    if (-not (Test-Path $b.Path)) {
        Write-Host "SKIP $($b.Name): missing $($b.Path)"
        continue
    }
    $checked++
    Write-Host "Checking $($b.Name): $($b.Path)"
    $text = Get-AabManifestText $b.Path
    $hasInstall = $text -match 'REQUEST_INSTALL_PACKAGES'
    $hasQuery = $text -match 'QUERY_ALL_PACKAGES'
    if ($hasInstall) {
        Write-Host '  FAIL: REQUEST_INSTALL_PACKAGES still present'
        $failed = $true
    } else {
        Write-Host '  OK: no REQUEST_INSTALL_PACKAGES'
    }
    if ($hasQuery) {
        Write-Host '  OK: QUERY_ALL_PACKAGES present'
    } else {
        Write-Host '  FAIL: QUERY_ALL_PACKAGES missing'
        $failed = $true
    }
}

if ($checked -eq 0) {
    throw 'No Play AABs found to check'
}
if ($failed) {
    throw 'Play AAB permission check failed'
}
Write-Host 'Play AAB permission check passed.'
