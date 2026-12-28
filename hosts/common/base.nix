# Base system configuration — shared across all hosts (desktop and headless server)
{ pkgs, pkgs-unstable, inputs, lib, options, ... }:

{
  imports = [
    ../../modules/secrets.nix
    ../../modules/nix-settings.nix
  ];

  # Bootloader
  boot.loader.systemd-boot.enable = true;
  # Keep /boot from filling up; older generations remain reachable via the store until GC
  boot.loader.systemd-boot.configurationLimit = lib.mkDefault 20;
  boot.loader.efi.canTouchEfiVariables = true;

  # Avoid inflating small anonymous allocations with 2 MiB hugepages while keeping explicit madvise() hugepages
  boot.kernelParams = [ "transparent_hugepage=madvise" ];

  # Networking (hostname set per-host)
  networking.networkmanager.enable = true;

  # Static local host mappings for Jeff services (avoids LAN-wide DNS dependency on Jeff)
  networking.hosts = {
    "192.168.0.10" = [
      "jeff.lan"
      "jeff"
      "forgejo.jeff.lan"
      "git.jeff.lan"
      "jellyfin.jeff.lan"
      "transmission.jeff.lan"
      "romm.jeff.lan"
    ];
  };

  # Locale & Timezone
  time.timeZone = "America/Toronto";
  i18n.defaultLocale = "en_CA.UTF-8";

  # Console keymap
  console.keyMap = "ca";

  # Nix-ld for running unpatched dynamic binaries
  programs.nix-ld.enable = true;
  programs.nix-ld.libraries = with pkgs; [
    stdenv.cc.cc.lib
    zlib
    glibc
    curl
    libdecor
    wayland
    fontconfig
    freetype
  ];

  # SSH daemon configuration
  services.openssh = {
    enable = true;
    openFirewall = true;
    settings = {
      PasswordAuthentication = lib.mkDefault false;
      KbdInteractiveAuthentication = false;
      PermitRootLogin = "no";
      AllowUsers = [ "niwatorichan" ];
      MaxAuthTries = 3;
      PerSourcePenalties = "crash:3600s authfail:3600s max:86400s";
    };
  };

  # Containers
  virtualisation.podman = {
    enable = true;
    dockerCompat = true;
  };

  # User account
  users.users."niwatorichan" = {
    isNormalUser = true;
    description = "niwatorichan";
    extraGroups = [ "networkmanager" "wheel" "input" "uinput" ];
    shell = pkgs.zsh;
    packages = with pkgs; [];
  };

  # Zsh — enabled system-wide so it's a valid login shell
  programs.zsh.enable = true;

  # Dconf — required for Home Manager GTK / desktop configuration
  programs.dconf.enable = true;

  # Polkit — required for privilege escalation (pkexec setuid wrapper is opt-in since NixOS 26.11)
  security.polkit =
    {
      enable = true;
    }
    // lib.optionalAttrs (options.security.polkit ? enablePkexecWrapper) {
      enablePkexecWrapper = true;
    };

  # SSD TRIM (weekly via systemd timer)
  services.fstrim.enable = true;

  # Envfs — dynamically populate /bin and /usr/bin with PATH binaries (e.g. /usr/bin/curl, /bin/bash)
  services.envfs.enable = true;

  # Bound systemd journal and coredump disk/cache usage
  services.journald =
    if options.services.journald ? settings then
      {
        settings.Journal = {
          SystemMaxUse = "100M";
          RuntimeMaxUse = "50M";
        };
      }
    else
      {
        extraConfig = ''
          SystemMaxUse=100M
          RuntimeMaxUse=50M
        '';
      };

  systemd.coredump.settings.Coredump = {
    MaxUse = "256M";
  };

  # Core command-line utilities
  environment.systemPackages = with pkgs; [
    neovim
    wget
    git
    fastfetch
    gnumake
    curl
    jq
    bat
    ripgrep
    fd
    zip
    tree
    nnn
    gh
    htop
    btop
    net-tools

    # Antigravity 2.0 (Desktop app), IDE & CLI (via jacopone/antigravity-nix)
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-ide
    inputs.antigravity-nix.packages.${pkgs.stdenv.hostPlatform.system}.google-antigravity-cli
  ];

  # Allow unfree packages
  nixpkgs.config.allowUnfree = true;

  # Permit insecure packages pulled as build dependencies
  nixpkgs.config.permittedInsecurePackages = import ../../lib/insecure-packages.nix;

  # System state version
  system.stateVersion = "26.05";
}
