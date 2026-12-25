echo "Load the NVIDIA modules drop-in before Collie's initramfs hooks"

# collie_hooks.conf drops the kms hook when nvidia_drm is loaded early, but its
# name sorts before nvidia.conf, so it never saw the modules that file adds.
old=/etc/mkinitcpio.conf.d/nvidia.conf
new=/etc/mkinitcpio.conf.d/50-nvidia.conf

if [[ -f $old && ! -e $new ]]; then
  sudo mv "$old" "$new"
  if collie-cmd-present limine-mkinitcpio; then
    sudo limine-mkinitcpio
  fi
fi
