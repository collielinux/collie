#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

run_node_test <<'JS'
const nightlight = requireFromRoot('shell/plugins/services/nightlight/NightlightModel.js')

assertEqual(nightlight.temperatureFromOutput('4000\n'), 4000, 'nightlight parses the saved temperature')
assertEqual(nightlight.temperatureFromOutput(''), null, 'nightlight treats an empty state as unknown')
assertEqual(nightlight.isNightlight(4000), true, 'nightlight reports warm temperatures as enabled')
assertEqual(nightlight.isNightlight(5999), true, 'nightlight reports warmer-than-identity values as enabled')
assertEqual(nightlight.isNightlight(6000), false, 'nightlight reports identity temperature as disabled')
assertEqual(nightlight.isNightlight(null), false, 'nightlight reports unknown temperature as disabled')
JS

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

mkdir -p "$TMPDIR/bin" "$TMPDIR/state"
STATE="$TMPDIR/state/collie/nightlight-temperature"
RUNNING="$TMPDIR/wlsunset-running"
SHELL_LOG="$TMPDIR/collie-shell-log"

cat >"$TMPDIR/bin/pgrep" <<'SH'
#!/bin/bash
[[ -e $NIGHTLIGHT_RUNNING ]]
SH
cat >"$TMPDIR/bin/pkill" <<'SH'
#!/bin/bash
rm -f "$NIGHTLIGHT_RUNNING"
SH
cat >"$TMPDIR/bin/setsid" <<'SH'
#!/bin/bash
touch "$NIGHTLIGHT_RUNNING"
printf '%s\n' "$*" >>"$NIGHTLIGHT_LOG"
SH
cat >"$TMPDIR/bin/collie-shell" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$COLLIE_SHELL_LOG"
SH
chmod +x "$TMPDIR/bin/"*

nightlight_cli() {
  PATH="$TMPDIR/bin:$PATH" \
  XDG_STATE_HOME="$TMPDIR/state" \
  NIGHTLIGHT_RUNNING="$RUNNING" \
  NIGHTLIGHT_LOG="$TMPDIR/wlsunset.log" \
  COLLIE_SHELL_LOG="$SHELL_LOG" \
    "$ROOT/bin/collie-toggle-nightlight" "$@"
}

nightlight_status() {
  mkdir -p "${STATE%/*}"
  printf '%s\n' "$1" >"$STATE"
  nightlight_cli --status
}

[[ $(nightlight_status 4000 | jq -r .enabled) == "false" ]] || fail "nightlight status requires the filter to be running"
pass "nightlight status requires the filter to be running"
touch "$RUNNING"
[[ $(nightlight_status 4000 | jq -r .enabled) == "true" ]] || fail "nightlight status reports 4000K as enabled"
pass "nightlight status reports 4000K as enabled"
[[ $(nightlight_status 5999 | jq -r .enabled) == "true" ]] || fail "nightlight status reports warmer-than-identity values as enabled"
pass "nightlight status reports warmer-than-identity values as enabled"
[[ $(nightlight_status 6000 | jq -r .enabled) == "false" ]] || fail "nightlight status reports identity temperature as disabled"
pass "nightlight status reports identity temperature as disabled"
[[ $(nightlight_status 6500 | jq -r .enabled) == "false" ]] || fail "nightlight status reports daylight temperature as disabled"
pass "nightlight status reports daylight temperature as disabled"

printf '6500\n' >"$STATE"
rm -f "$RUNNING"
: >"$SHELL_LOG"; : >"$TMPDIR/wlsunset.log"
nightlight_cli >/dev/null
sleep 0.1
[[ $(<"$STATE") == 4000 ]] || fail "nightlight toggle warms the screen from daylight"
[[ -e $RUNNING ]] || fail "nightlight toggle starts wlsunset"
grep -Fq -- 'wlsunset -T 4000 -t 4000' "$TMPDIR/wlsunset.log" || fail "nightlight toggle starts wlsunset at the night temperature"
grep -Fqx -- '-q nightlight refresh' "$SHELL_LOG" || fail "nightlight toggle nudges the shell nightlight service"
pass "nightlight toggle warms the screen and starts wlsunset"

nightlight_cli >/dev/null
[[ $(<"$STATE") == 6500 ]] || fail "nightlight toggle restores daylight from night light"
[[ ! -e $RUNNING ]] || fail "nightlight toggle stops wlsunset when turning off"
pass "nightlight toggle restores daylight and stops wlsunset"

rg -F 'wlsunset' "$ROOT/shell/plugins/services/nightlight/Service.qml" >/dev/null ||
  fail "nightlight service drives wlsunset"
pass "nightlight service drives wlsunset"
