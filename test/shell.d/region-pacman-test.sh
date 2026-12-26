#!/bin/bash

set -euo pipefail
source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
export TARGET_ROOT="$scratch/target root"
mkdir -p "$TARGET_ROOT/etc/collie"

# The platform is pinned, so no test reads the host's hardware: x86 unless a
# test says otherwise.
mkdir -p "$scratch/bin"
printf '#!/bin/bash\necho "${REGION_TEST_PLATFORM:-x86}"\n' > "$scratch/bin/collie-hw-platform"
chmod +x "$scratch/bin/collie-hw-platform"
export PATH="$scratch/bin:$PATH"
fixture_root() {
  mkdir -p "$1/install/helpers"
  cp "$ROOT/install/helpers/pacman.sh" "$1/install/helpers/"
}
export COLLIE_PATH="$scratch/root"
fixture_root "$COLLIE_PATH"
cp -a "$ROOT/default" "$COLLIE_PATH/"

apply() { "$ROOT/bin/collie-apply-pacman" "$1" "$TARGET_ROOT"; }

for channel in stable rc edge; do
  apply "$channel"
  cmp "$ROOT/default/pacman/pacman-$channel.conf" "$TARGET_ROOT/etc/pacman.conf"
  cmp "$ROOT/default/pacman/mirrorlist-$channel" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
done
pass "missing region preserves all global channel templates byte for byte"

chmod 600 "$TARGET_ROOT/etc/pacman.conf"
apply stable
[[ $(stat -c %a "$TARGET_ROOT/etc/pacman.conf") == 600 ]] || fail "refresh keeps a customized pacman.conf mode"
chmod 644 "$TARGET_ROOT/etc/pacman.conf"
pass "refresh keeps existing config file modes"

tuna='Server = https://mirrors.tuna.tsinghua.edu.cn/archlinux/$repo/os/$arch'
ustc='Server = https://mirrors.ustc.edu.cn/archlinux/$repo/os/$arch'
printf 'cn\n' > "$TARGET_ROOT/etc/collie/region"
for channel in stable rc edge; do
  apply "$channel"
  expected=$(printf '%s\n' "$tuna" "$ustc" && cat "$ROOT/default/pacman/mirrorlist-$channel")
  [[ $(<"$TARGET_ROOT/etc/pacman.d/mirrorlist") == "$expected" ]] || fail "$channel mirror order and variables"
  # The template plus one line: the China copy of [omarchy] ahead of .org.
  sed "/^\[omarchy\]\$/a Server = https://pkgs.omarchy.cn/$channel/\$arch" \
    "$ROOT/default/pacman/pacman-$channel.conf" > "$scratch/expected.conf"
  cmp "$scratch/expected.conf" "$TARGET_ROOT/etc/pacman.conf"
  { diff "$ROOT/default/pacman/pacman-$channel.conf" "$TARGET_ROOT/etc/pacman.conf" || true; } | grep -c '^>' | grep -qx 1 ||
    fail "$channel China pacman.conf adds exactly one line"
  apply "$channel"
  cmp "$TARGET_ROOT/etc/pacman.conf.bak" "$TARGET_ROOT/etc/pacman.conf"
  cmp "$TARGET_ROOT/etc/pacman.d/mirrorlist.bak" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
done
pass "China puts its Arch and [omarchy] mirrors first, keeps the global ones as fallback, and is idempotent"

cp "$TARGET_ROOT/etc/pacman.conf" "$scratch/before.conf"
cp "$TARGET_ROOT/etc/pacman.d/mirrorlist" "$scratch/before.mirrors"
for region in '' CN chn zz '../cn' '$(touch NEVER_EXECUTE)'; do
  printf '%s\n' "$region" > "$TARGET_ROOT/etc/collie/region"
  if apply stable > "$scratch/error" 2>&1; then
    fail "invalid region accepted: $region"
  fi
  cmp "$scratch/before.conf" "$TARGET_ROOT/etc/pacman.conf"
  cmp "$scratch/before.mirrors" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
done
pass "unsupported and malformed regions fail before replacing either config"

printf 'cn\n' > "$TARGET_ROOT/etc/collie/region"
fixture_root "$scratch/incomplete"
mkdir -p "$scratch/incomplete/default/regions/cn/pacman"
cp -a "$ROOT/default/pacman" "$scratch/incomplete/default/"
cp "$ROOT/default/regions/cn/pacman/collie-stable.prepend" "$scratch/incomplete/default/regions/cn/pacman/"
if COLLIE_PATH="$scratch/incomplete" apply stable > "$scratch/error" 2>&1; then
  fail "incomplete region profile accepted"
fi
rg -q 'mirrorlist-stable.prepend' "$scratch/error" || fail "incomplete profile fails on the missing fragment" "$(<"$scratch/error")"
cmp "$scratch/before.conf" "$TARGET_ROOT/etc/pacman.conf"
cmp "$scratch/before.mirrors" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
pass "missing fragment cannot leave a half-generated config"

# Refresh renders these files unprivileged and hands root plain copies; its
# privileged path is covered in the sudo-boundary sandbox, never on the host.
cp "$TARGET_ROOT/etc/pacman.conf" "$scratch/before.conf"
mkdir -p "$scratch/rendered"
"$ROOT/bin/collie-apply-pacman" --render rc "$scratch/rendered" "$TARGET_ROOT"
rg -qxF 'Server = https://pkgs.omarchy.org/rc/$arch' "$scratch/rendered/pacman.conf"
[[ $(grep -A2 -xF '[omarchy]' "$scratch/rendered/pacman.conf") == $'[omarchy]\nServer = https://pkgs.omarchy.cn/rc/$arch\nServer = https://pkgs.omarchy.org/rc/$arch' ]] ||
  fail "render puts the China [omarchy] server first"
[[ $(head -n 1 "$scratch/rendered/mirrorlist") == "$tuna" ]] ||
  fail "render puts the regional Arch mirror first"
cmp "$scratch/before.conf" "$TARGET_ROOT/etc/pacman.conf"
pass "render builds the regional channel files without touching the target"

if "$ROOT/bin/collie-apply-pacman" --render dev "$scratch/rendered" "$TARGET_ROOT" > "$scratch/error" 2>&1; then
  fail "render accepts a nonexistent dev pacman template"
fi
pass "render rejects channels without pacman templates"

# The China profile's mirrors are x86 repositories, so an ARM platform keeps its
# own channel templates in that region.
for platform in aarch64 aarch64-apple; do
  for channel in stable rc edge; do
    templates="$ROOT/default/pacman/$platform"
    if [[ -f $templates/pacman-$channel.conf ]]; then
      REGION_TEST_PLATFORM=$platform apply "$channel"
      cmp "$templates/pacman-$channel.conf" "$TARGET_ROOT/etc/pacman.conf"
      cmp "$templates/mirrorlist-$channel" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
    elif REGION_TEST_PLATFORM=$platform apply "$channel" > "$scratch/error" 2>&1; then
      fail "$platform accepted the $channel channel it has no templates for"
    fi
  done
done
pass "ARM platforms apply their own templates and keep regional x86 mirrors out"

printf 'global\n' > "$TARGET_ROOT/etc/collie/region"
apply stable
cmp "$ROOT/default/pacman/pacman-stable.conf" "$TARGET_ROOT/etc/pacman.conf"
cmp "$ROOT/default/pacman/mirrorlist-stable" "$TARGET_ROOT/etc/pacman.d/mirrorlist"
pass "users can opt out of regional repository defaults"

# The shipped China profile is repository defaults only. Language, locale, and
# input methods follow the installer's language choice, not the region.
python3 - <<'PY'
import os
from pathlib import Path

region = Path(os.environ["ROOT"]) / "default/regions/cn"
# Mirrors of the same repositories only: no new repository, so no new signing keys.
for fragment in region.glob("pacman/*.prepend"):
    for line in fragment.read_text().splitlines():
        hosts = (".omarchy.cn/",) if fragment.name.startswith("collie-") else ("mirrors.tuna.tsinghua.edu.cn/archlinux/", "mirrors.ustc.edu.cn/archlinux/")
        assert line.startswith("Server = https://") and any(host in line for host in hosts), (fragment.name, line)
PY
pass "China profile only reorders mirrors of the repositories every install already trusts"

# The installer derives the region from the chosen timezone, so every profile
# needs a mapping, and no timezone may select two regions.
python3 - <<'PY'
import os
from pathlib import Path

zoneinfo = Path("/usr/share/zoneinfo")
owners = {}
for profile in sorted((Path(os.environ["ROOT"]) / "default/regions").iterdir()):
    lines = (profile / "timezones").read_text().splitlines()
    zones = [line.strip() for line in lines if line.strip() and not line.startswith("#")]
    assert zones, f"{profile.name} maps no timezones"
    for zone in zones:
        assert zone not in owners, f"{zone} maps to {owners[zone]} and {profile.name}"
        owners[zone] = profile.name
        if zoneinfo.is_dir():
            assert (zoneinfo / zone).is_file(), f"{profile.name} lists unknown timezone {zone}"

# The installer offers tzdata's backward-compatible names too, so China
# covers every name that links to its two zones and nothing else.
# Without tzdata.zi (minimal containers) only the canonical zones can be
# checked, so completeness is enforced where the host has the link table.
china = {zone for zone, region in owners.items() if region == "cn"}
expected = {"Asia/Shanghai", "Asia/Urumqi"}
tzdata = zoneinfo / "tzdata.zi"
if tzdata.is_file():
    for line in tzdata.read_text().splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[0] == "L" and fields[1] in {"Asia/Shanghai", "Asia/Urumqi"}:
            expected.add(fields[2])
    assert china == expected, (china, expected)
else:
    assert expected <= china, (china, expected)
PY
pass "region profiles map each timezone to at most one region"

# Hong Kong, Macau and Taiwan never resolve to any region, under any of
# tzdata's names, so no profile can ever group them with another country.
python3 - <<'PY'
import os
from pathlib import Path

listed = set()
for profile in (Path(os.environ["ROOT"]) / "default/regions").iterdir():
    listed |= {line.strip() for line in (profile / "timezones").read_text().splitlines() if line.strip() and not line.startswith("#")}
never = {"Asia/Hong_Kong", "Hongkong", "Asia/Macau", "Asia/Macao", "Asia/Taipei", "ROC"}
tzdata = Path("/usr/share/zoneinfo/tzdata.zi")
if tzdata.is_file():
    for line in tzdata.read_text().splitlines():
        fields = line.split()
        if len(fields) == 3 and fields[0] == "L" and (fields[1] in never or fields[2] in never):
            never |= {fields[1], fields[2]}
assert not listed & never, sorted(listed & never)
PY
pass "Hong Kong, Macau and Taiwan belong to no region"
