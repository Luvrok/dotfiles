{ config, pkgs, ... }:

let
  busName = "org.freedesktop.secrets";
in
{
  # the D-Bus Secret Service API on top of the gopass store, replacing
  # pass-secret-service
  systemd.user.services.gopass-secret-service = {
    Unit = {
      Description = "gopass Secret Service D-Bus daemon";
      Documentation = [
        "https://github.com/gopasspw/gopass/blob/master/docs/commands/secret-service.md"
      ];
      Wants = [ "gpg-agent.service" ];
      After = [ "gpg-agent.service" ];
      PartOf = [
        "default.target"
        "graphical-session-pre.target"
      ];
    };
    Service = {
      Type = "dbus";
      BusName = busName;
      ExecStart = "${pkgs.gopass}/bin/gopass secret-service serve";
      # no GPG_TTY: the service has no terminal, and a vt is not readable by
      # the user; pinentry uses the display or the compositor instead
      Environment = [
        "DISPLAY=:0"
        "GNUPGHOME=${config.programs.gpg.homedir}"
      ];
      Restart = "on-failure";
    };
    Install.WantedBy = [ "default.target" ];
  };

  xdg.dataFile."dbus-1/services/${busName}.service".text = ''
    [D-BUS Service]
    Name=${busName}
    Exec=${pkgs.gopass}/bin/gopass secret-service serve
  '';
}
