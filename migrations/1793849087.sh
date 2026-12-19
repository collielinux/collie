echo "Move Collie's desktop configuration from Hyprland to Niri"

# Write ~/.config/niri/config.kdl and the generated fragments. Niri cannot
# expand $COLLIE_PATH inside an include, so this has to run on the machine.
collie-wm-config >/dev/null 2>&1 || true

# Seed the personal Niri config files for anyone who does not have them yet.
# Existing files are left alone; ~/.config/hypr is left untouched as well.
for file in bindings input looknfeel monitors autostart environment; do
  user_config="$HOME/.config/niri/$file.kdl"
  if [[ ! -e $user_config && -f $COLLIE_PATH/config/niri/$file.kdl ]]; then
    mkdir -p "$HOME/.config/niri"
    cp "$COLLIE_PATH/config/niri/$file.kdl" "$user_config" || true
  fi
done

# Carry over the permanent toggles that still have a Niri equivalent.
old_toggles="$HOME/.local/state/collie/toggles/hypr"
new_toggles="$HOME/.local/state/collie/toggles/wm"
if [[ -d $old_toggles ]]; then
  mkdir -p "$new_toggles"
  for toggle in no-animations corners-rounded corners-sharp window-no-gaps window-glassy bar-glassy window-opaque; do
    if [[ -f $old_toggles/$toggle.lua && -f $COLLIE_PATH/default/niri/toggles/$toggle.kdl ]]; then
      cp "$COLLIE_PATH/default/niri/toggles/$toggle.kdl" "$new_toggles/$toggle.kdl" || true
    fi
  done
  for marker in touchpad-disabled-name touchscreen-disabled-name internal-monitor-disable; do
    [[ -f $old_toggles/$marker ]] && cp "$old_toggles/$marker" "$new_toggles/$marker" || true
  done
  rm -rf "$old_toggles"
fi

# Workspace layouts and monitor workspace blocks belonged to Hyprland's model.
rm -rf "$HOME/.local/state/collie/workspace-layouts"
rm -f "$HOME/.local/state/collie/monitors/workspaces" "$HOME/.local/state/collie/monitors/workspaces-merged"

# Regenerate the fragments now that the toggle state has moved.
collie-wm-config >/dev/null 2>&1 || true
