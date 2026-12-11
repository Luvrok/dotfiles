{ config, pkgs, ... }:

{
  imports = [
    # ./disk-config.nix
    ./hardware-configuration.nix
    ./network.nix
    ./camouflage.nix
  ];

  # the host key derived from /etc/ssh/ssh_host_ed25519_key is the recipient
  # in .sops.yaml, so there is no extra key file to copy around
  sops.defaultSopsFile = ../../secrets/kessel.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  dotfiles.small-disk.enable = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
  };

  time.timeZone = "America/Los_Angeles";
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

  users.users.kessel = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    initialPassword = "nopassword";
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfVMnRoTEwUBqxcm6tzRTiFGZVafQ6dHr95HDM//Wk+ barnard"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIGifq/+thCOHb5sXkWRQl9RXtddSAemKErUkdngEa7sJ dash@dash"
    ];
  };

  environment.etc."nixos".source = ./.;
  system.activationScripts.copyConfig.text = ''
    rm -rf /root/nixos-config
    mkdir -p /root
    cp -rT ${./../..} /root/nixos-config
    chown -R root:root /root/nixos-config
  '';

  sops.secrets."xray/config" = {
    mode = "0400";
    restartUnits = [ "xray.service" ];
  };

  services.xray = {
    enable = true;
    settingsFile = config.sops.secrets."xray/config".path;
  };

  # the sops config has the matching stats api on 127.0.0.1:10085
  services.xray-traffic.enable = true;

  sops.secrets.subscription = {
    mode = "0400";
  };

  services.xray-subscription = {
    enable = true;
    paramsFile = config.sops.secrets.subscription.path;
  };

  systemd.services.xray = {
    serviceConfig = {
      RuntimeDirectory = "xray";
      RuntimeDirectoryMode = "0750";
      ReadWritePaths = [ "/run/xray" ];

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
  ];

  services.vnstat.enable = true;
  system.stateVersion = "26.05";
}
