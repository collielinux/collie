echo "Replace Superwhisper with Hex as the dictation app"

config_home="${XDG_CONFIG_HOME:-$HOME/.config}"
data_home="${XDG_DATA_HOME:-$HOME/.local/share}"
backend_config="$config_home/collie/defaults/dictation"

if [[ -f $backend_config && $(<"$backend_config") == "superwhisper" ]]; then
  collie-pkg-add hex-bin
  # Hex downloads its speech model the first time dictation is used.
  echo hex >"$backend_config"
fi

if collie-pkg-present superwhisper-bin; then
  systemctl --user disable --now superwhisper.service 2>/dev/null || true
  collie-shell -q shell setPluginEnabled superwhisper.panel false >/dev/null || true
  collie-pkg-drop superwhisper-bin
  systemctl --user daemon-reload
fi

# The links its setup made. Copies installed another way, and the user's own
# recordings, settings and models, stay.
unlink_package_link() {
  if [[ -L $1 && $(readlink "$1") == "$2" ]]; then
    rm "$1"
  fi
}

unlink_package_link "$HOME/.local/bin/superwhisper" /usr/bin/superwhisper
unlink_package_link "$data_home/superwhisper/app/current" /opt/superwhisper
unlink_package_link "$config_home/collie/plugins/superwhisper-panel" /opt/superwhisper/assets/collie-plugin/superwhisper-panel
for agent in .agents .claude .codex .pi/agent; do
  unlink_package_link "$HOME/$agent/skills/superwhisper" /opt/superwhisper/assets/agent-skill/superwhisper
done

collie-restart-niri || true
