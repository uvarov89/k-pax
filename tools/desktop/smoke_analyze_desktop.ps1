# Dart analyze on lib/desktop (roadmap #29).
$ErrorActionPreference = "Stop"
$RepoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent
Set-Location $RepoRoot
dart analyze lib/desktop