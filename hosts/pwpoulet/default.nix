# PwPoulet — physical machine config
# To switch DE: change the profile import below
{ pkgs, pkgs-unstable, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../common
    ../../modules/hyprland.nix   # ← swap to change DE
    #../../modules/kde.nix
    ../../modules/gaming.nix
    ../../modules/sunshine.nix
    ../../modules/developpement.nix
    ../../modules/syncthing
    #../../modules/virtualisation/vmware.nix
    #../../modules/jovian-amd.nix
  ];

  # Bootloader kernel package choice
  boot.kernelPackages = lib.mkForce pkgs.cachyosKernels.linuxPackages-cachyos-latest;
  boot.kernelModules = [ "ntsync" ];

  # Hostname
  networking.hostName = "PwPoulet";

  environment.systemPackages = with pkgs; [
    blender
    ddcutil
    gparted
    kdePackages.partitionmanager
    pkgs-unstable.lmstudio
  ];

  # Enable I2C for external monitor brightness control (ddcutil)
  hardware.i2c.enable = true;
  users.users.niwatorichan.extraGroups = [ "i2c" ];

  # Sunshine game streaming: target main desktop screen (DP-1)
  services.sunshine.settings = {
    output_name = "DP-1";
  };
}
