#!/bin/bash

source "$(dirname "$0")/base-test.sh"

test_bin=$(mktemp -d)
outputs_file=$(mktemp)
workspaces_file=$(mktemp)

cleanup() {
  rm -rf "$test_bin"
  rm -f "$outputs_file" "$workspaces_file"
}
trap cleanup EXIT

cat >"$test_bin/niri" <<'EOF'
#!/bin/bash
if [[ $* == "msg --json outputs" ]]; then
  cat "$FAKE_OUTPUTS"
elif [[ $* == "msg --json workspaces" ]]; then
  cat "$FAKE_WORKSPACES"
else
  exit 1
fi
EOF

cat >"$test_bin/collie-brightness-display" <<'EOF'
#!/bin/bash
echo 42
EOF

cat >"$test_bin/collie-wm-monitor-scaling" <<'EOF'
#!/bin/bash
echo 1.5
EOF

chmod +x "$test_bin"/*

state_lines=()
monitor_state() {
  printf '%s\n' "$1" >"$outputs_file"
  printf '%s\n' "$2" >"$workspaces_file"

  mapfile -t state_lines < <(
    FAKE_OUTPUTS="$outputs_file" FAKE_WORKSPACES="$workspaces_file" PATH="$test_bin:$PATH" \
      bash "$ROOT/bin/collie-monitor-state" 2>/dev/null
  )
}

assert_line() {
  local index="$1" expected="$2" description="$3"
  [[ ${state_lines[index]-} == "$expected" ]] ||
    fail "$description" "line $index expected: $expected"$'\n'"line $index actual:   ${state_lines[index]-<missing>}"
}

assert_line_count() {
  (( ${#state_lines[@]} == 8 )) || fail "$1" "expected 8 lines, got ${#state_lines[@]}"
}

extended_outputs='{
  "eDP-1": {"make":"BOE","model":"Panel","serial":null,"modes":[{"width":1920,"height":1080,"refresh_rate":60000,"is_preferred":true}],"current_mode":0,"logical":{"x":0,"y":0,"width":1920,"height":1080,"scale":1.5,"transform":"Normal"}},
  "DP-1": {"make":"Dell","model":"U2723QE","serial":"ABC","modes":[{"width":2560,"height":1440,"refresh_rate":144000,"is_preferred":true}],"current_mode":0,"logical":{"x":1920,"y":0,"width":2560,"height":1440,"scale":1.5,"transform":"Normal"}}
}'
extended_workspaces='[
  {"id":1,"idx":0,"name":null,"output":"eDP-1","is_urgent":false,"is_active":true,"is_focused":false,"active_window_id":null},
  {"id":2,"idx":0,"name":null,"output":"DP-1","is_urgent":false,"is_active":true,"is_focused":true,"active_window_id":null}
]'
clamshell_outputs='{
  "eDP-1": {"make":"BOE","model":"Panel","serial":null,"modes":[{"width":1920,"height":1080,"refresh_rate":60000,"is_preferred":true}],"current_mode":null,"logical":null},
  "DP-1": {"make":"Dell","model":"U2723QE","serial":"ABC","modes":[{"width":2560,"height":1440,"refresh_rate":144000,"is_preferred":true}],"current_mode":0,"logical":{"x":0,"y":0,"width":2560,"height":1440,"scale":1.5,"transform":"Normal"}}
}'
clamshell_workspaces='[
  {"id":2,"idx":0,"name":null,"output":"DP-1","is_urgent":false,"is_active":true,"is_focused":true,"active_window_id":null}
]'

monitor_state "$extended_outputs" "$extended_workspaces"
assert_line_count "monitor state answers every line while extended"
assert_line 0 42 "monitor state reports brightness"
assert_line 1 eDP-1 "monitor state names the internal monitor"
assert_line 2 DP-1 "monitor state names the external monitor"
assert_line 3 eDP-1 "monitor state reports the internal monitor enabled"
assert_line 4 DP-1 "monitor state reports the focused monitor"
assert_line 5 1.5 "monitor state reports the scale"
pass "monitor state keeps its lines aligned"

monitor_state "$clamshell_outputs" "$clamshell_workspaces"
assert_line_count "monitor state answers every line while clamshelled"
assert_line 1 eDP-1 "monitor state still names a disabled internal monitor"
assert_line 3 "" "monitor state reports the internal monitor disabled"
assert_line 4 DP-1 "monitor state reports the focused external monitor"
pass "monitor state separates a disabled internal monitor from a missing one"

displays_are() {
  jq -e --argjson expected "$1" 'map({name, enabled, focused, width, height}) == $expected' <<<"${state_lines[6]-}" >/dev/null ||
    fail "monitor state lists every display for the panel" "actual: ${state_lines[6]-<missing>}"
}

monitor_state "$extended_outputs" "$extended_workspaces"
displays_are '[{"name":"eDP-1","enabled":true,"focused":false,"width":1920,"height":1080},{"name":"DP-1","enabled":true,"focused":true,"width":2560,"height":1440}]'
monitor_state "$clamshell_outputs" "$clamshell_workspaces"
displays_are '[{"name":"eDP-1","enabled":false,"focused":false,"width":0,"height":0},{"name":"DP-1","enabled":true,"focused":true,"width":2560,"height":1440}]'
pass "monitor state lists every display with its enabled and focused state and size"

monitor_state "$clamshell_outputs" "$clamshell_workspaces"
jq -e 'map(.brightness) == [null, 42]' <<<"${state_lines[6]-}" >/dev/null ||
  fail "monitor state reads each enabled display's brightness" "actual: ${state_lines[6]-<missing>}"
pass "monitor state reads each enabled display's brightness"
