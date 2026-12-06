{ username, pkgs, ... }:

let
  # DNS comes only from modules/nixos/doh, so DNS servers pushed by DHCP/RA
  # (the ISP's, spoofable) are ignored.
  # Lower metric wins: ethernet is preferred over wifi when both are up.
  mkLink = name: metric: {
    matchConfig.Name = name;

    networkConfig = {
      DHCP = "yes";
      IPv6AcceptRA = true;
    };

    dhcpV4Config = {
      UseDNS = false;
      RouteMetric = metric;
    };

    dhcpV6Config.UseDNS = false;

    ipv6AcceptRAConfig = {
      UseDNS = false;
      RouteMetric = metric;
    };
  };
in
{
  imports = [ ./private-hosts.nix ];

  dotfiles.doh.enable = true;
  dotfiles.doh-local.enable = true;

  networking = {
    hostName = "${username}";

    useNetworkd = true;
    useDHCP = false;
    usePredictableInterfaceNames = true;
    networkmanager.enable = false;

    firewall = {
      enable = true;
      trustedInterfaces = [ "virbr0" ];
      allowPing = true;
      allowedTCPPorts = [
        22000 # syncthing
        51413
        61208
      ];
      allowedUDPPorts = [
        21027 # syncthing discovery
        51413
        22000 # syncthing
      ];
    };

    # iwd only authenticates; addresses and routes come from networkd
    wireless.iwd = {
      enable = true;
      settings = {
        Settings.AutoConnect = true;
        General = {
          AddressRandomization = "network";
          AddressRandomizationRange = "full";
          EnableNetworkConfiguration = false;
          RoamRetryInterval = 10;
        };
        Network.EnableIPv6 = true;
      };
    };
  };

  systemd.network = {
    enable = true;
    wait-online.enable = false;

    networks = {
      "10-eth" = mkLink "enp14s0" 100;
      "20-wifi" = mkLink "wlan0" 600;
    };
  };

  # iwd leaves the mt7922's 802.11 power save on: the ap then drops the
  # station as idle (deauth reason 4) and pings spike to tens of ms. iwd
  # has no setting for it, so a oneshot turns it off once wlan0 is there.
  # no ConditionPathExists: at boot wlan0 shows up a few seconds after the
  # unit is queued, so a condition would skip it; the loop waits instead
  systemd.services.wifi-powersave-off = {
    description = "Disable WiFi power saving";
    wantedBy = [ "multi-user.target" ];
    after = [ "iwd.service" ];
    wants = [ "iwd.service" ];
    serviceConfig = {
      Type = "oneshot";
      RemainAfterExit = true;
    };
    script = ''
      for _ in $(${pkgs.coreutils}/bin/seq 1 30); do
        ${pkgs.iw}/bin/iw dev wlan0 set power_save off && exit 0
        ${pkgs.coreutils}/bin/sleep 1
      done
      exit 1
    '';
  };
}
