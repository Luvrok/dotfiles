{
  username,
  config,
  pkgs,
  ...
}:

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

  # only one link is live. boot decides by the cable, not by whichever comes
  # up first: a plugged cable keeps the wire and powers the radio off, no
  # cable leaves the radio on and takes the wire down. runtime switching is
  # the wifi menu's (scripts/wired), so no daemon watches anything; a few
  # seconds of carrier wait at boot cover the phy, not a poll
  networkLinkBoot = pkgs.writeShellApplication {
    name = "network-link-boot";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.ethtool
      pkgs.gnugrep
      pkgs.iw
      pkgs.iwd
      config.systemd.package
    ];
    text = ''
      wired=enp14s0
      wifi=wlan0

      # the sysfs carrier file answers EINVAL while the link is admin-down,
      # so a cable left down by the last session would read as unplugged.
      # the driver still knows the phy: ethtool is the fallback
      cable() {
        case $(cat "/sys/class/net/$wired/carrier" 2>/dev/null) in
          1) return 0 ;;
          0) return 1 ;;
        esac
        ethtool "$wired" 2>/dev/null | grep -q 'Link detected: yes'
      }

      for _ in $(seq 1 10); do
        cable && break
        sleep 1
      done

      # iwd 3.12 dropped `iwctl device ... set power`; Powered is the
      # settable property now
      if cable; then
        # the driver default is on and the ap drops an idle station with it
        iw dev "$wifi" set power_save off 2>/dev/null || true
        networkctl up "$wired"
        iwctl device "$wifi" set-property Powered off
      else
        networkctl down "$wired"
        # admin state resets at boot, but be explicit: wifi is the only link
        iwctl device "$wifi" set-property Powered on
        # the woken radio has the driver default and the ap drops an idle
        # station with it; the netdev may need a moment before iw answers
        for _ in $(seq 10); do
          iw dev "$wifi" set power_save off 2>/dev/null && break
          sleep 0.3
        done
      fi
    '';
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

  # both links are in one subnet: with the radio on, wlan0 answers arp for the
  # wired address as well, the router sends the inbound traffic for it to the
  # wifi mac, and the metric only steers the outbound (downloads over wifi,
  # uploads over the cable). arp_ignore makes an interface answer only for its
  # own addresses, arp_announce keeps our requests signed with the address of
  # the interface they leave; the router then keeps the wired address wired
  boot.kernel.sysctl = {
    "net.ipv4.conf.all.arp_ignore" = 1;
    "net.ipv4.conf.all.arp_announce" = 2;
  };

  # scripts/wifi wakes the radio for the menu's list, and a woken radio
  # comes back with the driver default: power save on, which the ap drops
  # as idle (deauth reason 4). iw wants root and a password prompt just to
  # open the menu would be a chore, so this exact call needs none
  security.sudo.extraRules = [
    {
      users = [ username ];
      commands = [
        {
          command = "/run/current-system/sw/bin/iw dev wlan0 set power_save off";
          options = [ "NOPASSWD" ];
        }
      ];
    }
  ];

  systemd.services.network-link-boot = {
    description = "Pick the boot network link";
    wantedBy = [ "multi-user.target" ];
    wants = [
      "iwd.service"
      "systemd-networkd.service"
    ];
    after = [
      "iwd.service"
      "systemd-networkd.service"
    ];
    serviceConfig = {
      Type = "oneshot";
      NoNewPrivileges = true;
      ProtectSystem = "strict";
      ProtectHome = true;
      PrivateTmp = true;
      ExecStart = "${networkLinkBoot}/bin/network-link-boot";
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
        if ${pkgs.iw}/bin/iw dev wlan0 set power_save off 2>/dev/null; then
          exit 0
        fi
        # network-link-boot keeps the radio off while the cable is the link;
        # scripts/wired sets this again when the menu powers the radio on
        if [ -r /sys/class/net/wlan0/flags ]; then
          flags=$(cat /sys/class/net/wlan0/flags)
          if [ $((flags & 1)) -eq 0 ]; then
            exit 0
          fi
        fi
        ${pkgs.coreutils}/bin/sleep 1
      done
      exit 1
    '';
  };
}
