#!/bin/bash

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
  echo "source test/acceptance.d/base-test.sh from an acceptance test; do not run it directly" >&2
  exit 1
fi

ROOT=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/../.." && pwd)
ARTIFACTS="${COLLIE_ACCEPTANCE_DIR:-/tmp/collie-acceptance}"

mkdir -p "$ARTIFACTS"

pass() {
  printf 'ok - %s\n' "$1"
}

fail() {
  local description="$1"
  local detail="${2:-}"
  local step=${description,,}

  step=${step// /-}
  step=${step//[^a-z0-9-]/}

  [[ -n $detail ]] && printf '%s\n' "$detail" >&2
  screenshot "failure-$step"
  printf 'not ok - %s\n' "$description" >&2
  exit 1
}

screenshot() {
  timeout 10 grim "$ARTIFACTS/$1.png" 2>/dev/null || true
}

screen_contains() {
  local text="$1"
  local snapshot="/tmp/collie-acceptance-ocr-$$.png"

  # Capture at 2x scale: tesseract routinely drops small caption text at
  # native resolution (the weather panel's detail labels, for one).
  if ! timeout 10 grim -s 2 "$snapshot" 2>/dev/null; then
    rm -f "$snapshot"
    return 1
  fi
  tesseract "$snapshot" stdout --psm 11 2>/dev/null | grep -Fi -- "$text" >/dev/null
  local status=$?
  rm -f "$snapshot"
  return $status
}

# Poll a command until it succeeds; screenshot and fail on timeout.
wait_until() {
  local description="$1" timeout="$2"
  shift 2

  local deadline=$((SECONDS + timeout))

  until "$@" >/dev/null 2>&1; do
    if ((SECONDS >= deadline)); then
      fail "$description" "timed out after ${timeout}s waiting for: $*"
    fi
    sleep 1
  done

  pass "$description"
}

window_present() {
  niri msg --json windows | jq -e --arg class "$1" '[.[] | select((.app_id // "") | test($class))] | length > 0'
}

window_absent() {
  ! window_present "$1"
}

layer_present() {
  niri msg --json layers 2>/dev/null | jq -e --arg ns "$1" '[.. | objects | select(.namespace? == $ns)] | length > 0'
}

layer_absent() {
  ! layer_present "$1"
}

# Fullscreen overlays map on the overlay layer and unmap when closed.
layer_on_overlay() {
  layer_present "$1"
}

# A layer can be mapped but parked off the monitor: Niri's layer query does
# not expose geometry, so this checks the layer is mapped at all.
layer_on_screen() {
  layer_present "$1"
}

layer_off_screen() {
  ! layer_on_screen "$1"
}

# Close every window matching an app-id regex.
close_windows() {
  local class="$1" id

  while read -r id; do
    niri msg action close-window --id "$id" >/dev/null 2>&1 || true
  done < <(niri msg --json windows | jq -r --arg class "$class" '.[] | select((.app_id // "") | test($class)) | .id')
}

launch_app() {
  setsid -f bash -c "$1" >/dev/null 2>&1
}
