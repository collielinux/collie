#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

test_tmp=$(mktemp -d)
trap 'rm -rf "$test_tmp"' EXIT

stub_bin="$test_tmp/bin"
mkdir -p "$stub_bin"

# The edge channel installs collie-desktop-dev. Older builds did not declare
# provides=(collie-desktop), so a query for plain collie-desktop finds nothing there.
cat >"$stub_bin/pacman" <<'STUB'
#!/bin/bash
[[ $1 == "-Q" ]] || exit 1
shift
for package in "$@"; do
  case ",${COLLIE_TEST_PACKAGES:-}," in
    *",$package,"*)
      echo "$package ${COLLIE_TEST_VERSION:-4.0.0-1}"
      exit 0
      ;;
  esac
done
echo "error: package '$1' was not found" >&2
exit 1
STUB
chmod +x "$stub_bin/pacman"

version() {
  COLLIE_TEST_PACKAGES="$1" \
    COLLIE_PATH="${2:-/usr/share/collie}" \
    PATH="$stub_bin:$PATH" \
    "$ROOT/bin/collie-version"
}

[[ $(version collie-desktop) == "4.0.0-1" ]] || fail "version reports the stable package"
pass "version reports the stable package"

[[ $(version collie-desktop-dev) == "4.0.0-1" ]] || fail "version reports the edge package"
pass "version reports the edge package"

# A checkout reports its hash instead, so packages are irrelevant there.
[[ $(version "" "$test_tmp/checkout") == "dev" ]] || fail "version reports a dev checkout"
pass "version reports a dev checkout"

if version "" >/dev/null 2>&1; then
  fail "version fails when no Collie package is installed"
fi
pass "version fails when no Collie package is installed"
