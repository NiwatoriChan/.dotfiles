#!/bin/sh
# Wrapper script to launch GParted as root.
# Grants the root user X11 display access, then runs gparted via pkexec
# with the necessary environment variables forwarded so the GUI can connect
# to the user's current Wayland/X11 session.

xhost +si:localuser:root >/dev/null 2>&1

GPARTED_BIN="$(command -v gparted || echo /run/current-system/sw/bin/gparted)"

if command -v systemd-run >/dev/null 2>&1; then
  exec systemd-run --user --collect --quiet \
    --setenv=DISPLAY="$DISPLAY" \
    --setenv=WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
    --setenv=XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    --setenv=GTK_THEME="Adwaita:dark" \
    --setenv=ADW_DEBUG_COLOR_SCHEME="prefer-dark" \
    --setenv=ADW_DISABLE_PORTAL=1 \
    pkexec env \
    DISPLAY="$DISPLAY" \
    WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
    XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
    GTK_THEME="Adwaita:dark" \
    ADW_DEBUG_COLOR_SCHEME="prefer-dark" \
    ADW_DISABLE_PORTAL=1 \
    "$GPARTED_BIN" "$@"
fi

exec pkexec env \
  DISPLAY="$DISPLAY" \
  WAYLAND_DISPLAY="$WAYLAND_DISPLAY" \
  XDG_RUNTIME_DIR="$XDG_RUNTIME_DIR" \
  GTK_THEME="Adwaita:dark" \
  ADW_DEBUG_COLOR_SCHEME="prefer-dark" \
  ADW_DISABLE_PORTAL=1 \
  "$GPARTED_BIN" "$@" </dev/null
