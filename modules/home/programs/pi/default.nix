{
  config,
  pkgs,
  lib,
  ...
}:
let
  # the same proxy as opencode: pi itself and its MCP children go through
  # xray; loopback stays direct
  proxy = "http://127.0.0.1:10808";
  noProxy = "localhost,127.0.0.1,::1";

  # npm prefix outside the read-only store and node for packages, no overlay so useGlobalPkgs works
  pi = pkgs.symlinkJoin {
    name = "pi-coding-agent-wrapped";
    paths = [ pkgs.pi-coding-agent ];
    nativeBuildInputs = [ pkgs.makeWrapper ];
    postBuild = ''
      wrapProgram $out/bin/pi \
        --set PI_TELEMETRY 0 \
        --set NPM_CONFIG_PREFIX ${config.xdg.dataHome}/pi/npm/ \
        --set http_proxy ${proxy} \
        --set https_proxy ${proxy} \
        --set HTTP_PROXY ${proxy} \
        --set HTTPS_PROXY ${proxy} \
        --set ALL_PROXY ${proxy} \
        --set all_proxy ${proxy} \
        --set no_proxy ${noProxy} \
        --set NO_PROXY ${noProxy} \
        --set NODE_USE_ENV_PROXY 1 \
        --prefix PATH : ${
          lib.makeBinPath [
            pkgs.nodejs_latest
            pkgs.mcp-nixos
          ]
        }
    '';
  };
in
{
  home.packages = [
    pi
    pkgs.python3Packages.huggingface-hub
  ];

  # contextWindow in models.json repeats --ctx-size from
  # modules/nixos/llama-swap/config.yaml, change both. the packages in
  # settings.json are pinned: extensions run with the user's rights
  home.file = {
    ".pi/agent/models.json".source = ./models.json;
    ".pi/agent/AGENTS.md".source = ./AGENTS.md;
    ".pi/web-search.json".source = ./web-search.json;
    ".pi/agent/extensions/pi-permission-system/config.json".source =
      ./extensions/pi-permission-system/config.json;
    # notify-send on permission asks, ask_user_question and agent_settled
    ".pi/agent/extensions/notify.ts".source = ./extensions/notify.ts;
    ".pi/agent/prompts".source = ./prompts;
    # one copy serves both harnesses where the difference was only tool
    # naming (the skills use the servers' own tool names; AGENTS.md carries
    # each harness's prefix): those link straight to the opencode copies.
    # adapted pi copies stay only where tool availability or behaviour
    # really differs: deep-research (pi-web-access modes), effectcraft-motion
    # (codemode call snippets), electron-app and web-screenshot (pi exposes
    # a subset of the tools), news (scratch directory)
    ".pi/agent/skills/craft-design".source = ../opencode/skills/craft-design;
    ".pi/agent/skills/deep-research".source = ./skills/deep-research;
    ".pi/agent/skills/docs".source = ../opencode/skills/docs;
    ".pi/agent/skills/effectcraft-motion".source = ./skills/effectcraft-motion;
    ".pi/agent/skills/electron-app".source = ./skills/electron-app;
    ".pi/agent/skills/figcraft-design".source = ../opencode/skills/figcraft-design;
    ".pi/agent/skills/learning".source = ../opencode/skills/learning;
    ".pi/agent/skills/news".source = ./skills/news;
    ".pi/agent/skills/notes".source = ../opencode/skills/notes;
    ".pi/agent/skills/obsidian".source = ../opencode/skills/obsidian;
    ".pi/agent/skills/qwen-generate".source = ../opencode/skills/qwen-generate;
    ".pi/agent/skills/web-diagrams".source = ../opencode/skills/web-diagrams;
    ".pi/agent/skills/web-screenshot".source = ./skills/web-screenshot;
    ".pi/agent/skills/debugging".source = ../opencode/skills/debugging;
    ".pi/agent/skills/letterboxd".source = ../opencode/skills/letterboxd;
    ".pi/agent/skills/memory".source = ../opencode/skills/memory;
    ".pi/agent/skills/plan".source = ../opencode/skills/plan;
    ".pi/agent/skills/facts".source = ../opencode/skills/facts;
    ".pi/agent/skills/psychologist".source = ../opencode/skills/psychologist;
    ".pi/agent/skills/verify".source = ../opencode/skills/verify;
    ".pi/agent/skills/wiki".source = ../opencode/skills/wiki;
    ".pi/agent/skills/reverse-image".source = ../opencode/skills/reverse-image;
  };

  # pi writes these itself (/model, /thinking, /mcp, lastChangelogVersion),
  # so they are copies, not store links. every switch puts the repo's back
  home.activation.piConfig = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    run mkdir -p "$HOME/.pi/agent"
    for f in settings.json mcp.json; do
      run rm -f "$HOME/.pi/agent/$f"
    done
    run install -m 644 ${./settings.json} "$HOME/.pi/agent/settings.json"
    run install -m 644 ${./mcp.json} "$HOME/.pi/agent/mcp.json"
  '';
}
