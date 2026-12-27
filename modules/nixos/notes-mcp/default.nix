# notes-mcp: the obsidian vault in its own docs-mcp-server, apart from the
# docs index (../docs-mcp): its own container, port and database, the same
# image and the same vectors from llama-swap's embed (embeddinggemma-2, on
# the cpu). read-only search over MCP for pi (modules/home/programs/pi).
# the vault is scraped as libraries: a full scrape when a library's args
# change, else a refresh that skips unchanged notes. the sync runs by hand
# from the bar's notes button (../mcp-update), on the gpu.
# needs llama-swap, so a desktop host (modules/nixos/desktop)
{
  config,
  lib,
  pkgs,
  username,
  ...
}:

let
  cfg = config.dotfiles.notes-mcp;
  port = 6281;
  dataDir = "/var/lib/notes-mcp";
  vault = "/home/${username}/HOME/wizzard/Holocron";
  # the vault inside the containers
  mount = "/notes";
  # the same as ../docs-mcp, no latest: a new release can migrate the db
  image = "ghcr.io/arabold/docs-mcp-server:3.3.0";
  llamaSwap = "http://127.0.0.1:${toString config.services.llama-swap.port}";
  # an alias of embed in llama-swap/config.yaml, the index is keyed on it
  embeddingModel = "embeddinggemma-2-bf16";
  podman = lib.getExe config.virtualisation.podman.package;

  configFile = (pkgs.formats.json { }).generate "notes-mcp.json" {
    # docs-mcp-server calls itself documentation search by default; this
    # instance indexes the vault, so the MCP client must be told that.
    server = {
      name = "notes-mcp";
      title = "Obsidian vault notes";
      instructions = ''
        This server indexes the user's Obsidian vault, not software documentation.
        Libraries: notes (all vault notes), self (memory/MEMORY.md, memory/long, memory/journal), wiki (memory/wiki).
        Use search_docs with library notes, self or wiki, then read_page to read a whole note.
        The index refreshes when the bar's notes button runs the update; a note written just now is read by path, not search.
        Tool descriptions mention documentation because of the underlying engine; here the pages are notes.
      '';
    };
    app = {
      telemetryEnabled = false;
      inherit embeddingModel;
    };
    scraper.security.fileAccess.allowedRoots = [ mount ];
    # embed is one cpu llama-server, docs-mcp and pi-memory use it too.
    # small batches keep a search from waiting minutes behind a docs scrape
    embeddings = {
      requestTimeoutMs = 600000;
      batchSize = 8;
      batchChars = 4000;
    };
  };

  # the same proxy as ../docs-mcp: fetch_url pages leave through xray,
  # loopback (llama-swap, the vault mount) stays direct
  proxy = "http://127.0.0.1:10808";

  environment = {
    DOCS_MCP_SERVER_HOST = "127.0.0.1";
    DOCS_MCP_SERVER_PORTS_MCP = toString port;
    DOCS_MCP_CONFIG = "/etc/docs-mcp/config.json";
    OPENAI_API_BASE = "${llamaSwap}/v1";
    OPENAI_API_KEY = "none";
  }
  // lib.optionalAttrs (proxy != null) {
    HTTPS_PROXY = proxy;
    HTTP_PROXY = proxy;
    NO_PROXY = "127.0.0.1,localhost";
  };

  # the server too: read_page may read a note from its file:// url
  volumes = [
    "${dataDir}:/data"
    "${configFile}:/etc/docs-mcp/config.json:ro"
    "${vault}:${mount}:ro"
  ];

  # notes only, nothing of obsidian's own. an exclude replaces docs-mcp's
  # default ones (changelogs, tests, archive...), they'd drop real notes.
  # no include: docs-mcp filters the folders it walks with it too, **/*.md
  # left it at the vault's root. so every name with an extension but .md
  # is out (pictures, pdfs, canvases), folders have none. a regex is only
  # one between slashes, no flags after them. hidden files and folders
  # (.obsidian, .trash, .anything) docs-mcp skips by itself, includeHidden
  # is off by default
  commonArgs = [
    "--scrape-mode=fetch"
    "--max-depth=50"
    "--max-pages=100000"
    "--exclude-pattern=/\\.(?!md$)[A-Za-z0-9]{1,8}$/"
    "--exclude-pattern=**/copilot"
    "--exclude-pattern=**/copilot/**"
    "--exclude-pattern=**/_meta"
    "--exclude-pattern=**/_meta/**"
  ];

  # docs-mcp scopes a search by library and never by path, so what has to rank
  # on its own gets its own library: notes are the human's notes, self is
  # memory/ (the agent's memory and journal), wiki is the wiki the agent keeps
  argsFor = sub: extra: [ "file://${mount}${sub}" ] ++ commonArgs ++ extra;

  libraries = {
    notes = argsFor "" [
      # memory/ has its own library, a note would compete with a memory page
      "--exclude-pattern=**/memory"
      "--exclude-pattern=**/memory/**"
      # the template is not a note
      "--exclude-pattern=**/8-templates"
      "--exclude-pattern=**/8-templates/**"
    ];
    self = argsFor "/memory" [
      "--exclude-pattern=**/wiki"
      "--exclude-pattern=**/wiki/**"
    ];
    wiki = argsFor "/memory/wiki" [
      # generated on every join, read by path, not worth re-embedding
      "--exclude-pattern=**/index.md"
    ];
  };
  # per library, so changing the wiki leaves the notes index alone
  keys = lib.mapAttrs (_: args: builtins.hashString "sha256" (builtins.toJSON args)) libraries;
  librariesKey = builtins.hashString "sha256" (builtins.toJSON libraries);

  # the same hash the check and the sync use; the check lights the bar button
  # when the vault or the library args changed since the last successful sync
  vaultHash = pkgs.writeShellApplication {
    name = "notes-vault-hash";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.findutils
    ];
    text = ''
      find ${lib.escapeShellArg vault} -type f -name '*.md' \
        -not -path '*/.obsidian/*' \
        -not -path '*/.trash/*' \
        -not -path '*/_meta/*' \
        -not -path '*/8-templates/*' \
        -print0 | sort -z | xargs -0 -r sha256sum | sha256sum | cut -d' ' -f1
    '';
  };

  # OPENAI_API_BASE stays out of the baked cli env: mcp-update points the
  # sync at the gpu embed server, searches keep the cpu one
  cliEnvironment = removeAttrs environment [ "OPENAI_API_BASE" ];

  cliArgs = [
    "--network=host"
    "--memory=2g"
  ]
  ++ lib.concatLists (
    lib.mapAttrsToList (k: v: [
      "-e"
      "${k}=${v}"
    ]) cliEnvironment
  )
  ++ lib.concatMap (v: [
    "-v"
    v
  ]) volumes;

  # the cli in a throwaway container on the same store, root only like podman
  notes-mcp = pkgs.writeShellApplication {
    name = "notes-mcp";
    text = ''
      tty=()
      if [ -t 0 ] && [ -t 1 ]; then tty=(-it); fi
      api=''${OPENAI_API_BASE:-${llamaSwap}/v1}
      exec ${podman} run --rm --init "''${tty[@]}" --label notes-mcp-unit=notes-mcp-sync \
        -e LOG_LEVEL="''${LOG_LEVEL:-INFO}" ${lib.escapeShellArgs cliArgs} \
        -e "OPENAI_API_BASE=$api" ${image} "$@"
    '';
  };

  syncSteps = lib.concatStringsSep "\n" (
    lib.mapAttrsToList (
      name: args: "sync_one ${name} ${keys.${name}} ${lib.escapeShellArgs args}"
    ) libraries
  );

  sync = pkgs.writeShellApplication {
    name = "notes-mcp-sync";
    runtimeInputs = [
      notes-mcp
      vaultHash
      pkgs.jq
      pkgs.coreutils
    ];
    text = ''
      dir=''${STATE_DIRECTORY:-/var/lib/notes-mcp-sync}
      state="$dir/keys"
      mkdir -p "$state"
      # before the scrape: an edit during the sync must leave the button on
      hash=$(${lib.getExe vaultHash})
      existing=$(LOG_LEVEL=ERROR notes-mcp list </dev/null | jq -r '.[].name')

      sync_one() {
        name=$1
        key=$2
        shift 2
        if grep -qxF "$name" <<<"$existing" && [ "$(cat "$state/$name" 2>/dev/null)" = "$key" ]; then
          echo "refreshing $name"
          notes-mcp refresh "$name" </dev/null
        else
          echo "scraping $name"
          notes-mcp scrape "$name" "$@" --replace </dev/null
          echo "$key" >"$state/$name"
        fi
      }

      ${syncSteps}

      # only a full pass updates the markers the bar's check reads
      printf '%s\n' "$hash" >"$dir/vault-hash"
      printf '%s\n' "''${MCP_LIBRARIES_KEY:-}" >"$dir/libraries-key"
    '';
  };
in
{
  options.dotfiles.notes-mcp = {
    enable = lib.mkEnableOption "the obsidian vault's mcp index";
    # for ../mcp-update, the manual update from the bar
    sync = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      internal = true;
    };
    vaultHash = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      internal = true;
    };
    librariesKey = lib.mkOption {
      type = lib.types.str;
      default = "";
      internal = true;
    };
  };

  config = lib.mkIf cfg.enable {
    dotfiles.notes-mcp = {
      sync = sync;
      inherit vaultHash librariesKey;
    };

    # the image runs as uid 1000, the vault's owner reads it the same
    systemd.tmpfiles.rules = [ "d ${dataDir} 0750 1000 1000 -" ];

    environment.systemPackages = [ notes-mcp ];

    virtualisation.oci-containers.containers.notes-mcp = {
      inherit image environment volumes;
      # only /mcp, search tools only, an agent can't start a scrape
      cmd = [
        "mcp"
        "--read-only"
      ];
      extraOptions = [
        "--network=host"
        "--memory=1g"
        "--init"
      ];
    };

    systemd.services.podman-notes-mcp = {
      wants = [ "llama-swap.service" ];
      after = [ "llama-swap.service" ];
      # the first start asks embed for its vector size, this waits for it
      serviceConfig.ExecStartPre = lib.mkAfter [
        "${lib.getExe pkgs.curl} -sf -o /dev/null --retry 30 --retry-delay 2 --retry-all-errors ${llamaSwap}/upstream/${embeddingModel}/health"
      ];
    };
  };
}
