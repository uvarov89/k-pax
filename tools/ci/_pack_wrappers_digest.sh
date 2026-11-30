#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/../.."
mkdir -p /tmp/kpax-wrap-out
# Match Actions workflow: tar -C tools/ci/wrappers -czf … kpax-ci scripts
tar -C tools/ci/wrappers -czf /tmp/kpax-wrap-out/wrappers.tgz kpax-ci scripts
DIGEST=$(sha256sum /tmp/kpax-wrap-out/wrappers.tgz | awk '{print $1}')
echo "WRAPPERS_DIGEST=$DIGEST"
bash tools/ci/wrappers_pack_validate.sh /tmp/kpax-wrap-out/wrappers.tgz "$DIGEST"
echo "STATUS=OK"
