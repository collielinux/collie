#!/bin/bash

set -euo pipefail

source "$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)/base-test.sh"

if ! command -v magick >/dev/null || ! command -v rsvg-convert >/dev/null; then
  pass "app icon styles # SKIP needs ImageMagick and rsvg-convert"
  exit 0
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
export COLLIE_PATH=$ROOT XDG_CACHE_HOME=$work/cache

svg() {
  printf '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 100 100">%s</svg>' "$2" >"$work/$1.svg"
}
svg square '<rect width="100" height="100" fill="#0000ff"/>'
svg round '<circle cx="50" cy="50" r="48" fill="#0000ff"/>'
svg white '<circle cx="50" cy="50" r="48" fill="#ffffff"/>'
svg purple '<rect width="100" height="100" fill="#6b77f7"/><circle cx="50" cy="50" r="25" fill="#ffffff"/>'
echo "not an image" >"$work/broken.png"

declare -A styled
draw() {
  local source out
  styled=()
  while IFS=$'\t' read -r source out; do
    styled[${source##*/}]=$out
  done < <(bash "$ROOT/bin/collie-icons" render "$1" '#ff0000' "$work"/{square,round,white,purple}.svg "$work/broken.png")
}
# Red, green, blue and alpha from 0 to 9 at a point of the 256 pixel icon.
at() {
  magick "${styled[$1]}" -format "%[fx:round(9*p{$2}.r)]%[fx:round(9*p{$2}.g)]%[fx:round(9*p{$2}.b)]%[fx:round(9*p{$2}.a)]" info:
}

draw default
[[ $(at square.svg 128,40) == "0099" ]] || fail "an icon that fills its square becomes the tile" "$(at square.svg 128,40)"
[[ $(at square.svg 14,14) == ???[01] ]] || fail "its corners are rounded off" "$(at square.svg 14,14)"
[[ $(at round.svg 128,30) == "9999" && $(at round.svg 128,128) == "0099" ]] || fail "a round logo goes on a light tile" "$(at round.svg 128,30)"
[[ $(at white.svg 128,30) == [0-3][0-3][0-4]9 && $(at white.svg 128,128) == "9999" ]] || fail "a white logo goes on a dark tile" "$(at white.svg 128,30)"
[[ -z ${styled[broken.png]:-} ]] || fail "an icon that cannot be drawn is left as it is"
pass "app icons are drawn in one shape"

draw dark
[[ $(at round.svg 128,30) == [0-2][0-2][0-2]9 && $(at round.svg 128,128) == 00[89]9 ]] || fail "dark turns the tile and keeps the logo's color" "$(at round.svg 128,30) $(at round.svg 128,128)"
draw glass
[[ $(at round.svg 128,40) == 999[1-3] && $(at round.svg 128,128) == 999[789] ]] || fail "glass is white, see-through around the logo" "$(at round.svg 128,40) $(at round.svg 128,128)"
[[ $(at purple.svg 128,128) == 999[789] && $(at purple.svg 128,40) == 999[1-4] ]] || fail "a white logo on a colored tile stays the bright part" "$(at purple.svg 128,40) $(at purple.svg 128,128)"
draw tinted
[[ $(at round.svg 128,128) == [89][01][01]9 ]] || fail "tinted draws the logo in the accent" "$(at round.svg 128,128)"
pass "dark, glass and tinted icons follow the picked style"

[[ -z $(find "$work/cache" -name 'work.*') ]] || fail "drawing leaves no temporary files"
pass "drawing icons cleans up after itself"
