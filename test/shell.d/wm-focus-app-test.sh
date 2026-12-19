#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

mock_bin="$test_tmp/bin"
mkdir -p "$mock_bin"

cat >"$mock_bin/niri" <<'SH'
#!/bin/bash
if [[ $1 == "msg" && $2 == "--json" && $3 == "windows" ]]; then
  printf '%s\n' "$COLLIE_TEST_WINDOWS_JSON"
elif [[ $1 == "msg" && $2 == "action" ]]; then
  shift 2
  printf '%s\n' "$*" >>"$COLLIE_TEST_FOCUS_LOG"
fi
SH
chmod +x "$mock_bin/niri"

focus_log="$test_tmp/focus"
windows_json='[{"id":42,"app_id":"chromium","title":"Mail","is_focused":false}]'
PATH="$mock_bin:$PATH" COLLIE_TEST_WINDOWS_JSON="$windows_json" COLLIE_TEST_FOCUS_LOG="$focus_log" \
  bash "$ROOT/bin/collie-wm-focus-app" '^chromium$'

grep -Fqx 'focus-window --id 42' "$focus_log" || fail "app focus focuses the matching window by id"
pass "app focus focuses the matching window by id"

windows_json='[
  {"id":7,"app_id":"org.collie.agent","title":"kitty","is_focused":false}
]'
rm -f "$focus_log"
PATH="$mock_bin:$PATH" COLLIE_TEST_WINDOWS_JSON="$windows_json" COLLIE_TEST_FOCUS_LOG="$focus_log" \
  bash "$ROOT/bin/collie-wm-focus-app" kitty
grep -Fqx 'focus-window --id 7' "$focus_log" || fail "app focus falls back to the window title"
pass "app focus matches a window title when the app id does not match"

windows_json='[{"id":9,"app_id":"firefox","title":"Docs","is_focused":false}]'
rm -f "$focus_log"
if PATH="$mock_bin:$PATH" COLLIE_TEST_WINDOWS_JSON="$windows_json" COLLIE_TEST_FOCUS_LOG="$focus_log" \
  bash "$ROOT/bin/collie-wm-focus-app" chromium; then
  fail "app focus refuses when nothing matches"
fi
[[ ! -e $focus_log ]] || fail "app focus leaves focus unchanged when nothing matches"
pass "app focus leaves focus unchanged when nothing matches"

windows_json='[
  {"id":10,"app_id":"chromium","title":"Older","is_focused":false},
  {"id":11,"app_id":"chromium","title":"Focused","is_focused":true}
]'
rm -f "$focus_log"
PATH="$mock_bin:$PATH" COLLIE_TEST_WINDOWS_JSON="$windows_json" COLLIE_TEST_FOCUS_LOG="$focus_log" \
  bash "$ROOT/bin/collie-wm-focus-app" '^chromium$'
grep -Fqx 'focus-window --id 11' "$focus_log" || fail "app focus prefers the already focused match"
pass "app focus prefers the already focused match among several"
