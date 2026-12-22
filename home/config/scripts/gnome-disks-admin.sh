#!/bin/sh
# Wrapper script to launch GNOME Disk Utility (gnome-disks).
# Runs as the current user so udisks2 handles privilege escalation via polkit
# only when needed.

exec env \
  GTK_THEME="Adwaita:dark" \
  ADW_DEBUG_COLOR_SCHEME="prefer-dark" \
  ADW_DISABLE_PORTAL=1 \
  gnome-disks "$@"
