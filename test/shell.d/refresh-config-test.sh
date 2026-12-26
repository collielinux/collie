#!/bin/bash

source "$(dirname "${BASH_SOURCE[0]}")/base-test.sh"

tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT

home="$tmpdir/home"
collie_path="$tmpdir/collie"

mkdir -p "$home/.config/niri" "$collie_path/config/niri"

cat >"$collie_path/config/niri/bindings.kdl" <<'EOF'
// refreshed from COLLIE_PATH
EOF

cat >"$home/.config/niri/bindings.kdl" <<'EOF'
// existing user config
EOF

HOME="$home" COLLIE_PATH="$collie_path" "$ROOT/bin/collie-refresh-config" niri/bindings.kdl >/dev/null

cmp -s "$collie_path/config/niri/bindings.kdl" "$home/.config/niri/bindings.kdl" ||
  fail "refresh-config copies from COLLIE_PATH/config"

backup=$(find "$home/.config/niri" -name 'bindings.kdl.bak.*' -print -quit)
[[ -n $backup ]] || fail "refresh-config backs up replaced user config"
grep -Fq -- '// existing user config' "$backup" ||
  fail "refresh-config backup contains previous user config"

pass "refresh-config copies from COLLIE_PATH/config and backs up existing files"

if HOME="$home" COLLIE_PATH="$collie_path" "$ROOT/bin/collie-refresh-config" hypr/missing.lua >"$tmpdir/out" 2>"$tmpdir/err"; then
  fail "refresh-config rejects configs missing from COLLIE_PATH/config"
fi

grep -Fq 'Not a shipped user config: hypr/missing.lua' "$tmpdir/err" ||
  fail "refresh-config reports missing shipped config"

pass "refresh-config validates against COLLIE_PATH/config"
