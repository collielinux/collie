#!/bin/bash

source "$(dirname "$0")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
niri_log="$test_tmp/niri.log"
mkdir -p "$mock_bin"

cat >"$mock_bin/niri" <<'SH'
#!/bin/bash
if [[ $1 == "msg" && $2 == "--json" && $3 == "windows" ]]; then
  default_windows='[{"id":10,"pid":0},{"id":11,"pid":0}]'
  printf '%s\n' "${TEST_WINDOWS:-$default_windows}"
else
  shift 2
  printf '%s\n' "$*" >>"$NIRI_LOG"
fi
SH
chmod +x "$mock_bin/niri"

PATH="$mock_bin:$PATH" NIRI_LOG="$niri_log" "$ROOT/bin/collie-wm-window-close-all"

expected_log="$test_tmp/expected.log"
printf '%s\n' 'close-window --id 10' 'close-window --id 11' 'focus-workspace 1' >"$expected_log"

diff -u "$expected_log" "$niri_log" || fail "close-all targets each window through Niri"
pass "close-all targets each window through Niri"

export PATH="$mock_bin:$PATH" NIRI_LOG="$niri_log"
sleep 0.2 &
first_pid=$!
sleep 0.4 &
second_pid=$!
export TEST_WINDOWS="[{\"id\":10,\"pid\":$first_pid},{\"id\":11,\"pid\":$second_pid},{\"id\":12,\"pid\":$first_pid}]"
timeout 1s "$ROOT/bin/collie-wm-window-close-all" --wait || fail "waiting succeeds"
! kill -0 "$first_pid" 2>/dev/null || fail "wait includes first application"
! kill -0 "$second_pid" 2>/dev/null || fail "wait includes last application"
pass "wait follows application exits, including multiple windows from one process"

TEST_WINDOWS='[]' timeout 1s "$ROOT/bin/collie-wm-window-close-all" --wait || fail "empty desktop exits immediately"
pass "empty desktop exits immediately"

TEST_WINDOWS="[{\"id\":10,\"pid\":$first_pid},{\"id\":11,\"pid\":0},{\"id\":12}]" timeout 1s "$ROOT/bin/collie-wm-window-close-all" --wait || fail "already exited and missing PIDs succeed"
pass "already exited and missing PIDs succeed"
