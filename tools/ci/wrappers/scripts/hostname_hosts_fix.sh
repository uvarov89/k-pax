#!/usr/bin/env bash
# Cosmetics: silence "sudo: unable to resolve host <name>" by ensuring
# the short hostname maps to 127.0.0.1 in /etc/hosts. Idempotent.
set -euo pipefail
hn="$(hostname 2>/dev/null || true)"
hn="${hn%%.*}"
if [[ -z "$hn" || "$hn" == "localhost" ]]; then
  echo "STATUS=OK hostname-fix skip hn=${hn:-empty}"
  exit 0
fi
hosts=/etc/hosts
if grep -Eq "^[[:space:]]*127\\.0\\.0\\.1[[:space:]].*[[:space:]]${hn}([[:space:]]|$)" "$hosts" 2>/dev/null \
  || grep -Eq "^[[:space:]]*127\\.0\\.0\\.1[[:space:]]+${hn}([[:space:]]|$)" "$hosts" 2>/dev/null; then
  echo "STATUS=OK hostname-fix already hn=$hn"
  exit 0
fi
printf '\n127.0.0.1 %s\n' "$hn" >>"$hosts"
echo "STATUS=OK hostname-fix added hn=$hn"
