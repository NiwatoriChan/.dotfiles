# Sunshine game streaming service configuration
{ pkgs, ... }:

{
  services.sunshine = {
    enable = true;
    autoStart = true;
    # capSysAdmin wraps sunshine in /run/wrappers/bin/sunshine (AT_SECURE=1),
    # which prevents Qt 6 from loading libqsvgicon.so and breaks the tray icon.
    # Wayland capture (wlgrab / xdg-desktop-portal) does not need CAP_SYS_ADMIN.
    capSysAdmin = false;
    openFirewall = true;
  };

  # Sunshine requires uinput permissions to emulate input devices.
  hardware.uinput.enable = true;
  users.users.niwatorichan.extraGroups = [ "uinput" ];
}
