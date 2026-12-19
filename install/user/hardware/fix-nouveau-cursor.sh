# Disable hardware cursors when the nouveau driver is in use.
#
# The nouveau DRM driver does not display the hardware cursor plane on many
# older NVIDIA GPUs, leaving the mouse pointer invisible under Niri.
# Skip the fix when the proprietary driver was configured: supported GPUs can
# still use nouveau during installation before switching drivers on reboot.
nvidia_config="${COLLIE_NVIDIA_MODPROBE_CONFIG:-/etc/modprobe.d/nvidia.conf}"

if [[ ! -f $nvidia_config ]] &&
  collie-cmd-present lspci &&
  LC_ALL=C lspci -k | grep -qi 'Kernel driver in use: nouveau'; then
  environment="$HOME/.config/niri/environment.kdl"

  if [[ -f $environment ]] && ! grep -q 'WLR_NO_HARDWARE_CURSORS' "$environment"; then
    echo "Detected nouveau driver. Forcing software cursors so the mouse pointer stays visible."

    cat >>"$environment" <<'EOF'

// nouveau does not display the hardware cursor plane on many older NVIDIA GPUs,
// leaving the pointer invisible on the physical display. Render it in software.
environment {
    WLR_NO_HARDWARE_CURSORS "1"
}
EOF
  fi
fi
