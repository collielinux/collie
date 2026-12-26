echo "Download Arch Linux ARM packages through Collie's own server"

# Only the file Collie wrote is replaced: one with other servers in it was
# edited by hand and stays as it is.
if [[ $(uname -m) == "aarch64" ]] &&
  grep -q '^Server = https://arm-\([a-z]*-\)\?mirror\.omarchy\.org/' /etc/pacman.d/mirrorlist &&
  ! grep '^Server = ' /etc/pacman.d/mirrorlist | grep -Eqv '//arm-([a-z]*-)?mirror\.omarchy\.org/'; then
  sudo cp -f /etc/pacman.d/mirrorlist /etc/pacman.d/mirrorlist.bak
  sudo cp -f "$COLLIE_PATH/default/pacman/aarch64/mirrorlist-stable" /etc/pacman.d/mirrorlist
fi
