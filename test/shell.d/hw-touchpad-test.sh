#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

touchpad="$ROOT/bin/collie-hw-touchpad"
test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
input_class="$test_tmp/input"
mkdir -p "$stub_bin"

cat >"$stub_bin/udevadm" <<'SH'
#!/bin/bash
cat "${!#}/udev" 2>/dev/null
SH
chmod +x "$stub_bin/udevadm"

event_device() {
  mkdir -p "$input_class/$1/device"
  printf '%s\n' "$2" >"$input_class/$1/device/name"
  printf '%s\n' "$3" >"$input_class/$1/udev"
}

detected() {
  COLLIE_INPUT_CLASS_PATH="$input_class" PATH="$stub_bin:$PATH" bash "$touchpad"
}

event_device event1 "Apple MTP keyboard" "ID_INPUT_KEYBOARD=1"
event_device event2 "Apple MTP multi-touch" "ID_INPUT_TOUCHPAD=1"
[[ $(detected) == "apple-mtp-multi-touch" ]] || fail "the Apple Silicon trackpad is detected by udev" "$(detected)"
pass "the Apple Silicon trackpad is detected by udev"

rm -rf "$input_class"
event_device event5 "ELAN9008:00 04F3:2C82 Multi-Touch" "ID_INPUT_TOUCHSCREEN=1"
event_device event7 "SYNA2BA6:00 06CB:CEF5 Touchpad" "ID_INPUT_TOUCHPAD=1"
[[ $(detected) == "syna2ba6:00-06cb:cef5-touchpad" ]] || fail "a named touchpad wins over an earlier multi-touch touchscreen" "$(detected)"
pass "a named touchpad wins over an earlier multi-touch touchscreen"

rm -rf "$input_class"
event_device event9 "Acme, Inc. Precision Pad" "ID_INPUT_TOUCHPAD=1"
[[ $(detected) == "acme--inc.-precision-pad" ]] || fail "a touchpad name is normalized like the kernel device name" "$(detected)"
pass "a touchpad name is normalized"

rm -rf "$input_class"
event_device event1 "USB Keyboard" "ID_INPUT_KEYBOARD=1"
[[ -z $(detected) ]] || fail "a keyboard alone is not a touchpad" "$(detected)"
pass "a keyboard alone is not a touchpad"
