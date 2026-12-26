echo "Move an untouched bar to the new layout: control center, battery %, and the date on the right"

# Only a bar that still has the old default widgets where they were moves. One
# someone rearranged stays as it is, and `collie bar defaults` gets the new one.
config_file="$HOME/.config/collie/shell.json"
if [[ -s $config_file ]] && jq -e '
  def ids: map(if type == "object" then .id else . end);
  (.bar.id // "collie.bar") == "collie.bar"
  and (.bar.layout.left | ids) == ["collie.menu", "collie.workspaces"]
  and (.bar.layout.centerBegin | ids) == ["collie.indicators"]
  and (.bar.layout.center | ids) == ["collie.clock"]
  and (.bar.layout.centerEnd | ids) == ["collie.elsewhen", "collie.weather", "collie.system-update"]
  and (.bar.layout.right | ids - ["collie.tailscale"]) == ["collie.tray", "collie.keyboard-layout", "collie.agents", "collie.bluetooth", "collie.network", "collie.audio", "collie.monitor", "collie.power"]
' "$config_file" >/dev/null 2>&1; then
  position=$(collie-bar position)
  has_tailscale=$(jq 'any(.bar.layout.right[]; (if type == "object" then .id else . end) == "collie.tailscale")' "$config_file")
  collie-bar defaults
  collie-bar position "$position"
  if [[ $has_tailscale == "true" ]]; then
    collie-bar put collie.tailscale
  fi
fi
