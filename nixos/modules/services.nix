{ config, pkgs, ... }:

{
  # PostgreSQL 14
  services.postgresql = {
    enable = true;
    package = pkgs.postgresql_14;
    enableTCPIP = true;
    authentication = pkgs.lib.mkOverride 10 ''
      local all all trust
      host all all 127.0.0.1/32 trust
      host all all ::1/128 trust
    '';
  };

  # Redis
  services.redis.servers."" = {
    enable = true;
    port = 6379;
    bind = "127.0.0.1";
  };

  # MySQL 8.4 (8.0 hit EOL 2026-04-30 and left nixpkgs; 8.4 is the successor
  # LTS. The server upgrades an existing 8.0 datadir in place on first start,
  # one way.)
  services.mysql = {
    enable = true;
    package = pkgs.mysql84;
  };

  # Nginx
  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
  };

  # Memcached
  services.memcached.enable = true;

  # Docker (optional - can use Colima from home-manager instead)
  virtualisation.docker = {
    enable = true;
    enableOnBoot = true;
  };

  # Note: Colima is installed via home-manager and works on all platforms.
  # You can choose to use Colima instead of the Docker service if preferred.

  # Tailscale VPN
  services.tailscale = {
    enable = true;
    useRoutingFeatures = "client";
  };
  # Tailnet-only ports: rex server (home-manager/modules/rex.nix), Caddy HTTPS
  networking.firewall.interfaces.tailscale0.allowedTCPPorts = [ 7297 443 ];

  # Caddy. HTTPS names use Let's Encrypt via Cloudflare DNS-01 and resolve only
  # through headscale extra_records; token in /var/lib/caddy/dns.env (not in repo).
  # Port-only sites aren't in the LAN firewall, so they're reachable on the tailnet only.
  services.caddy = {
    enable = true;
    package = pkgs.caddy.withPlugins {
      plugins = [ "github.com/caddy-dns/cloudflare@v0.2.4" ];
      hash = "sha256-dQvk6ezY6TQ1J7PjhCXnThF/SqVgPwBO8/RXzHCY+js=";
    };
    environmentFile = "/var/lib/caddy/dns.env";
    virtualHosts."nod.yingbai.me".extraConfig = ''
      tls {
        dns cloudflare {env.DNS_API_TOKEN}
        resolvers 1.1.1.1
      }
      reverse_proxy 127.0.0.1:4310
    '';
    # App launcher page
    virtualHosts.":9000".extraConfig = ''
      root * ${./dashboard}
      file_server
    '';
    # OpenClaw gateways + terminal relay
    virtualHosts.":9100".extraConfig = ''
      handle_path /vesper/* {
        reverse_proxy localhost:18789
      }
      handle_path /venny/* {
        reverse_proxy localhost:19789
      }
      handle_path /terminal/* {
        reverse_proxy localhost:9102
      }
      handle /health {
        respond "ok" 200
      }
      handle {
        respond "OpenClaw API Proxy" 200
      }
    '';
    # aios-server only binds loopback by design (--host choices are 127.0.0.1/::1)
    virtualHosts.":9200".extraConfig = ''
      reverse_proxy 127.0.0.1:9201
    '';
  };

  # SSH Server
  services.openssh = {
    enable = true;
    ports = [ 22 ];
    settings = {
      # Authentication (set PasswordAuthentication = false after adding SSH keys)
      PubkeyAuthentication = true;
      PasswordAuthentication = true;
      PermitEmptyPasswords = false;
      KbdInteractiveAuthentication = false;

      # Security
      PermitRootLogin = "no";
      StrictModes = true;
      MaxAuthTries = 3;
      MaxSessions = 10;

      # X11 Forwarding
      X11Forwarding = true;
      X11DisplayOffset = 10;

      # Session
      PrintMotd = false;
      PrintLastLog = true;
      TCPKeepAlive = true;
      ClientAliveInterval = 120;
      ClientAliveCountMax = 720;

      # Logging
      SyslogFacility = "AUTH";
      LogLevel = "INFO";
    };
    extraConfig = ''
      AcceptEnv LANG LC_*
    '';
  };
}
