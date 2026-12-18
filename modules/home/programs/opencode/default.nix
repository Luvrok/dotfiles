{
  config,
  pkgs,
  lib,
  osConfig,
  ...
}:
let
  # all of opencode through xray (127.0.0.1:10808): gemini answers "user
  # location is not supported" to a direct request. its bash commands get
  # the same env, as pi's shellCommandPrefix. loopback stays direct for docs
  # and searxng. lsp servers and formatters come from modules/nixos/desktop/packages.nix, a
  # downloaded binary doesn't run on nixos
  proxy = "http://127.0.0.1:10808";
  noProxy = "localhost,127.0.0.1,::1";
  proxyFlags = lib.concatMapStringsSep " " (v: "--set ${v} ${proxy}") [
    "http_proxy"
    "https_proxy"
    "HTTP_PROXY"
    "HTTPS_PROXY"
    "ALL_PROXY"
    "all_proxy"
  ];
  # serena only enables the main language when it auto-creates a project.
  # this wrapper pre-creates the project with every installed language server
  # the first time opencode opens a git repo, so new repos get the full set.
  serenaLanguages = [
    "python_basedpyright"
    "go"
    "typescript"
    "cpp"
    "nix"
    "bash"
    "lua"
    "qml"
    "rust"
    "markdown"
    "toml"
    "yaml"
    "json"
    "html"
    "scss"
    "latex"
  ];
  serenaWrapper = pkgs.writeShellApplication {
    name = "serena";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.git
    ];
    text = ''
      real=${pkgs.serena}/bin/serena
      if [ "''${1:-}" = "start-mcp-server" ]; then
        root="$(git rev-parse --show-toplevel 2>/dev/null || true)"
        if [ -n "$root" ]; then
          project_yml="$HOME/.local/state/serena/projects/$(basename "$root")/.serena/project.yml"
          if [ ! -f "$project_yml" ]; then
            "$real" project create \
              ${lib.concatMapStringsSep " \\\n              " (l: "--ls ${l}") serenaLanguages} \
              "$root" >/dev/null 2>&1 || true
          fi
        fi
      fi
      exec "$real" "$@"
    '';
  };

  # serena downloads texlab itself (no ls_path support for latex); point the
  # path it checks at a wrapper around the system texlab. the directory holds
  # solidlsp's pinned TEXLAB_VERSION, bump it when a serena update moves it.
  texlabShim = pkgs.writeShellScript "texlab" ''
    exec /run/current-system/sw/bin/texlab "$@"
  '';

  wrap =
    binary: package:
    pkgs.symlinkJoin {
      name = "${binary}-wrapped";
      paths = [ package ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram $out/bin/${binary} \
          ${proxyFlags} \
          --set no_proxy ${noProxy} \
          --set NO_PROXY ${noProxy} \
          --set NODE_USE_ENV_PROXY 1 \
          --set OPENCODE_DISABLE_LSP_DOWNLOAD true \
          --prefix PATH : ${
            lib.makeBinPath [
              pkgs.mcp-searxng
              serenaWrapper
              pkgs.gopls
              pkgs.lua-language-server
              pkgs.shellcheck
            ]
          }
      '';
    };
  opencode = wrap "opencode" pkgs.opencode;
  # the desktop bundles its own copy of the cli and runs that, not the one in
  # PATH: the child inherits the env of the app, so the proxy and PATH go on
  # the app. the config, the skills, the sessions and the mcp servers are the
  # same files as the tui's, only cli.json (themes, keybinds) stays terminal
  opencode-desktop = wrap "opencode-desktop" pkgs.opencode-desktop;

  # keys from modules/nixos/opencode-keys.nix. opencode reads the files
  # itself, they are not in its env, so the agent's commands don't get them
  keys = lib.filterAttrs (n: _: lib.hasPrefix "opencode/" n) (osConfig.sops.secrets or { });
  # context7 is an mcp server, not a provider: its key goes in a header below
  providers = lib.mapAttrs' (
    n: s: lib.nameValuePair (lib.removePrefix "opencode/" n) { settings.apiKey = "{file:${s.path}}"; }
  ) (lib.filterAttrs (n: _: n != "opencode/context7") keys);
  # context7 without a key works too, on the free limit
  mcpHeaders = lib.optionalAttrs (keys ? "opencode/context7") {
    context7.headers.CONTEXT7_API_KEY = "{file:${keys."opencode/context7".path}}";
  };

  # serena reads its own config and writes its project list and auth secret
  # back, so the live file is a writable copy seeded once on first activation
  serenaConfig = pkgs.writeText "serena_config.yml" (
    lib.replaceStrings [ "@projects@" ] [ "${config.home.homeDirectory}/.local/state/serena/projects" ]
      (builtins.readFile ./serena_config.template.yml)
  );

  # jq, not toJSON: nix sorts the keys, the permission rules are last-match-wins.
  # the keys go next to the provider opencode.json has (llama-swap), a
  # provider in both gets both
  settings = pkgs.runCommand "opencode.json" { nativeBuildInputs = [ pkgs.jq ]; } ''
    jq --argjson p ${lib.escapeShellArg (builtins.toJSON providers)} \
      --argjson m ${lib.escapeShellArg (builtins.toJSON mcpHeaders)} \
      --arg s ${serenaWrapper}/bin/serena \
      '.providers = ((.providers // {}) * $p) | .mcp = ((.mcp // {}) * $m) | .mcp.servers.serena.command[0] = $s | del(._comment)' \
      ${./opencode.json} > $out
  '';
in
{
  # the app only where there is a session to show it in
  home.packages = [
    opencode
  ]
  ++ lib.optional (osConfig.dotfiles.hyprland.enable or false) opencode-desktop;

  home.activation.serenaConfig = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
    if [ ! -e "$HOME/.serena/serena_config.yml" ]; then
      run install -d -m 0700 "$HOME/.serena"
      run install -m 0600 ${serenaConfig} "$HOME/.serena/serena_config.yml"
    fi
    texlab_dir="$HOME/.serena/language_servers/static/TexlabLanguageServer/texlab-5.25.1"
    run install -d -m 0700 "$texlab_dir"
    run install -m 0755 ${texlabShim} "$texlab_dir/texlab"
  '';

  # store files: opencode keeps its state in ~/.local/state/opencode, the
  # config stays read-only, so the agent can't rewrite its own policy
  xdg.configFile = {
    "opencode/opencode.json".source = settings;
    # a transparent built-in theme (the same orange palette, clear background
    # and panels), so the editor's right-side terminal lets the desktop show
    "opencode/cli.json".source = ./cli.json;
    "opencode/skills/notes".source = ./skills/notes;
    "opencode/skills/obsidian".source = ./skills/obsidian;
    "opencode/skills/docs".source = ./skills/docs;
    "opencode/skills/deep-research".source = ./skills/deep-research;
    "opencode/skills/news".source = ./skills/news;
    "opencode/skills/letterboxd".source = ./skills/letterboxd;
    "opencode/skills/debugging".source = ./skills/debugging;
    "opencode/skills/verify".source = ./skills/verify;
    "opencode/skills/effectcraft-motion".source = ./skills/effectcraft-motion;
    "opencode/skills/craft-design".source = ./skills/craft-design;
    "opencode/skills/figcraft-design".source = ./skills/figcraft-design;
    "opencode/skills/plan".source = ./skills/plan;
    "opencode/skills/wiki".source = ./skills/wiki;
    "opencode/skills/memory".source = ./skills/memory;
    "opencode/skills/qwen-generate".source = ./skills/qwen-generate;
    "opencode/skills/learning".source = ./skills/learning;
    "opencode/skills/web-screenshot".source = ./skills/web-screenshot;
    "opencode/skills/electron-app".source = ./skills/electron-app;
    "opencode/skills/web-diagrams".source = ./skills/web-diagrams;
    "opencode/AGENTS.md".source = ./AGENTS.md;
    "opencode/commands".source = ./commands;
    # a notification when a permission rule says "ask"
    "opencode/plugins/notify.js".source = ./notify.js;
    # keep Serena first for code in the prompt and near the native tools
    "opencode/plugins/serena-hint.js".source = ./serena-hint.js;
  };
}
