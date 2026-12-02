#!/usr/bin/env bash
# Dart analyze on lib/desktop (roadmap #29).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
cd "$ROOT"
dart analyze lib/desktop