{
  config,
  lib,
  pkgs,
  ...
}:

{
  sops.secrets."koito/env" = {
    restartUnits = [ "koito.service" ];
  };

  # koito checks the subsonic api at startup and exits when navidrome is not
  # answering yet. navidrome is Type=simple: its start job ends at exec, before
  # http listens, and a switch that restarts both loses that race. the failed
  # unit then fails the whole activation. wait for the port, and keep retrying
  # after a real failure
  systemd.services.koito = {
    after = [ "navidrome.service" ];
    wants = [ "navidrome.service" ];
    serviceConfig = {
      ExecStartPre = "${lib.getExe pkgs.curl} --silent --output /dev/null --retry 30 --retry-delay 1 --retry-connrefused http://127.0.0.1:4533/";
      Restart = "on-failure";
      RestartSec = "10s";
    };
  };

  services.koito = {
    enable = true;
    environment = {
      KOITO_BIND_ADDR = "127.0.0.1";
      KOITO_LISTEN_PORT = 4110;
      KOITO_DEFAULT_USERNAME = "koito";
      KOITO_LOGIN_GATE = "false";
    };
    environmentFile = config.sops.secrets."koito/env".path;
  };
}
