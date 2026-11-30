# Hyprland desktop profile — combines system-level and user-level settings
{ config, pkgs, inputs, ... }:

let
  lucioleBase = inputs.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;
  luciolePkg = (pkgs.symlinkJoin {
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
  }) // {
    inherit (lucioleBase) meta passthru;
  };
in
{
  imports = [
    ./wayland-common.nix
    inputs.luciole.nixosModules.default
  ];

  # --- System-Level (NixOS) Configuration ---

  # Hyprland compositor (customized package to remove UWSM desktop entry from SDDM)
  programs.hyprland = {
    enable = true;
    withUWSM = false;
    package = (pkgs.symlinkJoin {
      name = "hyprland-no-uwsm";
      paths = [ pkgs.hyprland ];
      postBuild = ''
        rm -f $out/share/wayland-sessions/hyprland-uwsm.desktop
      '';
    }) // {
      version = pkgs.hyprland.version;
      override = {}: null;
      providedSessions = [ "hyprland" ];
      passthru = {
        providedSessions = [ "hyprland" ];
      };
      meta = pkgs.hyprland.meta // {
        mainProgram = "Hyprland";
        outputsToInstall = [ "out" ];
      };
    };
  };

  # Luciole file manager (Hyprland-only) and default FileChooser portal backend
  programs.luciole = {
    enable = true;
    package = luciolePkg;
  };

  nix.settings = {
    extra-substituters = [ "https://noctalia.cachix.org" ];
    extra-trusted-public-keys = [
      "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
    ];
  };

  xdg.portal = {
    extraPortals = [
      luciolePkg
    ];
    config.hyprland = {
      default = [ "hyprland" "gtk" ];
      "org.freedesktop.impl.portal.FileChooser" = [ "luciole" "gtk" ];
    };
  };

  # Hyprland-specific packages
  environment.systemPackages = with pkgs; [
    config.programs.hyprland.package
    hypridle
    jq  # For advanced monitor screenshot tools in binds
  ];

  # --- User-Level (Home Manager) Configuration ---
  home-manager.users.niwatorichan = { config, ... }: {
    # Hyprland Lua configuration symlink
    home.file.".config/hypr/hyprland.lua".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home/config/hypr/hyprland.lua";
    home.file.".config/hypr/hypridle.conf".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home/config/hypr/hypridle.conf";

    # Luciole configuration and Kitty-matched neutral dark palette
    home.file.".config/luciole/config.toml".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home/config/luciole/config.toml";
    home.file.".config/luciole/colors.toml".source = config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/.dotfiles/home/config/luciole/colors.toml";

    # Waybar Status Bar — Hyprland workspace module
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
  };
}
