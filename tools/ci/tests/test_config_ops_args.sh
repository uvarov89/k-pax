#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "$0")/../lib/config_ops_args.sh"
ACTION=patch KIND=singbox TARGETS=pl PANEL=panel.example DRY_RUN=true
PATCH_SET='set:dns.server.dns-local.address=1.1.1.1'
config_ops_validate
[[ "${#PATCH_ARGS[@]}" == 1 ]]
reject() {
  if ( "$@" ); then echo 'unexpected acceptance' >&2; exit 1; fi
}
bad_target() { TARGETS='../bad'; config_ops_validate; }
bad_patch() { PATCH_SET="$1"; config_ops_validate; }
bad_backup() { BACKUP_NAME="$1"; config_ops_validate; }
bad_deadman() { DEADMAN="$1"; config_ops_validate; }
bad_digest() { PATCH_DIGEST="$1"; config_ops_validate; }
reject bad_target
reject bad_patch 'set:log.level=warn;echo test'
reject bad_patch 'set:log.level=$(echo_test)'
reject bad_patch $'set:log.level=warn\nset:log.level=info'
reject bad_patch 'set:log.level=warn  set:log.level=info'
reject bad_backup '../backup'
reject bad_deadman '31'
reject bad_digest 'not-a-digest'
# Round trip via the same remote POSIX shell without invoking any SSH.
cmd=$(remote_argv printf '%s\n' "a'b" 'two words' '$(echo test)' ';')
[[ "$(sh -c "$cmd")" == $'a\'b\ntwo words\n$(echo test)\n;' ]]
echo 'config argument boundary tests passed'
