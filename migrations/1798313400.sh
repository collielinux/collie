echo "Stop using Omarchy's package repository"

# Collie builds or gets from Arch everything it installs. A channel used to be
# told by the [omarchy] server's address, so a pacman.conf that does not name
# its channel gets the line first.
if grep -q '^\[omarchy\]' /etc/pacman.conf && grep -q '^\[collie\]' /etc/pacman.conf; then
  sudo cp -f /etc/pacman.conf /etc/pacman.conf.bak
  if ! grep -q '^# Collie channel: ' /etc/pacman.conf; then
    channel=$(sed -nE 's#^Server = https://pkgs\.omarchy\.org/(stable|rc|edge)/.*#\1#p' /etc/pacman.conf | head -n 1)
    sudo sed -i "1i # Collie channel: ${channel:-stable}" /etc/pacman.conf
  fi
  sudo sed -i '/^\[omarchy\]/,/^$/d' /etc/pacman.conf
  sudo rm -f /var/lib/pacman/sync/omarchy.db /var/lib/pacman/sync/omarchy.db.sig /var/lib/pacman/sync/omarchy.files
fi

# collie-keyring replaces the omarchy-keyring package in the next package
# update: an older collie-desktop still depends on it here.
if sudo pacman-key --list-keys 40DFB630FF42BCFFB047046CF0134EE680CAC571 &>/dev/null; then
  sudo pacman-key --delete 40DFB630FF42BCFFB047046CF0134EE680CAC571
fi
