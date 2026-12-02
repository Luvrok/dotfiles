{
  lib,
  pkgs,
  ...
}:

let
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

  certServices = map (domain: "acme-${domain}.service") domains;
in
{
  security.acme = {
    acceptTerms = true;
    defaults.email = "an0ni442@yandex.ru";

    certs = lib.genAttrs domains (domain: {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      # the same public directory the vhosts in http.conf answer challenges from
      webroot = "/var/lib/acme/acme-challenge";
      extraDomainNames = lib.optional (domain == "vxrnt.ru") "www.vxrnt.ru";
    });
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

  services.nginx = {
    enable = true;
    recommendedProxySettings = true;
    recommendedTlsSettings = true;
    recommendedGzipSettings = true;

    appendHttpConfig = ''
      absolute_redirect off;
      add_header Strict-Transport-Security "max-age=31536000; includeSubDomains" always;

      include ${./nginx/http.conf};
    '';

    streamConfig = ''
      include ${./nginx/stream.conf};
    '';
  };

  # with the vhosts in a plain file the module cannot see them, so nginx has
  # to be ordered after the certificate services by hand
  systemd.services.nginx = {
    wants = certServices;
    after = certServices;
    before = map (domain: "acme-order-renew-${domain}.service") domains;
  };
}
