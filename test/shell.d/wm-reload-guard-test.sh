#!/bin/bash

set -euo pipefail

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

export NIRI_SOCKET=test
state_home="$test_tmp/state"
stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"
printf '#!/bin/bash\nexit 0\n' >"$stub_bin/niri"
chmod +x "$stub_bin/niri"

guard() {
  HOME="$test_tmp/home" XDG_STATE_HOME="$state_home" COLLIE_PATH="$ROOT" PATH="$stub_bin:$ROOT/bin:$PATH" \
    "$ROOT/bin/collie-wm-reload-guard" "$@"
}

guard paused && fail "reload guard reports itself unpaused before any transaction"
pass "reload guard reports itself unpaused before any transaction"

guard pause
guard paused || fail "reload guard reports itself paused during a transaction"
pass "reload guard pauses and reports a held reload"

guard resume
guard paused && fail "reload guard reports itself unpaused after resume"
[[ ! -f $state_home/collie/wm-reload-paused ]] || fail "resume clears the paused marker"
pass "reload guard resumes and clears the marker"
