{ ... }:

{
  # DNS: resolved -> dnscrypt-proxy -> DoH
  dotfiles.doh.enable = true;

  networking = {
    hostName = "mos-eisley";
    useNetworkd = true;
    useDHCP = false;
    # the provider's NIC is virtio, predictable names would be ens3/enp0s3;
    # eth0 matches the address the control panel hands out
    usePredictableInterfaceNames = false;
    wireless.enable = false;
    enableIPv6 = true;

    firewall = {
      enable = true;
      allowPing = true;
      # only what's reachable from outside. nginx and the xray tunnel
      # inbounds talk over 127.0.0.1, and lo is trusted anyway
      allowedTCPPorts = [
        22
        80
        443
      ];
    };
  };

  systemd.network = {
    enable = true;
    wait-online.anyInterface = true;

    networks."10-eth" = {
      matchConfig.Name = "eth0";
      address = [
        "78.17.72.115/24"
        "2a12:89c0:3:1b::1/64"
      ];
      routes = [
        {
          Gateway = "78.17.72.1";
          GatewayOnLink = true;
        }
        {
          Gateway = "fe80::1";
          GatewayOnLink = true;
        }
      ];
      # the provider also sends a default route over RA; the static one
      # above is the source of truth
      networkConfig.IPv6AcceptRA = false;
    };
  };

  # Prefer IPv4 over IPv6 (writes /etc/gai.conf)
  # https://popov.wtf/how-to-prioritize-ipv4-over-ipv6-in-linux
  networking.getaddrinfo.precedence."::ffff:0:0/96" = 100;
}
