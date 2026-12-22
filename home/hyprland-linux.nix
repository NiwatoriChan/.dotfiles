# Standalone Home Manager Hyprland profile for any non-NixOS Linux distribution.
# Does not affect any NixOS host configuration.
#
# Usage on any Linux with Nix installed:
#   home-manager switch --flake ~/.dotfiles#niwatorichan
#   (or: nix run home-manager/master -- switch --flake ~/.dotfiles#niwatorichan)
#
# First-time GPU setup (OpenGL/Vulkan for Hyprland, Kitty, Quickshell, etc.):
#   Follow the `sudo ...non-nixos-gpu-setup` command printed by `home-manager switch`.
{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

let
  lucioleBase = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;
  luciolePkg =
    (pkgs.symlinkJoin {
      name = "luciole-papirus-grey-icon";
      paths = [ lucioleBase ];
      postBuild = ''
        # Replace Luciole's bundled default icon with Papirus's gray folder icon
        rm -f "$out/share/icons/hicolor/scalable/apps/dev.noctalia.luciole.svg"
        mkdir -p "$out/share/icons/hicolor/scalable/apps"
        sed 's/width="64" height="64"/width="64" height="64" viewBox="0 0 64 64"/' \
          "${pkgs.papirus-icon-theme}/share/icons/Papirus-Dark/64x64/places/folder-grey.svg" \
          > "$out/share/icons/hicolor/scalable/apps/dev.noctalia.luciole.svg"

        for size in 16x16 22x22 24x24 32x32 48x48 64x64 96x96 128x128; do
          src="${pkgs.papirus-icon-theme}/share/icons/Papirus-Dark/$size/places/folder-grey.svg"
          if [ -e "$src" ]; then
            mkdir -p "$out/share/icons/hicolor/$size/apps"
            ln -s "$src" "$out/share/icons/hicolor/$size/apps/dev.noctalia.luciole.svg"
          fi
        done

        # Point bundled desktop entries to Papirus's folder-grey icon
        for desktop in dev.noctalia.luciole.desktop dev.noctalia.luciole-chooser.desktop; do
          if [ -e "$out/share/applications/$desktop" ]; then
            rm -f "$out/share/applications/$desktop"
            sed 's/^Icon=.*/Icon=folder-grey/' "${lucioleBase}/share/applications/$desktop" \
              > "$out/share/applications/$desktop"
          fi
        done
      '';
    })
    // {
      inherit (lucioleBase) meta passthru;
    };

  thunarWithPlugins = pkgs.thunar.override {
    thunarPlugins = with pkgs; [
      thunar-archive-plugin
      thunar-volman
      thunar-media-tags-plugin
    ];
  };

  dotfilesDir = "${config.home.homeDirectory}/.dotfiles";
in
{
  imports = [
    ./common
    ./common/waybar.nix
    ./common/quickshell.nix
    inputs.luciole.homeModules.default
  ];

  # --- Generic (non-NixOS) Linux integration ---
  targets.genericLinux = {
    enable = true;
    # Automatically integrates host GPU drivers via /run/opengl-driver (run the
    # `sudo ...non-nixos-gpu-setup` command printed after activation).
    # For proprietary NVIDIA drivers, also set:
    #   gpu.nvidia = { enable = true; version = "..."; sha256 = "sha256-..."; };
    gpu.enable = true;
  };

  xdg.enable = true;
  fonts.fontconfig.enable = true;

  # Override the NixOS-specific `update` alias for standalone Home Manager
  programs.zsh.shellAliases.update = lib.mkForce "home-manager switch --flake ${dotfilesDir}#niwatorichan";

  # --- Hyprland compositor & portals ---
  wayland.windowManager.hyprland = {
    enable = true;
    # hyprland.lua already updates dbus/systemd env and restarts portals on startup.
    # Keeping systemd.enable = false prevents Home Manager from generating a conflicting
    # hyprland.lua while still installing Hyprland, xwayland, portals, and .luarc.json.
    systemd.enable = false;
    configType = "lua";
  };

  programs.luciole = {
    enable = true;
    package = luciolePkg;
  };

  xdg.portal = {
    enable = true;
    extraPortals = [
      pkgs.xdg-desktop-portal-gtk
      luciolePkg
    ];
    config.hyprland = {
      default = [
        "hyprland"
        "gtk"
      ];
      "org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };
  };

  # --- Quickshell & Waybar ---
  programs.quickshell.enable = true;

  programs.waybar.custom = {
    modules-left = [ "hyprland/workspaces" ];
    extraSettings = {
      "hyprland/workspaces" = {
        format = "{name}";
        on-scroll-up = "hyprctl dispatch workspace e+1";
        on-scroll-down = "hyprctl dispatch workspace e-1";
      };
    };
  };

  # --- Session variables & theming ---
  home.sessionVariables = {
    FILEMANAGER = "thunar";
    QT_QPA_PLATFORM = "wayland;xcb";
  };

  qt = {
    enable = true;
    platformTheme.name = "qtct";
  };

  gtk = {
    enable = true;
    theme = {
      name = "Breeze-Dark";
      package = pkgs.kdePackages.breeze-gtk;
    };
    iconTheme = {
      name = "Papirus-Dark";
      package = pkgs.papirus-icon-theme.override { color = "grey"; };
    };
    gtk3.extraConfig = {
      gtk-application-prefer-dark-theme = 1;
      gtk-decoration-layout = ":";
    };
    gtk4.extraConfig = {
      gtk-application-prefer-dark-theme = 1;
      gtk-decoration-layout = ":";
    };
  };

  dconf.settings = {
    "org/gnome/desktop/wm/preferences" = {
      button-layout = ":";
    };
  };

  home.pointerCursor = {
    enable = true;
    gtk.enable = true;
    package = pkgs.kdePackages.breeze;
    name = "breeze_cursors";
    size = 24;
  };

  # --- Config & script symlinks (matching NixOS Hyprland + Wayland setup) ---
  home.file = {
    ".config/hypr/hyprland.lua".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/hypr/hyprland.lua";
    ".config/hypr/hypridle.conf".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/hypr/hypridle.conf";
    ".config/luciole/config.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/luciole/config.toml";
    ".config/luciole/colors.toml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/luciole/colors.toml";

    ".config/qt5ct/colors/darker.conf".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/qt5ct/colors/darker.conf";
    ".config/qt5ct/qt5ct.conf".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/qt5ct/qt5ct.conf";
    ".config/qt6ct/colors/darker.conf".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/qt6ct/colors/darker.conf";
    ".config/qt6ct/qt6ct.conf".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/qt6ct/qt6ct.conf";

    ".config/waybar/scripts/wlsunset.sh".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/waybar/scripts/wlsunset.sh";
    ".config/waybar/scripts/power-menu.sh".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/waybar/scripts/power-menu.sh";

    ".local/bin/gnome-disks-admin".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/scripts/gnome-disks-admin.sh";
    ".local/bin/gparted-admin".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/scripts/gparted-admin.sh";
    ".local/bin/wallpaper-picker".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/scripts/wallpaper-picker.sh";
    ".local/bin/thunar-open-terminal".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/scripts/thunar-open-terminal.sh";
    ".local/bin/exo-open".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/scripts/exo-open.sh";

    ".config/Thunar/uca.xml".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/Thunar/uca.xml";
    ".config/Thunar/accels.scm".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfilesDir}/home/config/Thunar/accels.scm";
  };

  # --- Fuzzel application launcher ---
  programs.fuzzel = {
    enable = true;
    settings = {
      main = {
        font = "Inter Variable:size=12";
        terminal = "kitty";
        prompt = "  run: ";
        icon-theme = "Papirus-Dark";
        width = 50;
        lines = 10;
        horizontal-pad = 20;
        vertical-pad = 20;
        inner-pad = 12;
      };
      colors = {
        background = "121212CC";
        text = "E0E0E0FF";
        prompt = "FFFFFFFF";
        input = "FFFFFFFF";
        match = "00FFFFFF";
        selection = "FFFFFF1A";
        selection-text = "FFFFFFFF";
        selection-match = "00FFFFFF";
        border = "FFFFFF20";
      };
      border = {
        width = 2;
        radius = 12;
      };
    };
  };

  # --- Hyprland PolicyKit Authentication Agent ---
  systemd.user.services.hyprpolkitagent = {
    Unit = {
      Description = "Hyprland PolicyKit Authentication Agent";
      PartOf = [ "graphical-session.target" ];
      After = [ "graphical-session.target" ];
      ConditionEnvironment = "WAYLAND_DISPLAY";
    };
    Service = {
      Type = "simple";
      ExecStart = "${pkgs.hyprpolkitagent}/libexec/hyprpolkitagent";
      Restart = "on-failure";
      RestartSec = 1;
      TimeoutStopSec = 5;
    };
    Install = {
      WantedBy = [ "graphical-session.target" ];
    };
  };

  # --- Thunar preferences ---
  xfconf.settings = {
    thunar = {
      "last-view" = "ThunarIconView";
      "misc-show-hidden" = true;
      "misc-single-click-select" = false;
      "misc-remember-geometry" = true;
      "misc-volume-management" = true;
    };
  };

  # --- Packages (Wayland/Hyprland tools, terminal, file manager, fonts) ---
  home.packages = with pkgs; [
    # Hyprland utilities
    hypridle
    jq

    # Core desktop & Wayland utilities
    kitty
    thunarWithPlugins
    alsa-utils
    brightnessctl
    grim
    slurp
    wl-clipboard
    cliphist
    swaybg
    networkmanagerapplet
    blueman
    awww
    kdePackages.gwenview
    wlsunset
    pavucontrol
    pwvucontrol
    playerctl
    xarchiver
    unzip
    p7zip
    libnotify
    xrandr

    # Qt theming tools
    libsForQt5.qt5ct
    kdePackages.qt6ct

    # Fonts
    inter
    noto-fonts
    noto-fonts-cjk-sans
    noto-fonts-color-emoji
    cantarell-fonts
    dejavu_fonts
    liberation_ttf
    font-awesome
    nerd-fonts.symbols-only
    nerd-fonts.hack
  ];
}
