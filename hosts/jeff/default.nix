# Jeff — home server & local workstation configuration
{ config, pkgs, lib, ... }:

{
  imports = [
    ./hardware-configuration.nix
    ../common/base.nix
    ../../modules/server
    ../../modules/mangowm.nix
    ../../modules/developpement.nix
    ../../modules/sunshine.nix
    ../../modules/server/noip.nix
    ../../modules/server/lmstudio.nix
    ./storage.nix
  ];

  # Kernel (CachyOS LTS — required for nvidia legacy_580 compatibility)
  boot.kernelPackages = lib.mkForce pkgs.cachyosKernels.linuxPackages-cachyos-lts;

  # Nvidia GPU support (GTX 1070 is Pascal, pre-Turing -> use proprietary closed driver)
  services.xserver.videoDrivers = [ "nvidia" ];
  hardware.graphics.enable = true;
  hardware.nvidia = {
    modesetting.enable = true;
    powerManagement.enable = false;
    open = false; # GTX 1070 (Pascal) MUST use closed modules
    package = config.boot.kernelPackages.nvidiaPackages.legacy_580;
  };

  # Hostname
  networking.hostName = "Jeff";

  boot.kernelParams = [
    "amd_iommu=off"
    "processor.max_cstate=1"
    "idle=nomwait"
    "rcu_nocbs=0-11"
  ];

  # Ryzen 1st Gen (Zen 1) C6 idle freeze fix:
  # Hardware C6 states autonomously drop core voltage below stability threshold
  # during idle transitions (e.g. after background jobs finish).
  boot.kernelModules = [ "msr" ];

  systemd.services.zenstates-c6-disable = {
    description = "Disable AMD Ryzen C6 states to prevent idle freezes";
    wantedBy = [ "multi-user.target" ];
    after = [ "systemd-modules-load.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      ExecStart = "${pkgs.zenstates}/bin/zenstates --c6-disable";
    };
  };

  # Keep the server awake (prevent accidental sleep/suspend from desktop/UPower sessions)
  systemd.targets = {
    sleep.enable = false;
    suspend.enable = false;
    hibernate.enable = false;
    hybrid-sleep.enable = false;
  };

  # Terminal and Browser
  programs.firefox.enable = true;
  environment.systemPackages = with pkgs; [
    kitty
    zenstates
    msr-tools
  ];
}
