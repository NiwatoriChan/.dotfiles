{ lib, pkgs, ... }:

{
  # Run a lightweight local DNS server for LAN, VPN, and localhost
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = true;
    alwaysKeepRunning = true;
    settings = {
      # Never forward plain hostnames or private RFC1918 reverse lookups upstream
      domain-needed = true;
      bogus-priv = true;

      # Do not read /etc/hosts (prevents leaking NixOS's 127.0.0.2 Jeff to LAN clients)
      # or dynamic DHCP resolv files (prevents forwarding loops if router DHCP advertises Jeff)
      no-hosts = true;
      no-resolv = true;
      no-poll = true;
      resolv-file = lib.mkForce [ ];
      conf-file = lib.mkForce [ ];

      # Treat jeff.lan as strictly local (never forward any record type upstream)
      local = "/jeff.lan/";
      domain = "jeff.lan";

      # Resolve localhost and bare hostname `jeff` explicitly (also synthesizes PTR 192.168.0.10 -> jeff.lan)
      host-record = [
        "localhost,127.0.0.1,::1"
        "jeff.lan,jeff,192.168.0.10"
      ];

      # Route jeff.lan and all subdomains (*.jeff.lan) to Jeff's LAN IP
      address = [ "/jeff.lan/192.168.0.10" ];

      # Listen on loopback (IPv4 + IPv6 to match resolvconf), LAN, and OpenVPN tun0
      listen-address = [
        "127.0.0.1"
        "::1"
        "192.168.0.10"
        "10.8.0.1"
      ];
      bind-dynamic = true;
      except-interface = [ "podman*" ];

      # Forward external DNS traffic to Cloudflare / Google
      server = [
        "1.1.1.1"
        "1.0.0.1"
        "8.8.8.8"
        "8.8.4.4"
      ];

      # Larger DNS response cache (default is 150)
      cache-size = 2048;
    };
  };

  # Prevent NetworkManager from overwriting /etc/resolv.conf or feeding DHCP DNS
  # (which may point back to 192.168.0.10 and create a forwarding loop) into resolvconf
  networking.networkmanager.dns = "none";
  networking.search = [ "jeff.lan" ];

  # Ensure Podman containers (e.g. RomM) use reachable DNS servers instead of the host's 127.0.0.1
  virtualisation.containers.containersConf.settings.containers.dns_servers = [
    "192.168.0.10"
    "1.1.1.1"
  ];

  # Prevent fast restart-loop failure at boot before dynamic interfaces/IPs appear
  systemd.services.dnsmasq = {
    unitConfig.StartLimitIntervalSec = 0;
    serviceConfig.RestartSec = "2s";
  };

  # DNS diagnostics utilities (dig, nslookup)
  environment.systemPackages = with pkgs; [
    dnsutils
  ];

  # Open DNS (TCP & UDP port 53)
  networking.firewall.allowedUDPPorts = [ 53 ];
  networking.firewall.allowedTCPPorts = [ 53 ];
}
