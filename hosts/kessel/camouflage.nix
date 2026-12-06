{ config, ... }:

let
  inherit (import ./camouflage-domain.nix) domain;

  # the vhost itself is in sops, because its server_name is the sni and
  # this file is public. nginx reads it as root, on start and on reload
  site = config.sops.secrets.nginx_conf.path;
in
{
  services.nginx = {
    enable = true;
    recommendedTlsSettings = true;
    recommendedGzipSettings = true;
    recommendedOptimisation = true;
    serverTokens = false;

    appendHttpConfig = ''
      include ${site};
    '';

    # 443 is shared the same way as on mos-eisley: the REALITY SNI goes to
    # xray, everything else goes to the local TLS vhost. sending an unknown
    # SNI to xray makes REALITY close the handshake, which is a fingerprint
    # for an active prober; nginx at least answers as a normal TLS server.
    streamConfig = ''
      map $ssl_preread_server_name $upstream {
          ${domain}   xray;
          default     web;
      }

      upstream web  { server 127.0.0.1:8443; }
      upstream xray { server 127.0.0.1:10443; }

      server {
          listen 0.0.0.0:443;
          listen [::]:443;
          ssl_preread on;
          proxy_pass $upstream;
      }
    '';
  };

  # the site is the reality target, so it has to look like an ordinary host:
  # a trusted certificate, h2 and a real page. http-01 needs only port 80,
  # which the vhost answers under /.well-known/acme-challenge/
  security.acme = {
    acceptTerms = true;
    # letsencrypt only uses this for expiry mail, but it does link this
    # domain to the others issued with the same account: replace it if that
    # matters
    defaults.email = "an0ni442@yandex.ru";

    certs.camouflage = {
      inherit domain;
      group = "nginx";
      webroot = "/var/lib/acme/acme-challenge";
      reloadServices = [ "nginx.service" ];
    };
  };

  sops.secrets.nginx_conf = {
    # the nginx master runs as user nginx, not root: it is the one that
    # parses this file on start and on reload
    owner = "nginx";
    mode = "0400";
    restartUnits = [ "nginx.service" ];
  };

  # the page carries no secrets, only the domain does, so a generic landing
  # that can be moved to another name unchanged
  systemd.tmpfiles.rules = [
    "C+ /var/www/camouflage/index.html 0644 root root - ${./www/index.html}"
    "C+ /var/www/camouflage/robots.txt 0644 root root - ${./www/robots.txt}"
  ];

  # nginx cannot read its config before the secret is in place, and the
  # self-signed pair from acme has to exist before the first start
  systemd.services.nginx = {
    wants = [
      "acme-camouflage.service"
      "sops-install-secrets.service"
      "xray.service"
    ];
    after = [
      "acme-camouflage.service"
      "sops-install-secrets.service"
      "xray.service"
    ];
    # the renewal uses the webroot below, so nginx has to be up first
    before = [ "acme-order-renew-camouflage.service" ];
  };
}
