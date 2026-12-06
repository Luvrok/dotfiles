{
  pkgs,
  ...
}:

let
  # the cutlab landing: the bot link lives in the page, nginx only serves it
  cutlabBotUrl = "https://t.me/cutlabot";

  # rendered at build time: the activation script has no sed, only the
  # coreutils it starts with
  cutlabIndex = pkgs.writeText "cutlab-index.html" (
    builtins.replaceStrings [ "@BOT_URL@" ] [ cutlabBotUrl ] (builtins.readFile ./cutlab/index.html)
  );
in
{
  security.acme = {
    acceptTerms = true;
    defaults.email = "an0ni442@yandex.ru";

    # one certificate per name. the vhosts themselves are in
    # nginx/http.conf, keep this list in sync with it
    certs."anki.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."betanin.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."cutlab.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."kavita.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."koito.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."lt.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."metube.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."navidrome.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."obsidian.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."qbt.vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
    };
    certs."vxrnt.ru" = {
      group = "nginx";
      reloadServices = [ "nginx.service" ];
      webroot = "/var/lib/acme/acme-challenge";
      extraDomainNames = [ "www.vxrnt.ru" ];
    };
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
  # to be ordered after the certificate services and xray by hand
  systemd.services.nginx = {
    wants = [
      "acme-anki.vxrnt.ru.service"
      "acme-betanin.vxrnt.ru.service"
      "acme-cutlab.vxrnt.ru.service"
      "acme-kavita.vxrnt.ru.service"
      "acme-koito.vxrnt.ru.service"
      "acme-lt.vxrnt.ru.service"
      "acme-metube.vxrnt.ru.service"
      "acme-navidrome.vxrnt.ru.service"
      "acme-obsidian.vxrnt.ru.service"
      "acme-qbt.vxrnt.ru.service"
      "acme-vxrnt.ru.service"
      "xray.service"
    ];
    after = [
      "acme-anki.vxrnt.ru.service"
      "acme-betanin.vxrnt.ru.service"
      "acme-cutlab.vxrnt.ru.service"
      "acme-kavita.vxrnt.ru.service"
      "acme-koito.vxrnt.ru.service"
      "acme-lt.vxrnt.ru.service"
      "acme-metube.vxrnt.ru.service"
      "acme-navidrome.vxrnt.ru.service"
      "acme-obsidian.vxrnt.ru.service"
      "acme-qbt.vxrnt.ru.service"
      "acme-vxrnt.ru.service"
      "xray.service"
    ];
    before = [
      "acme-order-renew-anki.vxrnt.ru.service"
      "acme-order-renew-betanin.vxrnt.ru.service"
      "acme-order-renew-cutlab.vxrnt.ru.service"
      "acme-order-renew-kavita.vxrnt.ru.service"
      "acme-order-renew-koito.vxrnt.ru.service"
      "acme-order-renew-lt.vxrnt.ru.service"
      "acme-order-renew-metube.vxrnt.ru.service"
      "acme-order-renew-navidrome.vxrnt.ru.service"
      "acme-order-renew-obsidian.vxrnt.ru.service"
      "acme-order-renew-qbt.vxrnt.ru.service"
      "acme-order-renew-vxrnt.ru.service"
    ];
  };
}
