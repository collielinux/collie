#!/bin/bash

set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT
export HOME="$test_tmp/home" XDG_CONFIG_HOME="$test_tmp/config" COLLIE_PATH="$ROOT"
export DICTATION_LOG="$test_tmp/calls" DICTATION_INSTALLED="hex"
mkdir -p "$test_tmp/bin" "$XDG_CONFIG_HOME/collie/defaults"
export PATH="$test_tmp/bin:$ROOT/bin:$PATH"
config="$XDG_CONFIG_HOME/collie/defaults/dictation"

cat > "$test_tmp/bin/collie-cmd-present" <<'SH'
#!/bin/bash
case "$1" in
  collie-dictation-*|collie-install-dictation-*) command -v "$1" >/dev/null ;;
  *) [[ " $DICTATION_INSTALLED " == *" $1 "* ]] ;;
esac
SH
cat > "$test_tmp/bin/collie-cmd-missing" <<'SH'
#!/bin/bash
! collie-cmd-present "$1"
SH
cat > "$test_tmp/bin/collie-launch-floating-terminal-with-presentation" <<'SH'
#!/bin/bash
printf '%s\n' "$*" > "$DICTATION_INSTALL_LOG"
SH
export DICTATION_INSTALL_LOG="$test_tmp/install"
# Like Hex: control commands exit 3 until `hex start` brings it up, and
# `stop --print` hands back the transcript instead of pasting it.
export HEX_STATE="$test_tmp/hex-state"
echo listening > "$HEX_STATE"
cat > "$test_tmp/bin/hex" <<'SH'
#!/bin/bash
[[ $1 == "status" ]] || printf 'hex %s\n' "$*" >> "$DICTATION_LOG"
if [[ $1 == "model" ]]; then
  exit "${HEX_MODEL_EXIT:-0}"
elif [[ $1 == "start" ]]; then
  echo listening > "$HEX_STATE"
elif [[ ! -e $HEX_STATE ]]; then
  exit 3
elif [[ $1 == "status" ]]; then
  printf '{"desktop":{"activity":{"state":"%s"}}}\n' "$(< "$HEX_STATE")"
elif [[ $* == "dictation start" ]]; then
  echo dictating > "$HEX_STATE"
elif [[ $* == "dictation stop --print" ]]; then
  echo listening > "$HEX_STATE"
  echo hello
fi
SH
for command in collie-pkg-add collie-clipboard-paste-text collie-notification-send hyprctl collie-restart-niri collie-restart-shell; do
  cat > "$test_tmp/bin/$command" <<'SH'
#!/bin/bash
printf '%s %s\n' "${0##*/}" "$*" >> "$DICTATION_LOG"
exit "${SETUP_EXIT:-0}"
SH
done
cat > "$test_tmp/bin/systemctl" <<'SH'
#!/bin/bash
if [[ $* == "--user is-enabled --quiet hex.service" ]]; then
  [[ ${HEX_ENABLED:-1} == 1 ]]
else
  printf '%s %s\n' "${0##*/}" "$*" >> "$DICTATION_LOG"
  exit "${SERVICE_EXIT:-0}"
fi
SH
chmod +x "$test_tmp/bin/"*

if collie-dictation start 2> "$test_tmp/error"; then
  fail "unset backend must fail even when providers are installed"
fi
[[ ! -e $DICTATION_LOG ]] || fail "recording never configures or installs a backend"
pass "dictation requires explicit configuration"
collie-default-dictation hex
[[ $(cat "$DICTATION_INSTALL_LOG") == "collie-install-dictation-hex" ]] || fail "Defaults launches backend installer"
[[ ! -e $config ]] || fail "Defaults does not select before setup succeeds"
if collie-default-dictation unknown > "$test_tmp/output" 2>&1; then fail "missing installer must fail"; fi
if collie-default-dictation '../invalid' > "$test_tmp/output" 2>&1; then fail "invalid backend must fail"; fi
pass "Defaults delegates setup without prematurely selecting a backend"


printf '%s\n' hex > "$config"
[[ $(collie-default-dictation) == "hex" ]] || fail "configured backend is readable"
: > "$DICTATION_LOG"
for action in start stop toggle; do collie dictation "$action"; done
[[ $(cat "$DICTATION_LOG") == $'hex dictation start\nhex dictation stop --print\ncollie-clipboard-paste-text hello\nhex dictation start' ]] || fail "the Hex adapter dispatches recording"
pass "the built-in adapter implements start stop and toggle"

: > "$DICTATION_LOG"
collie-dictation-hex toggle
[[ $(cat "$DICTATION_LOG") == $'hex dictation stop --print\ncollie-clipboard-paste-text hello' ]] || fail "toggling a recording Hex types its transcript"
: > "$DICTATION_LOG"
collie-dictation-hex stop || fail "stopping an idle Hex succeeds"
rm "$HEX_STATE"
collie-dictation-hex stop || fail "stopping Hex succeeds when it is not running, so switching away works"
[[ ! -e $HEX_STATE && ! -s $DICTATION_LOG ]] || fail "stopping an idle or stopped Hex sends nothing"
collie-dictation-hex start
[[ $(cat "$DICTATION_LOG") == $'hex dictation start\nhex start\nhex dictation start' ]] || fail "starting launches a stopped Hex, then records"
rm "$DICTATION_INSTALL_LOG"
: > "$DICTATION_LOG"
HEX_ENABLED=0 collie-dictation-hex start
[[ $(cat "$DICTATION_INSTALL_LOG") == "collie-install-dictation-hex" && ! -s $DICTATION_LOG ]] || fail "dictating with a Hex that was never set up opens its setup"
pass "Hex types its transcript itself, stops quietly when idle, and starts Hex to record"

cat > "$test_tmp/bin/collie-dictation-future-backend" <<'SH'
#!/bin/bash
[[ ! -e /proc/$$/fd/9 ]] || exit 90
printf '%s\n' "$1" >> "$DICTATION_LOG"
exit "${DICTATION_EXIT:-0}"
SH
chmod +x "$test_tmp/bin/collie-dictation-future-backend"
cat > "$test_tmp/bin/collie-install-dictation-future-backend" <<'SH'
#!/bin/bash
exit 0
SH
chmod +x "$test_tmp/bin/collie-install-dictation-future-backend"
collie-default-dictation future-backend
[[ $(cat "$DICTATION_INSTALL_LOG") == "collie-install-dictation-future-backend" ]] || fail "third backend installer requires no selector changes"
printf '%s\n' future-backend > "$config"
: > "$DICTATION_LOG"
for action in start stop toggle; do collie-dictation "$action"; done
[[ $(cat "$DICTATION_LOG") == $'start\nstop\ntoggle' ]] || fail "third backend requires no dispatcher changes"
result=0
DICTATION_EXIT=7 collie-dictation start || result=$?
(( result == 7 )) || fail "backend failures propagate"
rm "$test_tmp/bin/collie-dictation-future-backend"
if collie-dictation start 2> "$test_tmp/error"; then fail "missing adapter must fail"; fi
printf '%s\n' '../invalid' > "$config"
if collie-dictation start 2> "$test_tmp/error"; then fail "invalid backend must fail"; fi
pass "external adapters follow the same protocol and errors propagate"

cat > "$test_tmp/bin/collie-dictation-other" <<'SH'
#!/bin/bash
printf 'other %s\n' "$1" >> "$DICTATION_LOG"
exit "${DICTATION_EXIT:-0}"
SH
chmod +x "$test_tmp/bin/collie-dictation-other"
printf '%s\n' other > "$config"
: > "$DICTATION_LOG"
if DICTATION_EXIT=7 collie-dictation-use hex > "$test_tmp/output" 2>&1; then fail "failed stop must prevent switching"; fi
[[ $(cat "$config") == "other" ]] || fail "failed stop preserves selection"
collie-dictation-use hex
[[ $(cat "$DICTATION_LOG") == $'other stop\nother stop' ]] || fail "switch stops the previous backend"
[[ $(cat "$config") == "hex" ]] || fail "successful stop permits switching"
: > "$DICTATION_LOG"
collie-dictation-use hex
[[ ! -s $DICTATION_LOG ]] || fail "reselecting does not interrupt recording"
printf '%s\n' removed-backend > "$config"
collie-dictation-use hex
[[ $(cat "$config") == "hex" ]] || fail "a removed adapter permits recovery"
pass "switching stops recordings, preserves failed stops, and recovers unavailable providers"

# Readers may run throughout a switch, but must never observe a truncated file.
(
  for ((i = 0; i < 200; i++)); do
    selection=$(cat "$config")
    [[ $selection == "hex" || $selection == "other" ]] || exit 1
  done
) &
reader=$!
for ((i = 0; i < 20; i++)); do
  collie-dictation-use other
  collie-dictation-use hex
done
wait "$reader" || fail "concurrent readers always see a complete selection"
pass "selection updates are atomic for concurrent readers"

# Fresh users receive the backend choice through the settings package's skel.
cp "$ROOT/config/collie/defaults/dictation" "$config"
[[ $(collie-default-dictation) == "hex" ]] || fail "fresh users default to Hex"
pass "fresh users get Hex as their default backend"

cat > "$test_tmp/bin/systemctl" <<'SH'
#!/bin/bash
exit 0
SH
cat > "$test_tmp/bin/collie-pkg-drop" <<'SH'
#!/bin/bash
printf '%s\n' "$*" >> "$DICTATION_LOG"
exit "${REMOVE_EXIT:-0}"
SH
chmod +x "$test_tmp/bin/systemctl" "$test_tmp/bin/collie-pkg-drop"
collie-remove-dictation-hex
[[ ! -e $config ]] || fail "removing Hex clears selection"
if collie-default-dictation 2> "$test_tmp/error"; then fail "removal must not auto-select another backend"; fi
pass "removal clears selection without automatic fallback"

printf '%s\n' hex > "$config"
if HEX_MODEL_EXIT=1 collie-install-dictation-hex > "$test_tmp/output" 2>&1; then fail "failed Hex model download must fail"; fi
[[ $(cat "$config") == "hex" ]] || fail "failed Hex setup preserves selection"
collie-install-dictation-hex > "$test_tmp/output" 2>&1
[[ $(cat "$config") == "hex" ]] || fail "installer selects Hex"
collie-remove-dictation-hex
[[ ! -e $config ]] || fail "Hex removal clears its selection"
printf '%s\n' other > "$config"
collie-remove-dictation-hex
[[ $(cat "$config") == "other" ]] || fail "removing Hex preserves another selected backend"
pass "Hex installer selects Hex only after setup succeeds, and removal clears only its own selection"
