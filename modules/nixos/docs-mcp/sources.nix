# docs that nix keeps in the docs-mcp index, by where they come from. no
# crawl patterns: each kind is a page list someone already made. a changed
# entry is scraped again from scratch, a removed one leaves the index,
# libraries added by hand stay — including the ones queued by hand in
# /var/lib/docs-mcp-queue (queue.sh), whose done/ records are the provenance
# until an entry lands here. `list_libraries` returns the live names;
# both agents' global rules require calling it first on library tasks,
# before memory, context7, web search or code written from memory. the
# descriptions below are what the server instructions tell the agent each
# library holds (default.nix asserts they cover exactly these names); they
# are not part of an entry, so rewording one never rescrapes anything
{ pkgs, config }:
{
  # curated pages from devdocs.io, slug as in https://devdocs.io/docs.json
  devdocs = {
    go-std = "go";
    git = "git";
    python = "python~3.14";
    docker = "docker";
    nginx = "nginx";
    postgresql = "postgresql~19";
    bash = "bash";
    jq = "jq";
    lua = "lua~5.5";
    sqlite = "sqlite";
    redis = "redis";
    zsh = "zsh";
  };

  # docs straight from a repo dir. only markdown by default: docs-mcp takes
  # every text file it knows there (conf.py, css, html templates, csv,
  # yaml), that was most of the junk. `include` widens it
  github = {
    nix-dev = "https://github.com/NixOS/nix.dev/tree/master/source";
    llama-cpp = "https://github.com/ggml-org/llama.cpp/tree/master/docs";
    xray = "https://github.com/XTLS/Xray-docs-next/tree/main/docs/en";
    pi = "https://github.com/badlogic/pi-mono/tree/main/packages/coding-agent/docs";
    hyprland = "https://github.com/hyprwm/hyprland-wiki/tree/main/content";
    docs-mcp = "https://github.com/arabold/docs-mcp-server/tree/main/docs";
    home-manager = "https://github.com/nix-community/home-manager/tree/master/docs/manual";
    quickshell = "https://github.com/quickshell-mirror/quickshell/tree/master/src";
    pipewire = "https://github.com/PipeWire/pipewire/tree/master/doc/dox/config";
    disko = "https://github.com/nix-community/disko/tree/master/docs";
    sops-nix = "https://github.com/Mic92/sops-nix/tree/master";
    opencode = {
      url = "https://github.com/anomalyco/opencode/tree/dev/services/site/src/docs/content";
      # deep docs tree; skip translations in two-letter dirs and zht
      depth = 10;
      exclude = [
        "**/content/??"
        "**/content/??/**"
        "**/content/zht"
        "**/content/zht/**"
      ];
    };
    ansible = {
      url = "https://github.com/ansible/ansible-documentation/tree/devel/docs/docsite/rst";
      # user docs; drop contributor, porting and plugin development guides
      exclude = [
        "**/community/**"
        "**/dev_guide/**"
        "**/porting_guides/**"
        "**/roadmap/**"
        "**/plugins/**"
        "**/module_plugin_guide/**"
      ];
    };
    zapret = {
      url = "https://github.com/bol-van/zapret/tree/master/docs";
      # nftables/iptables notes and the wireguard openwrt guide are txt
      include = [ "**/*.txt" ];
    };
    zapret2 = {
      url = "https://github.com/bol-van/zapret2/tree/master/docs";
      # build howtos and changes.txt are txt, like zapret above
      include = [ "**/*.txt" ];
    };
    # the user guide only; the blog under docs/ stays out
    ccusage = "https://github.com/ccusage/ccusage/tree/main/docs/guide";
    # the skin being vibe-coded (Luvrok/kodi), as searchable xml;
    # the engine docs are the `kodi` web source below
    kodi-skin = {
      url = "https://github.com/Luvrok/kodi/tree/main/kodi/skin-gruvbox";
      include = [ "**/*.xml" ];
    };
    # openwrt.org is behind an anti-bot challenge, this is the generated
    # markdown corpus of the official wiki and source repos
    openwrt = {
      url = "https://github.com/openwrt-docs4ai/corpus/tree/main";
      # chunked-reference is the per-topic source, bundled copies repeat it
      include = [ "**/chunked-reference/*.md" ];
    };
    anki = "https://github.com/ankitects/anki-manual/tree/main/src";
    llama-swap = {
      url = "https://github.com/mostlygeek/llama-swap/tree/main/docs";
      # the whole config reference is this one file
      include = [ "**/config.example.yaml" ];
    };
  };

  # built from the locked nixpkgs, same versions as the system. a folder
  # keeps only its html pages. `drop` takes dirs or files out first,
  # `dedupe` keeps a repeated h2 section (by id) in the first page only
  local = {
    nix-manual = {
      path = "${pkgs.nix.doc}/share/doc/nix/manual";
      # 68 changelog pages that crowd out the real ones in search
      drop = [ "release-notes" ];
      # every one of the 97 nix3-* pages repeats these
      dedupe = [
        "common-evaluation-options"
        "common-flake-related-options"
        "logging-related-options"
        "miscellaneous-global-options"
        "options-that-change-the-interpretation-of-installables"
      ];
    };
    # one page, the folder has it again as manual.html
    nixpkgs-manual = "${pkgs.nixpkgs-manual}/share/doc/nixpkgs/index.html";
    # only the manual itself, without options.html and the release notes
    nixos-manual = "${config.system.build.manual.manualHTML}/share/doc/nixos/index.html";
    # user-facing kernel docs only; the package carries driver, hwmon, arch,
    # api and translation trees that are most of its pages
    linux = {
      path = "${pkgs.linux-doc}/share/doc/linux-doc";
      keep = [
        "admin-guide"
        "networking"
        "filesystems"
      ];
      drop = [
        "admin-guide/media"
        "networking/device_drivers"
        "networking/devlink"
        "networking/net_cachelines"
      ];
    };
  };

  # a page or a crawl; pages defaults to 1
  web = {
    i3 = "https://i3wm.org/docs/userguide.html";
    mpv = "https://mpv.io/manual/master/";
    # admin man pages, the sd_* C API is most of the index and not needed
    systemd = {
      url = "https://www.freedesktop.org/software/systemd/man/latest/";
      pages = 1500;
      exclude = [ "/sd_/" ];
    };
    yazi = {
      url = "https://yazi-rs.github.io/docs/installation/";
      pages = 50;
      scope = "hostname";
      include = [ "**/docs/**" ];
      # /docs/next is the same docs for the unreleased version
      exclude = [ "**/docs/next/**" ];
    };
    # the skinning engine: the wiki's skin-development category (99 pages,
    # all linked from the start page), then what they link to. the exclude
    # keeps wiki navigation and the other categories out
    kodi = {
      url = "https://kodi.wiki/view/Category:Skin_development";
      pages = 150;
      scope = "hostname";
      include = [ "**/view/**" ];
      exclude = [
        "/^https:\\/\\/kodi\\.wiki\\/view\\/(Special:|Main_Page|Development|Talk:|User:|File:|MediaWiki:|Template:|Help:|Category:)/"
      ];
    };
  };

  # one line per library above: what it holds, for an agent choosing a name
  descriptions = {
    anki = "Anki manual (ankitects/anki-manual)";
    ansible = "Ansible user documentation (no contributor or plugin-dev guides)";
    bash = "Bash manual (devdocs)";
    ccusage = "ccusage user guide";
    disko = "disko documentation";
    docker = "Docker docs (devdocs)";
    docs-mcp = "documentation of the docs-mcp-server itself";
    git = "Git documentation (devdocs)";
    go-std = "Go standard library (devdocs)";
    home-manager = "Home Manager manual";
    hyprland = "Hyprland wiki";
    i3 = "i3 window manager users guide";
    jq = "jq manual (devdocs)";
    kodi = "Kodi wiki, skin-development category pages";
    kodi-skin = "the skin being developed in Luvrok/kodi (skin-gruvbox XML)";
    linux = "kernel docs: admin-guide, networking, filesystems only";
    llama-cpp = "llama.cpp docs";
    llama-swap = "llama-swap docs and its config.example.yaml reference";
    lua = "Lua 5.5 reference (devdocs)";
    mpv = "mpv manual (master)";
    nginx = "nginx documentation (devdocs)";
    nix-dev = "nix.dev tutorials and guides";
    nix-manual = "Nix manual: language and CLI (no release notes)";
    nixos-manual = "NixOS manual chapters (no options list; options go to the nixos MCP)";
    nixpkgs-manual = "nixpkgs manual: builders, fetchers, overrides";
    opencode = "OpenCode docs (English source, no translations)";
    openwrt = "OpenWrt wiki and source repos, chunked-reference pages only";
    pi = "pi coding agent docs";
    pipewire = "PipeWire config documentation (subset)";
    postgresql = "PostgreSQL 19 docs (devdocs)";
    python = "Python 3.14 documentation (devdocs)";
    quickshell = "Quickshell source docs (src tree)";
    redis = "Redis documentation (devdocs)";
    sops-nix = "sops-nix module documentation";
    sqlite = "SQLite documentation (devdocs)";
    systemd = "systemd man pages, latest (no sd_* C API pages)";
    xray = "Xray core documentation (English)";
    yazi = "Yazi documentation (no /docs/next)";
    zapret = "zapret docs and txt notes";
    zapret2 = "zapret2 docs and txt notes";
    zsh = "Zsh manual (devdocs)";
  };
}
