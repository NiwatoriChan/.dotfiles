# Homepage dashboard configuration
{ config, pkgs, ... }:

{
  services.homepage-dashboard = {
    enable = true;
    listenPort = 8082;
    allowedHosts = "localhost,127.0.0.1,[::1],192.168.0.10,10.8.0.1,jeff.lan,jeff,niwatorichan.ddns.net,localhost:8082,127.0.0.1:8082,[::1]:8082,192.168.0.10:8082,10.8.0.1:8082,jeff.lan:8082,jeff:8082";
    # Basic configuration settings
    settings = {

      title = "Server Dashboard";
      background = {
        image = "https://images.unsplash.com/photo-1579546929518-9e396f3cc809?auto=format&fit=crop&w=1920&q=80";
        opacity = 0.85;
      };
      theme = "dark";
      color = "zinc";
    };

    # Bookmark list
    bookmarks = [
      {
        Developer = [
          {
            GitHub = [
              {
                abbr = "GH";
                href = "https://github.com/";
              }
            ];
          }
        ];
      }
    ];

    # Header widgets
    widgets = [
      {
        resources = {
          cpu = true;
          memory = true;
          disk = "/";
        };
      }
      {
        datetime = {
          format = {
            date = "dddd, MMMM D";
            time = "h:mm A";
          };
        };
      }
    ];

    # Services list, grouped by categories
    services = [
      {
        "Media & Downloads" = [
          {
            Jellyfin = {
              icon = "jellyfin.png";
              href = "https://jellyfin.jeff.lan";
              description = "Media Streaming Server";
              widget = {
                type = "jellyfin";
                url = "http://127.0.0.1:8096";
              };
            };
          }
          {
            Transmission = {
              icon = "transmission.png";
              href = "https://transmission.jeff.lan";
              description = "Torrent Downloader";
              widget = {
                type = "transmission";
                url = "http://127.0.0.1:9091";
              };
            };
          }
          {
            RomM = {
              icon = "romm.png";
              href = "https://romm.jeff.lan";
              description = "Retro ROM Manager & Player";
              widget = {
                type = "romm";
                url = "http://127.0.0.1:8083";
              };
            };
          }
        ];
      }
      {
        "Development" = [
          {
            Forgejo = {
              icon = "forgejo.png";
              href = "https://forgejo.jeff.lan";
              description = "Self-Hosted Git Forge";
            };
          }
        ];
      }
      {
        "Network Services" = [
          {
            Samba = {
              icon = "samba.png";
              href = "smb://jeff.lan/private";
              description = "Samba File Share";
            };
          }
          {
            OpenVPN = {
              icon = "openvpn.png";
              description = "Virtual Private Network";
            };
          }
        ];
      }
    ];
  };

  # Open port 8082 in the firewall so the dashboard is accessible directly on the LAN
  networking.firewall.allowedTCPPorts = [ 8082 ];
}
