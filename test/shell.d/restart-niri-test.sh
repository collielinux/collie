#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

log="$test_tmp/niri.log"
mkdir -p "$test_tmp/bin"
cat >"$test_tmp/bin/niri" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$NIRI_LOG"
if [[ $1 == "validate" ]]; then
  echo "config error" >&2
  exit "${NIRI_VALIDATE_EXIT:-0}"
fi
exit 0
SH
cat >"$test_tmp/bin/collie-wm-config" <<'SH'
#!/bin/bash
printf 'config\n' >>"$NIRI_LOG"
SH
chmod +x "$test_tmp/bin/"*

reload() {
  : >"$log"
  env HOME="$test_tmp/home" XDG_STATE_HOME="$test_tmp/state" COLLIE_PATH="$ROOT" PATH="$test_tmp/bin:$PATH" NIRI_LOG="$log" "$@" "$ROOT/bin/collie-restart-niri"
}

reload env NIRI_SOCKET=test
grep -qx 'config' "$log" || fail "reload regenerates the fragments first" "$(<"$log")"
grep -qx 'validate' "$log" || fail "reload validates the config" "$(<"$log")"
grep -qx 'msg action load-config-file' "$log" || fail "reload asks Niri to load the config" "$(<"$log")"
pass "restart niri regenerates, validates, and reloads the session"

if reload env NIRI_SOCKET=test NIRI_VALIDATE_EXIT=1 >/dev/null 2>"$test_tmp/stderr"; then
  fail "an invalid config fails the reload"
fi
! grep -q 'load-config-file' "$log" || fail "an invalid config is not loaded" "$(<"$log")"
pass "an invalid config fails the reload without loading it"

reload env -u NIRI_SOCKET
pass "reloading outside a session still validates without failing"
