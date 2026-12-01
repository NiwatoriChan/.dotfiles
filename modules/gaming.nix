# Gaming system profile — Steam, Gamescope, Lutris, and Heroic
{ pkgs, ... }:

{
  environment.systemPackages = with pkgs; [
    lutris
    heroic
    mangohud
  ];

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
  };

  # Recompia multiplayer (TCP/UDP 47600) and mDNS/DNS-SD discovery (UDP 5353)
  networking.firewall = {
    allowedTCPPorts = [ 47600 ];
    allowedUDPPorts = [ 47600 5353 ];
  };

  programs.gamescope = {
    enable = true;
    capSysNice = false;
  };

  # Feral Interactive GameMode daemon & wrapper
  programs.gamemode =
    let
      gamemodeStart = pkgs.writeShellScript "gamemode-start" ''
        ${pkgs.libnotify}/bin/notify-send 'GameMode' 'GameMode activated' -i input-gaming
        if [ -x /run/current-system/sw/bin/hyprctl ]; then
          XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
            /run/current-system/sw/bin/hyprctl --instance 0 eval 'hl.config({ decoration = { blur = { enabled = false, passes = 0, new_optimizations = false } } }); hl.exec_scheduled_prop_refresh_immediately()' >/dev/null 2>&1 || true
        fi
      '';
      gamemodeEnd = pkgs.writeShellScript "gamemode-end" ''
        ${pkgs.libnotify}/bin/notify-send 'GameMode' 'GameMode deactivated' -i input-gaming
        if [ -x /run/current-system/sw/bin/hyprctl ]; then
          XDG_RUNTIME_DIR="''${XDG_RUNTIME_DIR:-/run/user/$(id -u)}" \
            /run/current-system/sw/bin/hyprctl --instance 0 reload config-only >/dev/null 2>&1 || true
        fi
      '';
    in
    {
      enable = true;
      enableRenice = true;
      settings = {
        general = {
          softrealtime = "auto";
          renice = 10;
        };
        gpu = {
          apply_gpu_optimisations = "accept-responsibility";
          gpu_device = 0;
          amd_performance_level = "high";
        };
        custom = {
          start = "${gamemodeStart}";
          end = "${gamemodeEnd}";
        };
      };
    };

  services.input-remapper = {
    enable = true;
    # Optional: enable udev rules for specific devices like controllers
    enableUdevRules = true;
  };

  # Udev rules for gaming controllers (PlayStation DS4/DualSense, Xbox, Nintendo, etc.)
  services.udev.packages = [ pkgs.game-devices-udev-rules ];

  # Allow input-remapper GUI to run helper via pkexec without password prompt
  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if ((action.id === "inputremapper" ||
           (action.id === "org.freedesktop.policykit.exec" &&
            action.lookup("program") &&
            action.lookup("program").indexOf("input-remapper-control") !== -1)) &&
          subject.isInGroup("wheel")) {
        return polkit.Result.YES;
      }
    });
  '';

  # Allow user niwatorichan to set CPU scaling governor without password prompt (for Quickshell)
  security.sudo.extraRules = [
    {
      users = [ "niwatorichan" ];
      commands = [
        {
          command = "/run/current-system/sw/bin/tee /sys/devices/system/cpu/cpu*/cpufreq/scaling_governor";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];
}
