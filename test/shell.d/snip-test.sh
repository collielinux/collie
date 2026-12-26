#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

packages="$ROOT/install/collie-base.packages"

grep -qxF snip "$packages" || fail "fresh installs include Snip"
! grep -qxF tensaku "$packages" || fail "fresh installs no longer include Tensaku"
! grep -qxF satty "$packages" || fail "fresh installs no longer include Satty"
pass "fresh installs use Snip as the screenshot tool"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"

cat >"$stub_bin/snip" <<'SH'
#!/bin/bash
printf '%s\t%s\n' "${SNIP_SCREENSHOT_DIR:-}" "$*" >>"$SNIP_TEST_LOG"
SH
chmod +x "$stub_bin/snip"

capture_log="$test_tmp/capture.log"
SNIP_TEST_LOG="$capture_log" PATH="$stub_bin:$PATH" \
  "$ROOT/bin/collie-capture-screenshot"
[[ $(<"$capture_log") == $'\t--notify' ]] || fail "the default screenshot opens Snip announcing saved shots with buttons"

: >"$capture_log"
SNIP_TEST_LOG="$capture_log" COLLIE_SCREENSHOT_DIR="$test_tmp/legacy-output" PATH="$stub_bin:$PATH" \
  "$ROOT/bin/collie-capture-screenshot" windows copy
[[ $(<"$capture_log") == "$test_tmp/legacy-output"$'\t--notify windows --copy' ]] ||
  fail "the screenshot command maps the legacy directory and copy argument to Snip"

: >"$capture_log"
SNIP_TEST_LOG="$capture_log" COLLIE_SCREENSHOT_DIR="$test_tmp/legacy-output" SNIP_SCREENSHOT_DIR="$test_tmp/native-output" PATH="$stub_bin:$PATH" \
  "$ROOT/bin/collie-capture-screenshot" fullscreen save
[[ $(<"$capture_log") == "$test_tmp/native-output"$'\t--notify fullscreen --save' ]] ||
  fail "the native Snip directory wins while legacy save syntax still works"

: >"$capture_log"
SNIP_TEST_LOG="$capture_log" PATH="$stub_bin:$PATH" \
  "$ROOT/bin/collie-capture-screenshot" region slurp
[[ $(<"$capture_log") == $'\t--notify region' ]] || fail "the former default slurp argument remains a harmless compatibility no-op"

: >"$capture_log"
SNIP_TEST_LOG="$capture_log" PATH="$stub_bin:$PATH" \
  "$ROOT/bin/collie-capture-screenshot" scroll --save
[[ $(<"$capture_log") == $'\t--notify scroll --save' ]] || fail "native Snip modes and flags pass through unchanged"

pass "the Collie screenshot route delegates compatible arguments to Snip"
