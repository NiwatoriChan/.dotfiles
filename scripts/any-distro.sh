#!/usr/bin/env bash
set -euo pipefail

# Automated setup for Hyprland + Home Manager on any non-NixOS Linux distribution.
# Usage: ./scripts/any-distro.sh

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DOTFILES_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

if [ -f /etc/NIXOS ]; then
  echo "Error: This script is intended for non-NixOS Linux distributions." >&2
  echo "On NixOS, use ./nu rebuild instead." >&2
  exit 1
fi

if [ "$(id -u)" -eq 0 ]; then
  echo "Error: Do not run this script as root. Run it as your regular user (sudo will be used when needed)." >&2
  exit 1
fi

arch="$(uname -m)"
case "$arch" in
  x86_64)
    system="x86_64-linux"
    ;;
  aarch64)
    system="aarch64-linux"
    ;;
  *)
    echo "Error: Unsupported architecture: $arch" >&2
    exit 1
    ;;
esac

echo "==> Detected architecture: $system"
echo "==> Dotfiles directory: $DOTFILES_DIR"

# 1. Install Nix if not present
if ! command -v nix >/dev/null 2>&1; then
  echo "==> Nix not found. Installing Nix via Determinate Nix Installer..."
  curl --proto '=https' --tlsv1.2 -sSf -L https://install.determinate.systems/nix | sh -s -- install --no-confirm

  if [ -f /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh ]; then
    # shellcheck disable=SC1091
    . /nix/var/nix/profiles/default/etc/profile.d/nix-daemon.sh
  fi
fi

if ! command -v nix >/dev/null 2>&1; then
  echo "Error: 'nix' is still not in PATH. Open a new shell and re-run this script." >&2
  exit 1
fi

# 2. Ensure flakes and nix-command are enabled in user nix.conf
mkdir -p "$HOME/.config/nix"
NIX_CONF="$HOME/.config/nix/nix.conf"
if ! grep -q "experimental-features" "$NIX_CONF" 2>/dev/null; then
  echo "experimental-features = nix-command flakes" >> "$NIX_CONF"
fi

# 3. Apply Home Manager configuration
FLAKE_TARGET="${DOTFILES_DIR}#niwatorichan@${system}"
echo "==> Applying Home Manager configuration ($FLAKE_TARGET)..."

if command -v home-manager >/dev/null 2>&1; then
  NIX_CONFIG="accept-flake-config = true" home-manager switch --flake "$FLAKE_TARGET"
else
  NIX_CONFIG="accept-flake-config = true" nix run home-manager/master -- switch --flake "$FLAKE_TARGET"
fi

# 4. Run non-NixOS GPU driver setup if available
GPU_SETUP="$HOME/.nix-profile/bin/non-nixos-gpu-setup"
if [ -x "$GPU_SETUP" ]; then
  echo "==> Setting up non-NixOS GPU drivers (/run/opengl-driver)..."
  sudo "$GPU_SETUP"
fi

# 5. Run Quickshell setup
QUICKSHELL_SETUP="$DOTFILES_DIR/home/config/quickshell/setup.sh"
if [ -f "$QUICKSHELL_SETUP" ]; then
  echo "==> Running Quickshell setup..."
  bash "$QUICKSHELL_SETUP"
fi

# 6. Register Hyprland Wayland session for display managers (SDDM, GDM, etc.)
if [ -d /usr/share/wayland-sessions ]; then
  echo "==> Registering Hyprland Nix session in /usr/share/wayland-sessions/hyprland-nix.desktop..."
  sudo tee /usr/share/wayland-sessions/hyprland-nix.desktop >/dev/null << EOF
[Desktop Entry]
Name=Hyprland (Nix)
Comment=An intelligent dynamic tiling Wayland compositor
Exec=env QT_QPA_PLATFORM=wayland PATH=$HOME/.nix-profile/bin:/nix/var/nix/profiles/default/bin:/usr/local/bin:/usr/bin:/bin $HOME/.nix-profile/bin/start-hyprland
Type=Application
DesktopNames=Hyprland
EOF
fi

echo ""
echo "Done! You can now:"
echo "  - Select 'Hyprland (Nix)' from your display manager, or"
echo "  - Start Hyprland from a TTY by running: start-hyprland"
