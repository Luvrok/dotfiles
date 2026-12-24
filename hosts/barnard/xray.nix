{
  config,
  pkgs,
  username,
  ...
}:

let
  # the geosite/geoip data, the routing rules need it (modules/nixos/
  # xray-geodata.nix only covers services.xray)
  assets = pkgs.runCommand "xray-geodata" { } ''
    mkdir -p $out
    ln -s ${pkgs.v2ray-geoip}/share/v2ray/geoip.dat $out/geoip.dat
    ln -s ${pkgs.v2ray-domain-list-community}/share/v2ray/geosite.dat $out/geosite.dat
  '';
in
{
  # the three full xray configs live in sops, barnard's own file;
  # finland-hysteria is the finland exit over hysteria2 (test, docs/xray.md)
  sops.secrets."xray/kessel" = {
    sopsFile = ../../secrets/barnard-xray.yaml;
    key = "kessel";
    mode = "0400";
    restartUnits = [ "xray-selected-restart.service" ];
  };
  sops.secrets."xray/finland" = {
    sopsFile = ../../secrets/barnard-xray.yaml;
    key = "finland";
    mode = "0400";
    restartUnits = [ "xray-selected-restart.service" ];
  };
  sops.secrets."xray/finland-hysteria" = {
    sopsFile = ../../secrets/barnard-xray.yaml;
    key = "finland-hysteria";
    mode = "0400";
    restartUnits = [ "xray-selected-restart.service" ];
  };

  systemd.tmpfiles.rules = [
    "d /var/lib/xray 0755 root root -"
    "f /var/lib/xray/profile 0644 root root - kessel"
  ];

  # kessel, the us exit
  systemd.services.xray-kessel = {
    description = "xray vpn, kessel (us)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    conflicts = [
      "xray-finland.service"
      "xray-finland-hysteria.service"
    ];
    startLimitIntervalSec = 0;
    serviceConfig = {
      ExecStart = "${pkgs.xray}/bin/xray -config \"\${CREDENTIALS_DIRECTORY}\"/config.json";
      DynamicUser = true;
      LoadCredential = "config.json:${config.sops.secrets."xray/kessel".path}";
      CapabilityBoundingSet = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      AmbientCapabilities = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      NoNewPrivileges = true;
      Restart = "always";
      RestartSec = 10;
      Environment = [ "XRAY_LOCATION_ASSET=${assets}" ];
    };
  };

  # finland, the mos-eisley exit
  systemd.services.xray-finland = {
    description = "xray vpn, finland (mos-eisley)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    conflicts = [
      "xray-kessel.service"
      "xray-finland-hysteria.service"
    ];
    startLimitIntervalSec = 0;
    serviceConfig = {
      ExecStart = "${pkgs.xray}/bin/xray -config \"\${CREDENTIALS_DIRECTORY}\"/config.json";
      DynamicUser = true;
      LoadCredential = "config.json:${config.sops.secrets."xray/finland".path}";
      CapabilityBoundingSet = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      AmbientCapabilities = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      NoNewPrivileges = true;
      Restart = "always";
      RestartSec = 10;
      Environment = [ "XRAY_LOCATION_ASSET=${assets}" ];
    };
  };

  # finland over hysteria2, the test profile for the mos-eisley hy2-in inbound
  systemd.services.xray-finland-hysteria = {
    description = "xray vpn, finland-hysteria (mos-eisley, test)";
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    conflicts = [
      "xray-kessel.service"
      "xray-finland.service"
    ];
    startLimitIntervalSec = 0;
    serviceConfig = {
      ExecStart = "${pkgs.xray}/bin/xray -config \"\${CREDENTIALS_DIRECTORY}\"/config.json";
      DynamicUser = true;
      LoadCredential = "config.json:${config.sops.secrets."xray/finland-hysteria".path}";
      CapabilityBoundingSet = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      AmbientCapabilities = "CAP_NET_ADMIN CAP_NET_BIND_SERVICE";
      NoNewPrivileges = true;
      Restart = "always";
      RestartSec = 10;
      Environment = [ "XRAY_LOCATION_ASSET=${assets}" ];
    };
  };

  # at boot start the profile stored in /var/lib/xray/profile, kessel by default
  systemd.services.xray-vpn = {
    description = "Start the selected xray vpn profile";
    wantedBy = [ "multi-user.target" ];
    after = [ "network-online.target" ];
    wants = [ "network-online.target" ];
    path = [
      pkgs.coreutils
      pkgs.systemd
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      profile=$(cat /var/lib/xray/profile 2>/dev/null || echo kessel)
      case "$profile" in
        kessel|finland|finland-hysteria) ;;
        *) profile=kessel ;;
      esac
      systemctl start --no-block "xray-$profile.service"
    '';
  };

  # a profile secret changed: restart the selected service, never the other
  systemd.services.xray-selected-restart = {
    description = "Restart the selected xray vpn profile";
    path = [
      pkgs.coreutils
      pkgs.systemd
    ];
    serviceConfig.Type = "oneshot";
    script = ''
      profile=$(cat /var/lib/xray/profile 2>/dev/null || echo kessel)
      case "$profile" in
        kessel|finland|finland-hysteria) ;;
        *) profile=kessel ;;
      esac
      systemctl restart "xray-$profile.service"
    '';
  };

  # select a profile and switch the running exit
  systemd.services."xray-profile@" = {
    description = "Switch the xray vpn profile to %i";
    path = [
      pkgs.coreutils
      pkgs.systemd
    ];
    serviceConfig.Type = "oneshot";
    # %i is expanded by systemd in ExecStart, not inside the script body
    scriptArgs = "%i";
    script = ''
      profile="$1"
      case "$profile" in
        kessel|finland|finland-hysteria) ;;
        *)
          echo "unknown vpn profile: $profile" >&2
          exit 2
          ;;
      esac
      install -d -m 0755 /var/lib/xray
      printf '%s\n' "$profile" > /var/lib/xray/profile
      chmod 0644 /var/lib/xray/profile
      systemctl stop xray-kessel.service xray-finland.service xray-finland-hysteria.service
      systemctl start "xray-$profile.service"
    '';
  };

  security.polkit.extraConfig = ''
    polkit.addRule(function(action, subject) {
      if (action.id == "org.freedesktop.systemd1.manage-units" &&
          subject.user == "${username}") {
        var unit = action.lookup("unit");
        var verb = action.lookup("verb");
        if ((unit == "xray-kessel.service" ||
             unit == "xray-finland.service" ||
             unit == "xray-finland-hysteria.service" ||
             unit.indexOf("xray-profile@") === 0) &&
            (verb == "start" || verb == "stop" || verb == "restart"))
          return polkit.Result.YES;
      }
    });
  '';
}
