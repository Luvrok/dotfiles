{
  pkgs,
  ...
}:

{
  environment.systemPackages = (
    with pkgs;
    [
      # --- base ---
      bash
      bat
      bc
      coreutils
      fd
      file
      gawk
      gnugrep
      ripgrep
      wget
      aria2 # hfget in zsh
      expect

      # --- development ---
      buildPackages.gnumake
      cargo
      clang-tools
      cmake
      gcc
      jq
      nodejs
      rustc
      tree-sitter
      yajl
      lazygit
      typst
      tectonic # latex engine, pulls its packages on demand
      python3
      uv

      # --- go ---
      delve
      go
      golangci-lint
      goimports-reviser
      gotools
      gopls
      gofumpt

      # --- formatters ---
      beautysh
      nixfmt
      prettierd
      ruff
      sql-formatter
      stylua
      typstyle

      # --- lsp ---
      basedpyright
      bash-language-server
      shellcheck # bashls lints with it
      emmet-language-server # jsx/tsx and html/css abbreviations
      lua-language-server
      marksman
      nixd
      rust-analyzer
      serena # code navigation mcp for opencode, uses the servers above
      sqls
      taplo
      typescript-language-server
      vscode-langservers-extracted
      yaml-language-server
      tinymist
      texlab
      # latexindent and chktex only, no engine: tectonic does the building.
      # scheme-infraonly is what makes texmf.cnf in a combine, it is not a scheme
      (texlive.combine {
        inherit (texlive) scheme-infraonly latexindent chktex;
      })
      kdePackages.qtdeclarative # qmlls and qmlformat, for quickshell

      # --- networking ---
      dig
      dnsmasq
      ethtool
      inetutils
      iperf
      busybox
      iptables
      iw
      mtr
      networkmanager
      nmap
      openssl
      shadowsocks-rust
      tcpdump
      tor
      v2rayn
      wireshark
      proxychains-ng

      # --- system ---
      acpi
      alsa-utils
      ddcutil
      e2fsprogs
      efibootmgr
      glib
      glibc
      grub2
      htop
      iotop
      killall
      libnotify
      lshw
      lsof
      pacman
      parted
      powertop
      procps
      sysstat
      util-linux
      vnstat
      # calibre # ebook convert
      glances
      acl
      inotify-info
      age
      sops
      sshfs
      pciutils
      nsxiv
      zathura

      # --- archives ---
      p7zip
      unrar
      unzip
      zip

      # --- media ---
      ffmpeg-full
      losslesscut-bin
      mesa-demos
      pulseaudioFull
      qpwgraph
      v4l-utils

      # --- ai ---
      rustingstrata # moe models bigger than the vram, its own chat page

      # --- ocr (the tools menu), x11 bits ---
      (tesseract.override {
        enableLanguages = [
          "eng"
          "rus"
        ];
      })
      xdpyinfo
      xcursorthemes

      # --- apps ---
      aseprite
      chromium
      discord
      feh
      libreoffice
      obsidian
      pavucontrol
      qbittorrent
      gopeed
      songrec
      spotify
      feishin
      syncthing
      telegram-desktop
      veracrypt
      worldpainter
      typstwriter
      anki
      photocraft
      vectorcraft
      wordcraft
      gridcraft
      pdfcraft
      deckcraft
      soundcraft
      effectcraft
      figcraft
      filmcraft
      pear-desktop

      # --- games ---
      prismlauncher

      # --- android ---
      android-tools # connect phone/camera

      # --- live-usb ---
      woeusb

      # --- testing ---
      evtest
      lksctp-tools
      rocmPackages.rocminfo
      rocmPackages.rocm-smi
      stress-ng
      testdisk
      vrrtest

      # --- management ---
      home-manager
      nh
    ]
  );
}
