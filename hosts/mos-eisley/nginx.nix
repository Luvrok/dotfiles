{
  config,
  lib,
  pkgs,
  ...
}:

let
  # the vpn sni and the camouflage vhost live together: the domain is
  # git-crypt'd (acme needs it at build time), the vhost itself (and its
  # server_name) is in sops and included at runtime
  inherit (import ./camouflage-domain.nix) domain;

  # one Let's Encrypt certificate per host. the vhosts themselves are in
  # nginx/http.conf, so this list has to stay in sync with it
  domains = [
    "anki.vxrnt.ru"
    "betanin.vxrnt.ru"
    "cutlab.vxrnt.ru"
    "kavita.vxrnt.ru"
    "koito.vxrnt.ru"
    "lt.vxrnt.ru"
    "metube.vxrnt.ru"
    "navidrome.vxrnt.ru"
    "obsidian.vxrnt.ru"
    "qbt.vxrnt.ru"
    "rss.vxrnt.ru"
    "vxrnt.ru"
  ];

  # the cutlab landing: the bot link lives in the page, nginx only serves it
  cutlabBotUrl = "https://t.me/cutlabot";

  # rendered at build time: the activation script has no sed, only the
  # coreutils it starts with
  cutlabIndex = pkgs.writeText "cutlab-index.html" (
    builtins.replaceStrings [ "@BOT_URL@" ] [ cutlabBotUrl ] (builtins.readFile ./cutlab/index.html)
  );

  certServices = map (domain: "acme-${domain}.service") domains ++ [ "acme-camouflage.service" ];
in
{
  security.acme = {
    acceptTerms = true;
    defaults.email = "an0ni442@yandex.ru";

    certs =
      lib.genAttrs domains (domain: {
        group = "nginx";
        reloadServices = [ "nginx.service" ];
        # the same public directory the vhosts in http.conf answer challenges from
        webroot = "/var/lib/acme/acme-challenge";
        extraDomainNames = lib.optional (domain == "vxrnt.ru") "www.vxrnt.ru";
      })
      // {
        # the reality target has to look like an ordinary host: a trusted cert,
        # h2 and a real page. the name is not in the stream map, so the client's
        # handshake reaches xray and reality forwards unknown probes here
        camouflage = {
          inherit domain;
          group = "nginx";
          reloadServices = [ "nginx.service" ];
          webroot = "/var/lib/acme/acme-challenge";
        };
      };
  };

  # the vhost's server_name is the sni, so it lives in sops; nginx reads it
  # on start and on every reload
  sops.secrets.nginx_conf = {
    owner = "nginx";
    mode = "0400";
    restartUnits = [ "nginx.service" ];
  };

  # metube's basic auth, read by the worker on each request
  sops.secrets.metube_htpasswd = {
    owner = "nginx";
    mode = "0400";
  };

  system.activationScripts.vxrntSite = ''
    mkdir -p /var/www/vxrnt.ru
    cp -f ${./www}/index.html /var/www/vxrnt.ru/index.html
    chmod 0644 /var/www/vxrnt.ru/index.html
  '';

  system.activationScripts.cutlabSite = ''
    mkdir -p /var/www/cutlab
    cp -f ${cutlabIndex} /var/www/cutlab/index.html
    cp -f ${./cutlab/guide.html} /var/www/cutlab/guide.html
    cp -f ${./cutlab/privacy.html} /var/www/cutlab/privacy.html
    cp -f ${./cutlab/logo.png} /var/www/cutlab/logo.png
    cp -f ${./cutlab/favicon.ico} /var/www/cutlab/favicon.ico
    cp -f ${./cutlab/favicon.svg} /var/www/cutlab/favicon.svg
    cp -f ${./cutlab/favicon-32.png} /var/www/cutlab/favicon-32.png
    cp -f ${./cutlab/favicon-16.png} /var/www/cutlab/favicon-16.png
    cp -f ${./cutlab/apple-touch-icon.png} /var/www/cutlab/apple-touch-icon.png
    chmod 0644 /var/www/cutlab/index.html /var/www/cutlab/guide.html \
      /var/www/cutlab/privacy.html /var/www/cutlab/logo.png \
      /var/www/cutlab/favicon.ico /var/www/cutlab/favicon.svg \
      /var/www/cutlab/favicon-32.png /var/www/cutlab/favicon-16.png \
      /var/www/cutlab/apple-touch-icon.png
  '';

  systemd.tmpfiles.rules = [
    "C+ /var/www/camouflage/index.html 0644 root root - ${./www/camouflage/index.html}"
    "C+ /var/www/camouflage/robots.txt 0644 root root - ${./www/camouflage/robots.txt}"
  ];

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    recommendedGzipSettings = true;

    appendHttpConfig = ''
      absolute_redirect off;
      add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;

      include ${./nginx/http.conf};
      include ${config.sops.secrets.nginx_conf.path};
    '';

    streamConfig = ''
      include ${./nginx/stream.conf};
    '';
  };

  # with the vhosts in a plain file the module cannot see them, so nginx has
  # to be ordered after the certificate services by hand
  systemd.services.nginx = {
    wants = certServices ++ [ "sops-install-secrets.service" ];
    after = certServices ++ [ "sops-install-secrets.service" ];
    before = map (domain: "acme-order-renew-${domain}.service") domains ++ [
      "acme-order-renew-camouflage.service"
    ];
  };
}
