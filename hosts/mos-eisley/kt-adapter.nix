# kiss-translator >= 2.2.9 dropped custom Request/Response hook scripts (MV3),
# so its Custom service type can no longer speak the LibreTranslate protocol:
# it POSTs {text|texts, from, to} with the key in the Authorization header,
# while LibreTranslate reads q/source/target/api_key from the body and limits
# keyless requests per IP (5/min). This loopback listener accepts the
# Custom spec behind the lt.vxrnt.ru /kt location and forwards to the
# LibreTranslate tunnel port on jedha, passing the bearer key through as
# LibreTranslate's api_key field. See kt-adapter.py.
{ pkgs, ... }:

let
  adapter = pkgs.writeText "kt-adapter.py" (builtins.readFile ./kt-adapter.py);
in
{
  systemd.services.kt-adapter = {
    description = "kiss-translator Custom spec adapter for LibreTranslate";
    wantedBy = [ "multi-user.target" ];
    after = [ "network.target" ];
    serviceConfig = {
      ExecStart = "${pkgs.python3}/bin/python ${adapter} 5391";
      Restart = "on-failure";
      DynamicUser = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      NoNewPrivileges = true;
      CapabilityBoundingSet = "";
      ProtectKernelTunables = true;
      ProtectKernelModules = true;
      ProtectControlGroups = true;
      RestrictAddressFamilies = "AF_INET AF_INET6";
      SystemCallFilter = "~@cpu-emulation @debug @keyring @mount @obsolete @privileged @setuid";
    };
  };
}
