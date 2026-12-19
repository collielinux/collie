#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

stub_dir="$tmpdir/bin"
home_dir="$tmpdir/home"
log_file="$tmpdir/commands.log"
mkdir -p "$stub_dir" "$home_dir"

cat >"$stub_dir/niri" <<'SH'
#!/bin/bash
printf 'niri %s\n' "$*" >>"$COMMAND_LOG"
exit 0
SH
cat >"$stub_dir/collie-osd" <<'SH'
#!/bin/bash
printf 'osd %s\n' "$*" >>"$COMMAND_LOG"
SH
chmod +x "$stub_dir/"*

stub_device() {
  local kind=$1 name=$2
  cat >"$stub_dir/collie-hw-$kind" <<EOF
#!/bin/bash
printf '%s\n' '$name'
EOF
  chmod +x "$stub_dir/collie-hw-$kind"
}

run_toggle() {
  HOME="$home_dir" XDG_STATE_HOME="$home_dir/.local/state" COLLIE_PATH="$ROOT" COMMAND_LOG="$log_file" \
    PATH="$stub_dir:$ROOT/bin:$PATH" "$ROOT/bin/collie-toggle-input-device" "$@"
}

state_dir="$home_dir/.local/state/collie/toggles/wm"
name_file="$state_dir/touchpad-disabled-name"
fragment="$state_dir/input-touchpad-off.kdl"

stub_device touchpad 'elan-touchpad'
: >"$log_file"
run_toggle touchpad off
[[ $(<"$name_file") == "elan-touchpad" ]] || fail "touchpad disable stores the device name"
[[ -f $fragment ]] || fail "touchpad disable writes the input fragment"
grep -q 'touchpad' "$fragment" && grep -q 'off' "$fragment" || fail "touchpad disable fragment turns the touchpad off"
grep -qx 'niri msg action load-config-file' "$log_file" || fail "touchpad disable reloads Niri"
pass "touchpad disable persists the device and writes the Niri fragment"

: >"$log_file"
run_toggle touchpad on
[[ ! -e $name_file ]] || fail "touchpad enable clears the persisted device name"
[[ ! -e $fragment ]] || fail "touchpad enable removes the input fragment"
pass "touchpad enable clears persisted disable state"

run_toggle touchpad
[[ -f $name_file ]] || fail "default toggle action disables an enabled touchpad"
run_toggle touchpad
[[ ! -e $name_file ]] || fail "default toggle action enables a disabled touchpad"
pass "default toggle action flips the persisted state"

stub_device touchscreen 'wacom-hid-52eb-finger'
ts_name_file="$state_dir/touchscreen-disabled-name"
ts_fragment="$state_dir/input-touchscreen-off.kdl"
run_toggle touchscreen off
[[ $(<"$ts_name_file") == "wacom-hid-52eb-finger" ]] || fail "touchscreen disable stores the device name"
[[ -f $ts_fragment ]] || fail "touchscreen disable writes the input fragment"
run_toggle touchscreen on
[[ ! -e $ts_name_file && ! -e $ts_fragment ]] || fail "touchscreen enable clears state"
pass "touchscreen routes through the same persisted-name state"

stub_device touchpad $'evil\nname'
rm -f "$name_file"
set +e
run_toggle touchpad off >/dev/null 2>&1
status=$?
set -e
(( status != 0 )) || fail "disable rejects a device name with a newline"
[[ ! -e $name_file ]] || fail "a rejected device name is not persisted"
pass "disable rejects control characters in a device name"

stub_device touchpad ''
set +e
run_toggle touchpad off >/dev/null 2>&1
status=$?
set -e
(( status != 0 )) || fail "disable errors when no device is found"
[[ ! -e $name_file ]] || fail "no state is written when no device is found"
pass "disable errors when no device is found"
