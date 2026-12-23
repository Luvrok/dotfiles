{ pkgs, ... }:

let
  # SEARXNG_SECRET, made once on the host. it signs cookies and image proxy
  # urls of an instance only 127.0.0.1 sees, nothing to keep in sops
  secretFile = "/var/lib/searxng-secret/env";
in
{
  systemd.services.searxng-secret = {
    description = "Make the searxng secret key";
    before = [ "searx-init.service" ];
    requiredBy = [ "searx-init.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
      StateDirectory = "searxng-secret";
      StateDirectoryMode = "0700";
      UMask = "0077";
    };
    script = ''
      [ -s ${secretFile} ] ||
        echo "SEARXNG_SECRET=$(${pkgs.openssl}/bin/openssl rand -hex 32)" > ${secretFile}
    '';
  };

  services.searx = {
    enable = true;
    package = pkgs.searxng;

    environmentFile = secretFile;

    settings = {
      server = {
        bind_address = "127.0.0.1";
        port = 11433;
        limiter = false;
        public_instance = false;
      };

      # engines see the vpn's ip and the proxy resolves hostnames, a dead proxy
      # fails the search
      outgoing = {
        proxies."all://" = [ "http://127.0.0.1:10808" ];
        # the default 3 s request_timeout leaves too little for the extra hop;
        # extra_proxy_timeout only applies to tor
        request_timeout = 8.0;
      };

      # brave cloaks result urls as /go/v1 tokens only its frontend resolves
      # and answers 429 through the proxy; duckduckgo answers with a captcha
      # and wikidata with a 403; wikipedia gets 429. keeping them only adds
      # failed requests and warnings
      use_default_settings = {
        engines.remove = [
          "brave"
          "brave.images"
          "brave.videos"
          "brave.news"
          "duckduckgo"
          "duckduckgo web"
          "duckduckgo images"
          "duckduckgo videos"
          "duckduckgo news"
          "duckduckgo weather"
          "wikidata"
          "wikipedia"
        ];
      };

      # mwmbl, mojeek and seznam ship disabled or inactive; they work through
      # the proxy and keep general search returning results when google cse is
      # rate-limited
      engines = [
        {
          name = "mwmbl";
          disabled = false;
        }
        {
          name = "mojeek";
          disabled = false;
          inactive = false;
        }
        {
          name = "seznam";
          disabled = false;
        }
      ];

      search.formats = [
        "html"
        "json"
      ];
      ui.default_locale = "en";
    };
  };
}
