echo "Move Collie's package repository to cpkgs.embie.tech"

# Only the server's address changes: the channel, the repository order and any
# administrator options stay as they are.
if grep -Fq 'https://tsuchi.axolotl-alkaid.ts.net/collie/' /etc/pacman.conf; then
  sudo sed -i 's|https://tsuchi\.axolotl-alkaid\.ts\.net/collie/|https://cpkgs.embie.tech/collie/|' /etc/pacman.conf
fi
