# PotatoMonster — physical machine config
# To switch DE: change the profile import below
{ pkgs, ... }:

{
  imports = [
    (if builtins.pathExists ./hardware-configuration.nix
     then ./hardware-configuration.nix
     else if builtins.pathExists /etc/nixos/hardware-configuration.nix
     then /etc/nixos/hardware-configuration.nix
     else {})
    ../common
    ./hardware.nix
    ../../modules/hyprland.nix
    #../../modules/kde.nix
    #../../modules/gnome.nix
    #../../modules/cinnamon.nix
    #../../modules/server
    ../../modules/gaming.nix
    ../../modules/sunshine.nix
    #../../modules/mangowm.nix   # ← swap to ../../modules/hyprland.nix to change DE
    #../../modules/plasma-bigscreen.nix
    ../../modules/virtualisation/vmware.nix
    ../../modules/virtualisation/waydroid.nix
    ../../modules/developpement.nix
    ../../modules/multimedias.nix
    ../../modules/syncthing
    ../../modules/ethernet-sharing.nix
  ];

  # Hostname
  networking.hostName = "PotatoMonster";

  environment.systemPackages = with pkgs; [
    blender
    gparted
    kdePackages.partitionmanager
  ];

  # Overlay: remove password view toggle icon from SDDM Astronaut theme (PotatoMonster only)
  nixpkgs.overlays = [
    (final: prev: {
      sddm-astronaut = prev.sddm-astronaut.overrideAttrs (old: {
        installPhase = (old.installPhase or "") + ''
          chmod -R u+w $out/share/sddm/themes/sddm-astronaut-theme
          patch -p1 -d $out/share/sddm/themes/sddm-astronaut-theme < ${./patches/sddm-astronaut-remove-view-icon.patch}
        '';
      });
    })
  ];
}
