{
  config,
  pkgs,
  inputs,
  ...
}:

{
  imports = [
    ./hardware-configuration.nix
    ./network.nix
    ./navidrome.nix
    ./syncthing.nix
    ./qbittorrent.nix
    ./glances.nix
    ./anki.nix
    ./kavita.nix
    ./koito.nix
    ./libretranslate
    ./kiss-worker.nix
    ./subtitle-translator
    ./obsidian-livesync.nix
    ./rsshub.nix
    ./chair-rental-bot.nix
    ./mail.nix
    inputs.dispatch.nixosModules.default
    inputs.chair-rental-bot.nixosModules.default
  ];

  # Dispatch is off. The host settings and the nginx vhost are kept in the
  # newsfeed repo: deploy/nixos/jedha.nix and deploy/nginx/rss.vxrnt.ru.conf.
  # The module stays imported so the option keeps evaluating.
  services.dispatch.enable = false;

  sops.defaultSopsFile = ../../secrets/barnard.yaml;
  sops.defaultSopsFormat = "yaml";
  sops.age.sshKeyPaths = [ "/etc/ssh/ssh_host_ed25519_key" ];

  # the client config has the vless ids, so it lives in its own sops file
  # instead of being copied to the nix store as a plain file
  sops.secrets."xray/config" = {
    sopsFile = ../../secrets/jedha.yaml;
    mode = "0400";
    restartUnits = [ "xray.service" ];
  };

  services = {
    vnstat.enable = true;

    openssh = {
      enable = true;
      settings = {
        PasswordAuthentication = false;
        KbdInteractiveAuthentication = false;
      };
    };
  };

  # 8 GB RAM, zram swap (the old host had 4 GB without swap)
  zramSwap.enable = true;

  boot.loader.grub = {
    enable = true;
    device = "/dev/sda";
  };

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    warn-dirty = false;
  };

  time.timeZone = "Europe/Moscow";
  i18n.defaultLocale = "en_GB.UTF-8";

  users.groups.media = { };

  systemd.tmpfiles.rules = [
    "d /var/lib/media 2775 root media -"
    "d /var/lib/media/downloads 2775 root media -"
    "d /var/lib/media/music 2775 root media -"
    "d /var/lib/media/books 2775 root media -"
    "d /var/lib/media/books/data 2775 root media -"
  ];

  users.users.root.openssh.authorizedKeys.keys = [
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfVMnRoTEwUBqxcm6tzRTiFGZVafQ6dHr95HDM//Wk+ barnard"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBgLYyw9OjtzpBqHkmEXr0J9iDjGBInUG9YC7CoOIlEs tunneluser@barnard"
    "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIn4ANeVS4CR7pGZW1pctYx7RXZtPixdUQnZDfPs7i6V tunneluser@kessel"
  ];
  users.users.root.shell = pkgs.zsh;
  # the nixos check wants the system zsh module when a shell is zsh: it puts
  # the nix directories in the login PATH. the prompt and the rest come from
  # home-manager's zsh module
  programs.zsh.enable = true;

  users.users.jedha = {
    isNormalUser = true;
    extraGroups = [ "wheel" ];
    initialPassword = "nopassword";
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfVMnRoTEwUBqxcm6tzRTiFGZVafQ6dHr95HDM//Wk+ barnard"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIBgLYyw9OjtzpBqHkmEXr0J9iDjGBInUG9YC7CoOIlEs tunneluser@barnard"
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIIn4ANeVS4CR7pGZW1pctYx7RXZtPixdUQnZDfPs7i6V tunneluser@kessel"
    ];
  };

  environment.etc."nixos".source = ./.;
  system.activationScripts.copyConfig.text = ''
    rm -rf /root/nixos-config
    mkdir -p /root
    cp -rT ${./../..} /root/nixos-config
    chown -R root:root /root/nixos-config
  '';

  services.xray = {
    enable = true;
    settingsFile = config.sops.secrets."xray/config".path;
  };

  virtualisation.docker.enable = true;

  environment.systemPackages = with pkgs; [
    vim
    zsh
    neovim
    htop
    jq
    curl
    wget
    git
    btop
    vnstat
    dig
    git-crypt
    nh
    iperf
    mtr
    busybox
    glances
    openssl
    ranger
    # calibre
    age
    sops
    tmux
    chromaprint
    nftables
  ];

  system.stateVersion = "26.05";
}
