# Signed Android APKs for K-Pax + X-Plm 2.0.8 (#92 CDN / update telemetry).
# Uses --build-name/--build-number so Orbit pubspec 2.0.2+ can stay for Windows.
# Default: build + cert-check only. Pass -Publish to create/upload GitHub Releases.
[CmdletBinding()]
param(
    [switch]$Publish,
    [switch]$SkipPublish
)
$ErrorActionPreference = 'Stop'
if ($SkipPublish) { $Publish = $false }
Push-Location (Split-Path $PSScriptRoot -Parent)
try {
    if (!(Test-Path 'android/key.properties')) { throw 'Missing android/key.properties' }
    & flutter pub get
    if ($LASTEXITCODE -ne 0) { throw 'flutter pub get failed' }
    $sdk = if ($env:ANDROID_HOME) { $env:ANDROID_HOME } else { $env:ANDROID_SDK_ROOT }
    if (!$sdk) { $sdk = Join-Path $env:LOCALAPPDATA 'Android/Sdk' }
    $apksigner = Get-ChildItem -LiteralPath (Join-Path $sdk 'build-tools') -Filter 'apksigner.bat' -Recurse -ErrorAction Stop |
        Sort-Object FullName -Descending | Select-Object -First 1 -ExpandProperty FullName
    New-Item -ItemType Directory -Path 'build/release' -Force | Out-Null
    $notes = @(
        '2.0.8:',
        '- No false "access ended" when the subscription host is slow or unreachable',
        '- Splash no longer waits for the subscription fetch (3s cap, rest in background)',
        '- Renewed expiry is saved; last good subscription cached in secure storage for offline cold start',
        '- Rollback: v2.0.7 / v1.0.70 tags'
    ) -join "`n"
    $brands = @(
        @{ Key='kpax'; Brand='kpax'; Flavor='kpaxDirect'; Path='app-kpaxdirect-release.apk'; PrevTag='v2.0.7'; Prev='K-Pax-2.0.7.apk'; File='K-Pax-2.0.8.apk'; Tag='v2.0.8'; Name='K-Pax 2.0.8 Android' },
        @{ Key='xplm'; Brand='xplm'; Flavor='xplmDirect'; Path='app-xplmdirect-release.apk'; PrevTag='v2.0.7-xplm'; Prev='X-Plm-2.0.7.apk'; File='X-Plm-2.0.8.apk'; Tag='v2.0.8-xplm'; Name='X-Plm 2.0.8 Android' }
    )
    foreach ($item in $brands) {
        & flutter build apk --release --flavor $item.Flavor "--dart-define=BRAND=$($item.Brand)" `
            --build-name=2.0.8 --build-number=208
        if ($LASTEXITCODE -ne 0) { throw "build failed $($item.Key)" }
        $newApk = Join-Path 'build/app/outputs/flutter-apk' $item.Path
        $oldApk = Join-Path $env:TEMP $item.Prev
        curl.exe -L --retry 5 --retry-delay 2 -o $oldApk "https://github.com/uvarov89/k-pax/releases/download/$($item.PrevTag)/$($item.Prev)"
        if ($LASTEXITCODE -ne 0) { throw "download prev failed" }
        $oldSignature = (& $apksigner verify --print-certs $oldApk 2>&1 | Out-String)
        $newSignature = (& $apksigner verify --print-certs $newApk 2>&1 | Out-String)
        $rx = 'Signer #1 certificate SHA-256 digest:\s*([0-9a-f]+)'
        $oldCert = [regex]::Match($oldSignature, $rx).Groups[1].Value
        $newCert = [regex]::Match($newSignature, $rx).Groups[1].Value
        if (!$oldCert -or $oldCert -ne $newCert) { throw "cert mismatch $($item.Key)" }
        Copy-Item $newApk (Join-Path 'build/release' $item.File) -Force
        Write-Host "Verified $($item.Key) cert=$newCert"
    }
    if (-not $Publish) {
        Write-Host 'Built under build/release/ (no GitHub publish). Re-run with -Publish after owner approve.'
        return
    }
    foreach ($item in $brands) {
        $file = Join-Path 'build/release' $item.File
        $prevEap = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
        & gh release view $item.Tag --repo uvarov89/k-pax 1>$null 2>$null
        $viewExit = $LASTEXITCODE
        $ErrorActionPreference = $prevEap
        if ($viewExit -eq 0) {
            & gh release upload $item.Tag $file --repo uvarov89/k-pax --clobber
        } else {
            & gh release create $item.Tag $file --repo uvarov89/k-pax --target main --title $item.Name --notes $notes --latest=$false
        }
        if ($LASTEXITCODE -ne 0) { throw "publish failed $($item.Key)" }
        Write-Host "Published $($item.Name)"
    }
} finally { Pop-Location }


