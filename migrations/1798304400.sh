echo "Download Arch Linux packages from Arch's own mirrors"

# Only the file Collie wrote is replaced: one with other servers in it was
# edited by hand and stays as it is.
if [[ $(uname -m) == "x86_64" ]] &&
  grep -q '^Server = https://\(stable-\|rc-\)\?mirror\.omarchy\.org/' /etc/pacman.d/mirrorlist &&
  ! grep '^Server = ' /etc/pacman.d/mirrorlist | grep -Eqv '//[a-z-]*mirror\.omarchy\.(org|cn)/'; then
  mirrorlist=$(mktemp)
  if [[ -f /etc/collie/region && $(</etc/collie/region) == "cn" ]]; then
    cat "$COLLIE_PATH/default/regions/cn/pacman/mirrorlist-stable.prepend" "$COLLIE_PATH/default/pacman/mirrorlist-stable" >"$mirrorlist"
  else
    cat "$COLLIE_PATH/default/pacman/mirrorlist-stable" >"$mirrorlist"
  fi
  sudo cp -f /etc/pacman.d/mirrorlist /etc/pacman.d/mirrorlist.bak
  sudo cp -f "$mirrorlist" /etc/pacman.d/mirrorlist
  rm -f "$mirrorlist"
fi
