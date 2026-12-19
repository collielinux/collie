#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

require_command jq
require_command python3

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

# The renderer names the detector counts as software since #16343.
ROOT="$ROOT" TEST_TMP="$test_tmp" python3 -I - <<'PY' || fail "the detector classifies renderers as software"
import importlib.util, importlib.machinery, os

path = os.environ["ROOT"] + "/bin/collie-hw-software-rendering"
loader = importlib.machinery.SourceFileLoader("hw_software_rendering", path)
spec = importlib.util.spec_from_loader(loader.name, loader)
detector = importlib.util.module_from_spec(spec)
loader.exec_module(detector)

for name in ("llvmpipe (LLVM 21.1.0, 128 bits)", "softpipe", "Software Rasterizer", "LLVMPIPE"):
    assert detector.is_software(name), name
for name in ("Apple M2 (G14G B1)", "AMD Radeon 780M (radeonsi, gfx1103_r1, LLVM 21.1.0, DRM 3.64)", "Mesa Intel(R) Graphics (LNL)"):
    assert not detector.is_software(name), name
PY
pass "the detector classifies renderers as software"

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"
cat >"$stub_bin/collie-hw-software-rendering" <<'SH'
#!/bin/bash
printf '%s\n' "${FAKE_RENDERER:-llvmpipe (LLVM 21.1.0, 128 bits)}"
exit "${FAKE_STATUS:-0}"
SH
cat >"$stub_bin/collie-restart-niri" <<'SH'
#!/bin/bash
printf 'restart\n' >>"$FAKE_LOG"
SH
cat >"$stub_bin/collie-notification-wait" <<'SH'
#!/bin/bash
exit 0
SH
cat >"$stub_bin/collie-notification-send" <<'SH'
#!/bin/bash
printf 'notify %s\n' "$*" >>"$FAKE_LOG"
SH
cat >"$stub_bin/logger" <<'SH'
#!/bin/bash
printf 'logger %s\n' "$*" >>"$FAKE_LOG"
SH
chmod +x "$stub_bin/"*

run_render() {
  local home="$1"; shift
  HOME="$home" XDG_STATE_HOME="$home/.local/state" XDG_RUNTIME_DIR="$test_tmp/run" COLLIE_PATH="$ROOT" \
    FAKE_LOG="$test_tmp/log" PATH="$stub_bin:$ROOT/bin:$PATH" "$ROOT/bin/collie-wm-software-rendering"
}

home="$test_tmp/home"
mkdir -p "$home/.local/state/collie/toggles/wm" "$test_tmp/run"
: >"$test_tmp/log"
run_render "$home"
[[ -e $test_tmp/run/collie-software-rendering ]] || fail "a CPU session is marked"
[[ -f $home/.local/state/collie/niri/software-rendering.kdl ]] || fail "a CPU session gets the lighter look"
cmp -s "$ROOT/default/niri/toggles/no-animations.kdl" "$home/.local/state/collie/niri/software-rendering.kdl" ||
  fail "the lighter look disables animations, blur and shadows"
grep -qx 'restart' "$test_tmp/log" || fail "a CPU session reloads Niri"
grep -q '^notify ' "$test_tmp/log" || fail "a CPU session shows the notice once"
pass "a session rendering on the CPU turns off animations, blur and shadows"

rm -f "$test_tmp/run/collie-software-rendering" "$test_tmp/log"
touch "$home/.local/state/collie/toggles/animations-without-gpu"
run_render "$home"
[[ ! -e $home/.local/state/collie/niri/software-rendering.kdl ]] || fail "animations turned on in Appearance stay on in a CPU session"
pass "animations turned on in Appearance stay on in a CPU session"

rm -f "$test_tmp/run/collie-software-rendering" "$test_tmp/log"
rm -f "$home/.local/state/collie/toggles/animations-without-gpu"
FAKE_RENDERER="AMD Radeon 780M" FAKE_STATUS=1 run_render "$home"
[[ ! -e $home/.local/state/collie/niri/software-rendering.kdl ]] || fail "a GPU session keeps animations"
pass "a GPU session keeps animations"
