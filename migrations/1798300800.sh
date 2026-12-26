echo "Show your wallpaper and theme colors on the login screen"

# The package that ships the directory rule also creates it; this covers an
# update whose tmpfiles hook ran before the rule was there.
if [[ ! -d /var/lib/collie/login ]]; then
  sudo systemd-tmpfiles --create /etc/tmpfiles.d/collie-login.conf
fi

collie-theme-set-login
