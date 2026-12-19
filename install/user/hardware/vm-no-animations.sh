# A VM usually renders on the CPU, where animations and transparency cost
# every frame, so start it without them and with opaque windows.
# collie-toggle-animations and Appearance > Windows > Window Opacity bring them
# back. This runs before any Niri session exists, so place the flags
# directly rather than through the commands, which reload Niri.
if collie-hw-vm; then
  echo "Detected a virtual machine. Turning off animations and transparency."
  mkdir -p "$HOME/.local/state/collie/toggles/wm"
  cp "$COLLIE_PATH/default/niri/toggles/no-animations.kdl" "$HOME/.local/state/collie/toggles/wm/"
  cp "$COLLIE_PATH/default/niri/toggles/window-opaque.kdl" "$HOME/.local/state/collie/toggles/wm/"
  collie-wm-config >/dev/null 2>&1 || true
fi
