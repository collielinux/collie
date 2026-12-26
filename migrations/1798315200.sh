echo "Build the lazy shim for the Outcast CLI"

# The settings package ships the declaration. Until it has, stay pending so the
# shim is built once it arrives.
if ! collie-mise-default-tools list | grep -qxF "npm:@outcasts/cli"; then
  echo "Waiting for the collie-settings package that declares the Outcast CLI" >&2
  exit 1
fi

# A user who removed the preinstalls skips Collie's declarations, so there is
# nothing to build for them.
if collie-mise-default-tools declares "npm:@outcasts/cli"; then
  mise reshim --system
fi
