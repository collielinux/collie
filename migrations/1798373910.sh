echo "Check network connectivity against Collie's own server"

as_root() {
  if (( EUID == 0 )); then
    "$@"
  else
    sudo "$@"
  fi
}

# collie-settings ships the drop-in; a running NetworkManager only reads it on
# reload. A failed reload fails the migration so it stays pending.
if systemctl is-active --quiet NetworkManager; then
  as_root nmcli general reload conf
fi
