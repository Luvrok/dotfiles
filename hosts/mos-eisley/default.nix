{
  config,
  lib,
  pkgs,
  ...
}:

{
  imports = [
    # ./disk-config.nix
    ./hardware-configuration.nix
    ./network.nix
    ./nginx.nix
    ./kt-adapter.nix
  ];

  dotfiles.small-disk.enable = true;

  # the provider's disk is sata; disko puts /dev/sda into grub.devices
  boot.loader.grub.enable = true;

  # the host has 2 GB of ram and no provider swap
  swapDevices = [
    {
      device = "/swapfile";
      size = 2048;
    }
  ];

  sops.defaultSopsFile = ../../secrets/mos-eisley.yaml;

  # no age key file on this host: the identity is derived from the ssh host
  # key, and .sops.yaml lists its ssh-to-age form as the recipient
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  # the xray config used to be a plain file in the repository, so the key of
  # this node was in the nix store and in every copy of the repo. it lives in
  # sops now; systemd reads it as root and hands it to xray as a credential
  sops.secrets."xray/config" = {
    restartUnits = [ "xray.service" ];
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };

  time.timeZone = "Europe/Helsinki";
  i18n.defaultLocale = "en_GB.UTF-8";

  services.openssh = {
    enable = true;
    settings = {
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfVMnRoTEwUBqxcm6tzRTiFGZVafQ6dHr95HDM//Wk+ barnard"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGifq/+thCOHb5sXkWRQl9RXtddSAemKErUkdngEa7sJ dash@dash"
  ];
  users.users.root.shell = pkgs.zsh;
  # the nixos check wants the system zsh module when a shell is zsh: it puts
  # the nix directories in the login PATH. the prompt and the rest come from
  # home-manager's zsh module
  programs.zsh.enable = true;

  environment.etc."nixos".source = ./.;

  services.xray = {
    enable = true;
    settingsFile = config.sops.secrets."xray/config".path;
  };

  # the sops xray config has the matching stats api on 127.0.0.1:10085
  services.xray-traffic.enable = true;

  sops.secrets.subscription = {
    mode = "0400";
  };

  services.xray-subscription = {
    enable = true;
    paramsFile = config.sops.secrets.subscription.path;
  };

  systemd.services.xray = lib.mkIf config.services.xray.enable {
    serviceConfig = {
      RuntimeDirectory = "xray";
      RuntimeDirectoryMode = "0750";
      ReadWritePaths = [ "/run/xray" ];

      # hy2-in reads the acme cert for its tls settings (key is group nginx)
      SupplementaryGroups = [ "nginx" ];

      MemoryMax = "512M";
      Restart = "always";
    };
  };

  environment.systemPackages = with pkgs; [
    vim
    zsh
    jq
    htop
    curl
    wget
    git
    btop
    xray
    vnstat
    dig
    git-crypt
    nh
    iperf
    mtr
    busybox
    age
    sops
    gcc
  ];

  services.vnstat.enable = true;
  system.stateVersion = "26.05";
}
