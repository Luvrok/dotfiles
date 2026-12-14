{ ... }:

{
  services = {
    pass-secret-service.enable = true;
  };

  systemd.user.services.pass-secret-service = {
    Service = {
      Type = "dbus";
      # no GPG_TTY: the service has no terminal, and a vt is not readable by
      # the user; pinentry uses the display or the compositor instead
      Environment = [
        "DISPLAY=:0"
      ];
      BusName = "org.freedesktop.secrets";
    };
    Unit = rec {
      Wants = [ "gpg-agent.service" ];
      After = Wants;
      PartOf = [ "graphical-session-pre.target" ];
    };
  };
}
