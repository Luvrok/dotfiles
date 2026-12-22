# Roundcube webmail for Yahoo and Gmail on jedha.
#
# The browser reaches mail.vxrnt.ru on mos-eisley; nginx stream there picks
# the name by SNI and forwards raw TLS over the xray reverse bridge to loopback
# port 8444 on jedha (loopback 8445 is the plain HTTP ACME/redirect side of the
# same bridge). TLS terminates in nginx on jedha and nginx proxies to the
# Roundcube container on the private veth 10.200.0.2:8080.
#
# The only Roundcube login is a local anchor account in Dovecot inside the
# container (127.0.0.1:1143, outside the 993/465 redirect). ident_switch turns
# the settings identities into full IMAP/SMTP accounts for Yahoo and Gmail;
# its passwords are stored encrypted in the Roundcube DB and the login filter
# accepts only the anchor user from sops.
#
# IMAP 993 and SMTP 465 from the container are redirected by nftables in its
# namespace to redsocks, which talks SOCKS5 to jedha's xray inbound
# mail-egress on 10.200.0.1:10818. xray sniffs the TLS SNI and only routes
# Yahoo and Gmail IMAP/SMTP domains to the mail-direct outbound; everything
# else from that inbound is blocked. nftables in the container drops any
# other egress, so if xray is down there is no fallback.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  roundcubeUid = 901;
  roundcubeGid = 901;
  vmailUid = 902;
  vmailGid = 902;

  maxAttachmentMb = 25;
  # services.roundcube adds 37% for base64 overhead; keep the outer proxy equal
  bodyLimit = "${toString (builtins.ceil (maxAttachmentMb * 1.37))}M";

  containerHostAddress = "10.200.0.1";
  containerLocalAddress = "10.200.0.2";
  containerHttpPort = 8080;
  smtpProxyPort = 10818;
  redsocksPort = 12345;

  nginxMailConf = pkgs.writeText "nginx-mail.conf" (
    builtins.replaceStrings [ "@BODY_LIMIT@" ] [ bodyLimit ] (builtins.readFile ./nginx-mail.conf)
  );

  identSwitchPlugin = pkgs.roundcubePlugins.roundcubePlugin {
    pname = "ident_switch";
    version = "5.0.4";
    src = pkgs.fetchFromGitHub {
      owner = "Gecka-Apps";
      repo = "roundcube-ident_switch";
      rev = "5.0.4";
      hash = "sha256-+jVi6rFbqeG807u9lkiR3nWt3vYgbTDgeFdrQCAvJ6o=";
    };
  };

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
                ip daddr != ${containerHostAddress} tcp dport { 993, 465 } redirect to :${toString redsocksPort}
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
                # output NAT redirect leaves the packet on oif eth0, so the lo
                # rule misses it; accept the local redsocks destination
                ip daddr 127.0.0.1 tcp dport ${toString redsocksPort} accept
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
            port = redsocksPort;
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

      users.groups.vmail.gid = vmailGid;
      users.users.vmail = {
        uid = vmailUid;
        group = "vmail";
        isSystemUser = true;
      };

      systemd.tmpfiles.rules = [
        "d /var/vmail 0700 vmail vmail -"
        "d /var/vmail/anchor 0700 vmail vmail -"
      ];

      # local anchor IMAP used only to log into Roundcube; the mailboxes live
      # in the ident_switch identities, not here
      services.dovecot2 = {
        enable = true;
        settings = {
          dovecot_config_version = config.services.dovecot2.package.version;
          dovecot_storage_version = config.services.dovecot2.package.version;
          protocols = {
            imap = true;
            pop3 = false;
            lmtp = false;
            submission = false;
          };
          listen = "127.0.0.1";
          ssl = "no";
          auth_allow_cleartext = true;
          mail_driver = "maildir";
          mail_path = "~/mail";
          mail_uid = "vmail";
          mail_gid = "vmail";
          "passdb passwd-file".passwd_file_path = "/var/lib/mail-anchor/users";
          "userdb passwd-file".passwd_file_path = "/var/lib/mail-anchor/users";
          "namespace inbox" = {
            inbox = true;
            separator = "/";
          };
          service = [
            {
              _section.name = "imap-login";
              "inet_listener imap" = {
                port = 1143;
              };
              "inet_listener imaps" = {
                port = 0;
              };
            }
          ];
        };
      };

      services.roundcube = {
        enable = true;
        # withPlugins builds a symlink forest; PHP realpath() resolves
        # bin/updatedb.sh and index.php back to the main roundcube package,
        # where plugins/ident_switch does not exist. Copy the plugin into the
        # main output instead so both the web app and updatedb.sh see it.
        # Elastic draws a status dot for every message; keep the unread,
        # replied and forwarded markers but hide the dot on read rows.
        # Nix store mtimes are all 1, so Roundcube's ?s=mtime cache buster
        # never changes; use content hashes so browser caches update.
        package = pkgs.roundcube.overrideAttrs (old: {
          installPhase = (old.installPhase or "") + ''
            cp -r ${identSwitchPlugin}/plugins/ident_switch $out/plugins/ident_switch
            chmod u+w $out/skins/elastic/styles/styles.min.css $out/skins/elastic/styles/styles.less
            cat >> $out/skins/elastic/styles/styles.min.css <<'EOF'

            .messagelist td.subject span.msgicon.status:not(.unread):not(.unreadchildren):not(.replied):not(.forwarded):before{visibility:hidden}
            EOF
            cat >> $out/skins/elastic/styles/styles.less <<'EOF'

            .messagelist td.subject span.msgicon.status:not(.unread):not(.unreadchildren):not(.replied):not(.forwarded):before {
                visibility: hidden;
            }
            EOF
            chmod u+w $out/program/include/rcmail_output_html.php
            substituteInPlace $out/program/include/rcmail_output_html.php \
              --replace-fail '@filemtime(RCUBE_INSTALL_PATH . $minified_file)' '@sha1_file(RCUBE_INSTALL_PATH . $minified_file)' \
              --replace-fail '@filemtime(RCUBE_INSTALL_PATH . $file)' '@sha1_file(RCUBE_INSTALL_PATH . $file)'
          '';
        });
        hostName = "mail.vxrnt.ru";
        configureNginx = true;
        maxAttachmentSize = maxAttachmentMb;
        plugins = [
          "archive"
          "zipdownload"
          "attachment_reminder"
          "newmail_notifier"
          "vcard_attachments"
          "ident_switch"
        ];
        extraConfig = ''
          $config['imap_host'] = '127.0.0.1:1143';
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
          include '/var/lib/roundcube/dovecot-anchor.php';
          $config['ident_switch.preconfig'] = [
              'yahoo.com' => [
                  'imap_host' => 'ssl://imap.mail.yahoo.com:993',
                  'smtp_host' => 'ssl://smtp.mail.yahoo.com:465',
                  'user' => 'email',
                  'readonly' => true,
              ],
              'gmail.com' => [
                  'imap_host' => 'ssl://imap.gmail.com:993',
                  'smtp_host' => 'ssl://smtp.gmail.com:465',
                  'user' => 'email',
                  'readonly' => true,
              ],
              'googlemail.com' => [
                  'imap_host' => 'ssl://imap.gmail.com:993',
                  'smtp_host' => 'ssl://smtp.gmail.com:465',
                  'user' => 'email',
                  'readonly' => true,
              ],
          ];
          $config['ident_switch.preconfig_only'] = true;
          $config['ident_switch.round_robin'] = true;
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

      # plugin tables live outside the core SQL; a fresh install needs the
      # initial schema before updatedb.sh can apply later migrations
      systemd.services.roundcube-setup.serviceConfig.ExecStartPost = [
        "${pkgs.writeShellScript "roundcube-ident-switch-setup" ''
          set -euo pipefail
          psql=${config.services.postgresql.package}/bin/psql
          if [ "$($psql -d roundcube -tAc "SELECT to_regclass('public.ident_switch')")" != "ident_switch" ]; then
            $psql -d roundcube -v ON_ERROR_STOP=1 -f ${config.services.roundcube.package}/plugins/ident_switch/SQL/postgres.initial.sql
          fi
          ${config.services.phpfpm.pools.roundcube.phpPackage}/bin/php ${config.services.roundcube.package}/bin/updatedb.sh --package=ident_switch --dir=${config.services.roundcube.package}/plugins/ident_switch/SQL
        ''}"
      ];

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
  # container dovecot reads its passwd-file as the dovecot2 group; the gid is
  # the shared NixOS id so the host-side sops template can carry this group
  users.groups.dovecot2.gid = config.ids.gids.dovecot2;

  sops.secrets.roundcube_des_key = {
    owner = "roundcube";
    group = "roundcube";
    mode = "0400";
    restartUnits = [ "container@mail.service" ];
  };
  sops.secrets.roundcube_anchor_user = {
    restartUnits = [ "container@mail.service" ];
  };
  sops.secrets.roundcube_anchor_password = {
    restartUnits = [ "container@mail.service" ];
  };

  sops.templates."dovecot-anchor-users" = {
    owner = "root";
    group = "dovecot2";
    mode = "0440";
    content = "${config.sops.placeholder.roundcube_anchor_user}:{PLAIN}${config.sops.placeholder.roundcube_anchor_password}:${toString vmailUid}:${toString vmailGid}::/var/vmail/anchor:/bin/false";
  };
  sops.templates."roundcube-anchor-login" = {
    owner = "root";
    group = "roundcube";
    mode = "0440";
    content = ''
      <?php
      $config['login_username_filter'] = '/^' . preg_quote('${config.sops.placeholder.roundcube_anchor_user}', '/') . '$/i';
    '';
  };

  # the target of the read-only bind mount must exist in the container root
  # before systemd-nspawn binds the sops file over it
  system.activationScripts.roundcubeDesKeyTarget = ''
    ${pkgs.coreutils}/bin/install -d -m 0700 -o ${toString roundcubeUid} -g ${toString roundcubeGid} \
      /var/lib/nixos-containers/mail/var/lib/roundcube
    ${pkgs.coreutils}/bin/install -m 0400 -o ${toString roundcubeUid} -g ${toString roundcubeGid} \
      /dev/null /var/lib/nixos-containers/mail/var/lib/roundcube/des_key
    ${pkgs.coreutils}/bin/install -m 0400 -o ${toString roundcubeUid} -g ${toString roundcubeGid} \
      /dev/null /var/lib/nixos-containers/mail/var/lib/roundcube/dovecot-anchor.php
    # dovecot2 must traverse this directory to read its passwd-file; keep it
    # outside the 0700 roundcube StateDirectory
    ${pkgs.coreutils}/bin/install -d -m 0750 -o root -g ${toString config.ids.gids.dovecot2} \
      /var/lib/nixos-containers/mail/var/lib/mail-anchor
    ${pkgs.coreutils}/bin/install -m 0440 -o root -g ${toString config.ids.gids.dovecot2} \
      /dev/null /var/lib/nixos-containers/mail/var/lib/mail-anchor/users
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
    bindMounts."/var/lib/mail-anchor/users" = {
      hostPath = config.sops.templates."dovecot-anchor-users".path;
      isReadOnly = true;
    };
    bindMounts."/var/lib/roundcube/dovecot-anchor.php" = {
      hostPath = config.sops.templates."roundcube-anchor-login".path;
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
