#!/bin/bash

set -euo pipefail

source "$(dirname "${BASH_SOURCE[0]}")/base-test.sh"

export NIRI_SOCKET=test

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

stub_dir="$tmpdir/bin"
home_dir="$tmpdir/home"
toggles_dir="$home_dir/.local/state/collie/toggles/wm"
mkdir -p "$stub_dir" "$home_dir"

for command in niri collie-notification-send; do
  printf '#!/bin/bash\nprintf "%%s\\n" "%s $*" >>"%s/commands.log"\n' "$command" "$tmpdir" >"$stub_dir/$command"
done
chmod +x "$stub_dir"/*

run() {
  HOME="$home_dir" XDG_STATE_HOME="$home_dir/.local/state" COLLIE_PATH="$ROOT" PATH="$stub_dir:$ROOT/bin:$PATH" "$@"
}

[[ $(run collie-wm-corners) == "theme" ]] || fail "corners start out following the theme"
pass "corners start out following the theme"

run collie-wm-corners rounded
[[ $(run collie-wm-corners) == "rounded" ]] || fail "rounded corners are reported"
cmp -s "$ROOT/default/niri/toggles/corners-rounded.kdl" "$toggles_dir/corners-rounded.kdl" || fail "rounded corners are saved as a Niri toggle"
grep -qx 'niri msg action load-config-file' "$tmpdir/commands.log" || fail "new corners reload Niri"
pass "rounded corners override the theme"

run collie-wm-corners sharp
[[ $(run collie-wm-corners) == "sharp" ]] || fail "sharp corners are reported"
[[ ! -e $toggles_dir/corners-rounded.kdl ]] || fail "sharp corners replace rounded ones"
pass "sharp corners replace rounded ones"

run collie-wm-corners theme
[[ $(run collie-wm-corners) == "theme" ]] || fail "theme corners are reported"
[[ ! -e $toggles_dir/corners-sharp.kdl ]] || fail "theme corners drop the override"
pass "theme corners drop the override"

if run collie-wm-corners square 2>/dev/null; then
  fail "unknown corners are refused"
fi
pass "unknown corners are refused"

state_home="$tmpdir/state"
HOME="$home_dir" XDG_STATE_HOME="$state_home" COLLIE_PATH="$ROOT" PATH="$stub_dir:$ROOT/bin:$PATH" collie-wm-corners sharp
[[ -f $state_home/collie/toggles/wm/corners-sharp.kdl ]] || fail "corners follow XDG_STATE_HOME"
[[ $(HOME="$home_dir" XDG_STATE_HOME="$state_home" PATH="$ROOT/bin:$PATH" collie-wm-corners) == "sharp" ]] || fail "corners are read from XDG_STATE_HOME"
pass "corners follow XDG_STATE_HOME"

grep -q 'geometry-corner-radius 10' "$ROOT/default/niri/toggles/corners-rounded.kdl" || fail "rounded corners set a 10px radius"
grep -q 'geometry-corner-radius 0' "$ROOT/default/niri/toggles/corners-sharp.kdl" || fail "sharp corners set a 0px radius"
pass "corner toggles carry their Niri window rules"

run collie-wm-corners rounded
chmod a-w "$toggles_dir"
if run collie-wm-corners sharp 2>/dev/null; then
  chmod u+w "$toggles_dir"
  fail "a failed save is reported"
fi
chmod u+w "$toggles_dir"
[[ $(run collie-wm-corners) == "rounded" ]] || fail "a failed save keeps the corners already chosen"
pass "a failed save keeps the corners already chosen"
run collie-wm-corners theme
