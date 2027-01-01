# Gaming system profile — Steam, Gamescope, Lutris, and Heroic
{ pkgs, ... }:

let
  calibrateLic3 = pkgs.writeShellScript "calibrate-lic3" ''
    dev="$1"
    evdev="${pkgs.linuxConsoleTools}/bin/evdev-joystick"
    "$evdev" --evdev="$dev" --axis=0 --minimum=3000 --maximum=60000
    "$evdev" --evdev="$dev" --axis=1 --minimum=3000 --maximum=62000
    "$evdev" --evdev="$dev" --axis=3 --minimum=500 --maximum=58500
    "$evdev" --evdev="$dev" --axis=4 --minimum=4000 --maximum=62000
  '';
in
{
  environment.systemPackages = with pkgs; [
    lutris
    heroic
    mangohud
  ];

  programs.steam = {
    enable = true;
    remotePlay.openFirewall = true;
    extest.enable = true;
  };

  # Recompia multiplayer (TCP/UDP 47600) and mDNS/DNS-SD discovery (UDP 5353)
  networking.firewall = {
    allowedTCPPorts = [ 47600 ];
    allowedUDPPorts = [ 47600 5353 ];
  };

  # Extra dynamic libraries for unpatched game launchers/recomps (e.g. TotK Recomp)
  programs.nix-ld.libraries = with pkgs; [
    libdecor
  ];

  # SDL2/SDL3 mapping for PowerA Switch 2 controller over Bluetooth ("Lic3 Pro Controller"),
  # overriding SDL3's wrong auto-generated fallback mapping
  environment.sessionVariables.SDL_GAMECONTROLLERCONFIG =
    "0500b0124c6963332050726f20436f00,Lic3 Pro Controller,a:b0,b:b1,back:b8,dpdown:h0.4,dpleft:h0.8,dpright:h0.2,dpup:h0.1,guide:b12,leftshoulder:b4,leftstick:b10,lefttrigger:b6,leftx:a0,lefty:a1,misc1:b13,rightshoulder:b5,rightstick:b11,righttrigger:b7,rightx:a2,righty:a3,start:b9,x:b2,y:b3,platform:Linux,";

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

  # Calibrate Lic3 Pro Controller (PowerA Switch 2 Wireless) stick ranges globally
  services.udev.extraRules = ''
    ACTION=="add", SUBSYSTEM=="input", KERNEL=="event*", ATTRS{name}=="Lic3 Pro Controller", RUN+="${calibrateLic3} /dev/input/%k"
  '';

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
