#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
home="$test_tmp/home"
mkdir -p "$stub_bin" "$home/.config/niri"

cat >"$stub_bin/collie-i18n" <<'SH'
#!/bin/bash
echo "Keybindings"
SH
export test_tmp
cat >"$stub_bin/collie-menu-select" <<'SH'
#!/bin/bash
cat >"$test_tmp/records"
[[ -n ${MENU_SELECT:-} ]] && printf '%s\n' "$MENU_SELECT"
SH
cat >"$stub_bin/niri" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >>"$test_tmp/niri.log"
SH
chmod +x "$stub_bin/"*

cat >"$home/.config/niri/bindings.kdl" <<'KDL'
binds {
    Super+E hotkey-overlay-title="Launch editor" { spawn-sh "echo editor >> $ACTION_LOG"; }
    Super+3 hotkey-overlay-title="Switch to workspace 3" { focus-workspace 3; }
}
KDL

run_menu() {
  local select="$1"
  shift
  HOME="$home" XDG_STATE_HOME="$home/.local/state" COLLIE_PATH="$ROOT" PATH="$stub_bin:$ROOT/bin:$PATH" \
    ACTION_LOG="$test_tmp/actions.log" MENU_SELECT="$select" "$ROOT/bin/collie-menu-keybindings" "$@"
}

printed=$(run_menu "" --print)
grep -Fq 'Super + E → Launch editor' <<<"$printed" || fail "print lists a user binding" "$printed"
grep -Fq 'Super + 3 → Switch to workspace 3' <<<"$printed" || fail "print lists a native action binding" "$printed"
pass "keybindings print lists Niri binds with their descriptions"

printf 'E Edit\n' >"$test_tmp/key-names"
platform_root_copy "$ROOT/bin/collie-menu-keybindings" "$stub_bin/collie-menu-keybindings" "$test_tmp"
printed=$(HOME="$home" XDG_STATE_HOME="$home/.local/state" COLLIE_PATH="$ROOT" "$stub_bin/collie-menu-keybindings" --print)
grep -Fxq 'Super + Edit → Launch editor' <<<"$printed" || fail "print names a key the way the platform's keyboard prints it" "$printed"
pass "keybindings print uses the platform's key names"

run_menu 'Super + E → Launch editor'
[[ $(<"$test_tmp/actions.log") == "editor" ]] || fail "selecting a spawn-sh binding runs its command"
pass "selecting a spawn-sh binding runs its command"

: >"$test_tmp/niri.log"
run_menu 'Super + 3 → Switch to workspace 3'
grep -qx 'msg action focus-workspace 3' "$test_tmp/niri.log" || fail "selecting a native binding sends the Niri action" "$(<"$test_tmp/niri.log")"
pass "selecting a native binding sends the Niri action"

collie_rows=$(run_menu "" --rows collie)
niri_rows=$(run_menu "" --rows niri)
grep -Fxq $'Launch editor\tSuper + E' <<<"$collie_rows" || fail "Collie's Learn rows list what starts a command" "$collie_rows"
grep -Fxq $'Switch to workspace 3\tSuper + 3' <<<"$niri_rows" || fail "Niri's Learn rows list compositor actions" "$niri_rows"
! grep -Fq 'Launch editor' <<<"$niri_rows" || fail "Niri's Learn rows leave commands to Collie's"
grep -Fxq $'Close window\tSuper + W / Super + Q' <<<"$niri_rows" || fail "keys that do the same thing share a Learn row" "$niri_rows"
pass "Learn splits the bindings between Collie and Niri"
