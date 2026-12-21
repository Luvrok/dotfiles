# Roundcube webmail for Yahoo Mail on jedha.
#
# The browser reaches mail.vxrnt.ru on mos-eisley; nginx stream there picks
# the name by SNI and forwards raw TLS over the xray reverse bridge to loopback
# port 8444 on jedha (loopback 8445 is the plain HTTP ACME/redirect side of the
# same bridge). TLS terminates in nginx on jedha and nginx proxies to the
# Roundcube container on the private veth 10.200.0.2:8080.
#
# IMAP 993 and SMTP 465 from the container are redirected by nftables in its
# namespace to redsocks, which talks SOCKS5 to jedha's xray inbound
# mail-egress on 10.200.0.1:10818. xray sniffs the TLS SNI and only routes
# imap.mail.yahoo.com and smtp.mail.yahoo.com to the mail-direct outbound;
# everything else from that inbound is blocked. nftables in the container
# drops any other egress, so if xray is down there is no fallback.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  roundcubeUid = 901;
  roundcubeGid = 901;

  maxAttachmentMb = 25;
  # services.roundcube adds 37% for base64 overhead; keep the outer proxy equal
  bodyLimit = "${toString (builtins.ceil (maxAttachmentMb * 1.37))}M";

  containerHostAddress = "10.200.0.1";
  containerLocalAddress = "10.200.0.2";
  containerHttpPort = 8080;
  smtpProxyPort = 10818;

  nginxMailConf = pkgs.writeText "nginx-mail.conf" (
    builtins.replaceStrings [ "@BODY_LIMIT@" ] [ bodyLimit ] (builtins.readFile ./nginx-mail.conf)
  );

  containerConfig =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      system.stateVersion = "26.05";
      time.timeZone = "Europe/Moscow";

      networking = {
        hostName = "mail";
        useDHCP = false;
        useHostResolvConf = false;
        enableIPv6 = false;
        firewall.enable = false;
        nftables = {
          enable = true;
          ruleset = ''
            table ip rc_nat {
              chain output {
                type nat hook output priority -100; policy accept;
                ip daddr != ${containerHostAddress} tcp dport { 993, 465 } redirect to :12345
              }
            }

            table inet rc_guard {
              chain input {
                type filter hook input priority 0; policy drop;
                iifname "lo" accept
                ct state established,related accept
                ip saddr ${containerHostAddress} tcp dport ${toString containerHttpPort} accept
              }

              chain output {
                type filter hook output priority 0; policy drop;
                oifname "lo" accept
                ct state established,related accept
                ip daddr ${containerHostAddress} tcp sport ${toString containerHttpPort} accept
                ip daddr ${containerHostAddress} udp dport 53 accept
                ip daddr ${containerHostAddress} tcp dport 53 accept
                ip daddr ${containerHostAddress} tcp dport ${toString smtpProxyPort} accept
              }
            }
          '';
        };
      };

      # resolved is copied with the host's /etc/resolv.conf (127.0.0.53); it
      # asks host dnsmasq on the veth, which forwards to jedha's dnscrypt.
      services.resolved = {
        enable = true;
        settings.Resolve = {
          DNS = [ containerHostAddress ];
          DNSOverTLS = false;
          Domains = [ "~." ];
          DNSSEC = false;
          LLMNR = false;
          FallbackDNS = [ ];
          StaleRetentionSec = "1d";
        };
      };

      # redirects port 993/465 (nftables nat above) to this local SOCKS5 bridge
      services.redsocks = {
        enable = true;
        redsocks = [
          {
            ip = "127.0.0.1";
            port = 12345;
            proxy = "${containerHostAddress}:${toString smtpProxyPort}";
            type = "socks5";
            redirectCondition = false;
          }
        ];
      };

      users.groups.roundcube.gid = roundcubeGid;
      users.users.roundcube = {
        uid = roundcubeUid;
        group = "roundcube";
        isSystemUser = true;
      };

      services.roundcube = {
        enable = true;
        hostName = "mail.vxrnt.ru";
        configureNginx = true;
        maxAttachmentSize = maxAttachmentMb;
        plugins = [
          "archive"
          "zipdownload"
          "attachment_reminder"
          "newmail_notifier"
          "vcard_attachments"
        ];
        extraConfig = ''
          $config['imap_host'] = 'ssl://imap.mail.yahoo.com:993';
          $config['imap_conn_options'] = [
              'ssl' => [
                  'verify_peer' => true,
                  'verify_peer_name' => true,
              ],
          ];
          $config['smtp_host'] = 'ssl://smtp.mail.yahoo.com:465';
          $config['smtp_user'] = '%u';
          $config['smtp_pass'] = '%p';
          $config['smtp_conn_options'] = [
              'ssl' => [
                  'verify_peer' => true,
                  'verify_peer_name' => true,
              ],
          ];
          # the browser talks HTTPS to jedha's nginx, which proxies HTTP to
          # this container; use_https makes the session cookie Secure and
          # builds https URLs without conflicting with force_https
          $config['use_https'] = true;
          $config['force_https'] = false;
          $config['session_samesite'] = 'Lax';
          $config['session_lifetime'] = 60;
          $config['trusted_host_patterns'] = ['mail.vxrnt.ru'];
          $config['display_product_info'] = 0;
          $config['skin'] = 'elastic';
        '';
      };

      # the module's vhost is TLS/ACME by default; inside the namespace it
      # only serves plain HTTP on the veth for jedha's host nginx
      services.nginx = {
        appendHttpConfig = ''
          set_real_ip_from ${containerHostAddress};
          real_ip_header X-Real-IP;
        '';
        virtualHosts."mail.vxrnt.ru" = {
          enableACME = lib.mkForce false;
          forceSSL = lib.mkForce false;
          listen = [
            {
              addr = containerLocalAddress;
              port = containerHttpPort;
              ssl = false;
            }
          ];
        };
      };

      services.phpfpm.pools.roundcube = {
        phpOptions.memory_limit = "256M";
        settings = {
          "pm.max_children" = 4;
          "pm.start_servers" = 1;
          "pm.min_spare_servers" = 1;
          "pm.max_spare_servers" = 2;
          "pm.max_requests" = 500;
        };
      };

      # keep the setup unit active after it succeeds so the daily backup's
      # Requires= does not rerun the schema update script every day
      systemd.services.roundcube-setup.serviceConfig.RemainAfterExit = true;

      # restic on jedha is not set up; keep a daily logical dump with rotation
      systemd.services.roundcube-backup = {
        description = "Dump the Roundcube database";
        requires = [
          "postgresql.target"
          "roundcube-setup.service"
        ];
        after = [
          "postgresql.target"
          "roundcube-setup.service"
        ];
        serviceConfig = {
          Type = "oneshot";
          User = "roundcube";
          Group = "roundcube";
          StateDirectory = "roundcube-backups";
          StateDirectoryMode = "0700";
          UMask = "0077";
        };
        script = ''
          set -euo pipefail
          dir=/var/lib/roundcube-backups
          stamp=$(${pkgs.coreutils}/bin/date +%Y%m%d-%H%M%S)
          tmp="$dir/.roundcube-$stamp.dump.tmp"
          trap '${pkgs.coreutils}/bin/rm -f "$tmp"' EXIT
          ${config.services.postgresql.package}/bin/pg_dump --no-owner --format=custom \
            --file="$tmp" roundcube
          ${pkgs.coreutils}/bin/mv "$tmp" "$dir/roundcube-$stamp.dump"
          ${pkgs.findutils}/bin/find "$dir" -maxdepth 1 -type f -name 'roundcube-*.dump' -mtime +13 -delete
        '';
      };
      systemd.timers.roundcube-backup = {
        description = "Daily Roundcube database dump";
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnCalendar = "daily";
          Persistent = true;
          RandomizedDelaySec = "30min";
        };
      };
    };
in
{
  boot.enableContainers = true;

  # host side of the container secret: the same uid/gid as the container's
  # roundcube user so the 0400 sops file is readable after the bind mount
  users.groups.roundcube.gid = roundcubeGid;
  users.users.roundcube = {
    uid = roundcubeUid;
    group = "roundcube";
    isSystemUser = true;
  };

  sops.secrets.roundcube_des_key = {
    owner = "roundcube";
    group = "roundcube";
    mode = "0400";
    restartUnits = [ "container@mail.service" ];
  };

  # the target of the read-only bind mount must exist in the container root
  # before systemd-nspawn binds the sops file over it
  system.activationScripts.roundcubeDesKeyTarget = ''
    ${pkgs.coreutils}/bin/install -d -m 0700 -o ${toString roundcubeUid} -g ${toString roundcubeGid} \
      /var/lib/nixos-containers/mail/var/lib/roundcube
    ${pkgs.coreutils}/bin/install -m 0400 -o ${toString roundcubeUid} -g ${toString roundcubeGid} \
      /dev/null /var/lib/nixos-containers/mail/var/lib/roundcube/des_key
  '';

  containers.mail = {
    autoStart = true;
    privateNetwork = true;
    hostAddress = containerHostAddress;
    localAddress = containerLocalAddress;
    additionalCapabilities = [ "CAP_NET_ADMIN" ];
    bindMounts."/var/lib/roundcube/des_key" = {
      hostPath = config.sops.secrets.roundcube_des_key.path;
      isReadOnly = true;
    };
    config = containerConfig;
  };

  # memory and CPU for the whole container (PostgreSQL, php-fpm, nginx, redsocks)
  systemd.services."container@mail" = {
    wants = [ "sops-install-secrets.service" ];
    after = [ "sops-install-secrets.service" ];
    # networkd owns the veth addresses now; keep the generated postStart
    # idempotent so `ip addr add` does not fail with EEXIST after it runs
    postStart = lib.mkForce ''
      ${pkgs.iproute2}/bin/ip link set dev ve-mail up
      ${pkgs.iproute2}/bin/ip -4 addr show dev ve-mail \
        | ${pkgs.gnugrep}/bin/grep -q 'inet ${containerHostAddress}/32' \
        || ${pkgs.iproute2}/bin/ip addr add ${containerHostAddress}/32 dev ve-mail
      ${pkgs.iproute2}/bin/ip route show dev ve-mail \
        | ${pkgs.gnugrep}/bin/grep -q '${containerLocalAddress}' \
        || ${pkgs.iproute2}/bin/ip route add ${containerLocalAddress}/32 dev ve-mail
    '';
    serviceConfig = {
      MemoryMax = "1024M";
      MemoryHigh = "768M";
      CPUQuota = "150%";
    };
  };

  # systemd-networkd's default 80-container-ve.network matches ve-* and adds a
  # random address, DHCP server and masquerade. Own the veth addresses in a
  # dedicated unit instead: networkd assigns only 10.200.0.1 and the route to
  # the container, so its reconfigurations do not drop the host address.
  systemd.network.networks."10-ve-mail" = {
    matchConfig.Name = "ve-mail";
    linkConfig.RequiredForOnline = false;
    addresses = [
      {
        Address = "${containerHostAddress}/32";
      }
    ];
    routes = [
      {
        Destination = "${containerLocalAddress}/32";
        Scope = "link";
      }
    ];
    networkConfig = {
      DHCP = "no";
      DHCPServer = false;
      LinkLocalAddressing = "no";
      IPMasquerade = "no";
      IPv6AcceptRA = false;
      IPv6SendRA = false;
      LLDP = false;
      EmitLLDP = false;
    };
  };

  # dnsmasq only for the container veth: forwards to jedha's dnscrypt over
  # DoH, strips AAAA so the container stays IPv4-only
  services.dnsmasq = {
    enable = true;
    resolveLocalQueries = false;
    settings = {
      port = 53;
      listen-address = [ containerHostAddress ];
      bind-dynamic = true;
      no-resolv = true;
      no-hosts = true;
      filter-AAAA = true;
      server = [ "127.0.0.1#5053" ];
    };
  };
  systemd.services.dnsmasq = {
    wants = [ "dnscrypt-proxy.service" ];
    after = [ "dnscrypt-proxy.service" ];
  };

  # only the veth may reach container DNS and the xray mail-egress SOCKS port
  networking.firewall.interfaces."ve-mail" = {
    allowedTCPPorts = [
      53
      smtpProxyPort
    ];
    allowedUDPPorts = [ 53 ];
  };

  # public TLS is terminated on jedha; mos-eisley forwards raw TLS on 8444
  # and plain HTTP (ACME + redirect) on 8445 through the xray reverse bridge
  security.acme = {
    acceptTerms = true;
    defaults.email = "an0ni442@yandex.ru";
    certs."mail.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
  };

  services.nginx = {
    enable = true;
    recommendedTlsSettings = true;
    recommendedGzipSettings = true;
    appendHttpConfig = ''
      include ${nginxMailConf};
    '';
  };

  systemd.services.nginx = {
    wants = [
      "acme-mail.vxrnt.ru.service"
      "container@mail.service"
    ];
    after = [
      "acme-mail.vxrnt.ru.service"
      "container@mail.service"
    ];
    before = [ "acme-order-renew-mail.vxrnt.ru.service" ];
  };
}
