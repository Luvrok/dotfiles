# docs-mcp-server: docs in a sqlite index, read-only search over MCP for pi
# (modules/home/programs/pi, opencode). the docs are in sources.nix, the
# manual update from the bar (../mcp-update) scrapes them with the cli on the
# gpu. vectors come from llama-swap's embed (CPU) for searches. a library
# queued by hand (root) in /var/lib/docs-mcp-queue is scraped the same way
# (queue.sh, driven by ../mcp-update); the queue is root-only and its units
# are not auto-enabled — agents cannot queue or scrape at all, they only
# propose a library to the user, who decides if and when it is added
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.dotfiles.docs-mcp;
  port = 6280;
  dataDir = "/var/lib/docs-mcp";
  # no latest, a new release can migrate the db
  image = "ghcr.io/arabold/docs-mcp-server:3.3.0";
  llamaSwap = "http://127.0.0.1:${toString config.services.llama-swap.port}";
  # an alias of embed in llama-swap/config.yaml. docs-mcp keys its index on
  # this name, so a new embedding model or quant gets a new name there and
  # here, else old and new vectors would mix
  embeddingModel = "embeddinggemma-2-bf16";
  proxy = "http://127.0.0.1:10808";
  sources = import ./sources.nix { inherit pkgs config; };
  # what each library holds, told to every MCP client in the server
  # instructions below; kept out of the entries so a rewording never changes
  # a scrape key (the assertion further down keeps it covering every name)
  descriptions = sources.descriptions or { };
  # devdocs and local sources are copied here as plain html first
  filesDir = "/var/lib/docs-mcp-sync/files";
  filesMount = "/sources";
  podman = lib.getExe config.virtualisation.podman.package;

  configFile = (pkgs.formats.json { }).generate "docs-mcp.json" {
    # configured instructions replace the built-in ones, so the tool
    # semantics stay spelled out here, followed by the library list a
    # search has to pick a name from
    server.instructions = ''
      This server indexes software documentation. Use this index before context7, web search or memory for any library, CLI, API, config or error question or code, even when the answer seems known: call list_libraries first in a session to see the live names. Tools: search_docs needs a library name exactly as listed and accepts version as an exact version or an X-range (omitted means the newest); read_page reads a whole page by its search-result URL; list_pages lists a library's indexed pages; find_version resolves a version pattern; fetch_url fetches one live http(s) page as markdown without indexing it, private and loopback addresses refused — use it for a documentation page that is not indexed.
      Indexed libraries (name — what it holds):
      ${lib.concatStringsSep "\n" (lib.mapAttrsToList (n: d: "- ${n} — ${d}") descriptions)}
      A name not in this list is not indexed: tell the user the name and URL that could be added to this index, and leave the decision to him — indexing is manual and yours to do, never the client's. Use fetch_url in the meantime, and do not guess a similar name.
    '';
    app = {
      telemetryEnabled = false; # posthog is on by default
      inherit embeddingModel;
    };
    scraper.security.fileAccess.allowedRoots = [ filesMount ];
    # embed is one cpu llama-server, notes-mcp and pi-memory use it too.
    # 100 chunks/50k chars per request is minutes of cpu and starves a
    # search or the notes sync, so the batches stay small
    embeddings = {
      requestTimeoutMs = 600000;
      batchSize = 8;
      batchChars = 4000;
    };
  };

  environment = {
    # full names: the image sets HOST=0.0.0.0 and PORT, aliases beat the config file
    DOCS_MCP_SERVER_HOST = "127.0.0.1";
    DOCS_MCP_SERVER_PORTS_MCP = toString port;
    DOCS_MCP_CONFIG = "/etc/docs-mcp/config.json";
    OPENAI_API_BASE = "${llamaSwap}/v1";
    OPENAI_API_KEY = "none";
  }
  // lib.optionalAttrs (proxy != null) {
    # axios (all page fetches) reads these, llama-server stays direct
    HTTPS_PROXY = proxy;
    HTTP_PROXY = proxy;
    NO_PROXY = "127.0.0.1,localhost";
  };

  volumes = [
    "${dataDir}:/data"
    "${configFile}:/etc/docs-mcp/config.json:ro"
  ];

  # OPENAI_API_BASE stays out of the baked cli env: mcp-update points the
  # scrape at the gpu embed server, searches keep the cpu one
  cliEnvironment = removeAttrs environment [ "OPENAI_API_BASE" ];

  cliArgs = [
    "--network=host"
    "--memory=2g"
    "-v"
    "${filesDir}:${filesMount}:ro"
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

  # the cli in a throwaway container on the same store, it runs fine next to
  # the server. root only, like podman
  docs-mcp = pkgs.writeShellApplication {
    name = "docs-mcp";
    text = ''
      tty=()
      if [ -t 0 ] && [ -t 1 ]; then tty=(-it); fi
      # the update unit finds its container by this label when it stops
      label=()
      if [ -n "''${DOCS_MCP_UNIT:-}" ]; then label=(--label "docs-mcp-unit=$DOCS_MCP_UNIT"); fi
      api=''${OPENAI_API_BASE:-${llamaSwap}/v1}
      exec ${podman} run --rm --init "''${tty[@]}" "''${label[@]}" \
        -e LOG_LEVEL="''${LOG_LEVEL:-INFO}" ${lib.escapeShellArgs cliArgs} \
        -e "OPENAI_API_BASE=$api" ${image} "$@"
    '';
  };

  # a plain string is the short form of each kind's attrset
  github = lib.mapAttrs (_: s: if lib.isString s then { url = s; } else s) sources.github;
  local = lib.mapAttrs (_: s: if lib.isString s then { path = s; } else s) sources.local;
  web = lib.mapAttrs (_: s: if lib.isString s then { url = s; } else s) sources.web;

  # how each kind is scraped. the args are part of the key, so a change
  # here scrapes every source of that kind again
  fileArgs = name: [
    "file://${filesMount}/${name}"
    "--scrape-mode=fetch"
    # folders count as depth
    "--max-depth=50"
    "--max-pages=100000"
  ];
  # an include doesn't turn off docs-mcp's default excludes (changelogs,
  # tests, translations...), an exclude would replace them all
  docPatterns = [
    "**/*.md"
    "**/*.mdx"
    "**/*.rst"
  ];
  entries =
    lib.mapAttrsToList (name: slug: {
      kind = "devdocs";
      inherit name slug;
      args = fileArgs name;
    }) sources.devdocs
    ++ lib.mapAttrsToList (name: s: {
      kind = "local";
      inherit name;
      inherit (s) path;
      keep = s.keep or [ ];
      drop = s.drop or [ ];
      dedupe = s.dedupe or [ ];
      args = fileArgs name;
    }) local
    ++ lib.mapAttrsToList (name: s: {
      kind = "github";
      inherit name;
      # tree/<branch>/<dir> finds its files as blob/..., outside that dir,
      # and the default subpages scope would drop every one of them
      args = [
        s.url
        "--scope=hostname"
      ]
      ++ lib.optionals (s ? depth) [ "--max-depth=${toString s.depth}" ]
      ++ lib.concatMap (p: [ "--include-pattern=${p}" ]) (docPatterns ++ s.include or [ ])
      ++ lib.concatMap (p: [ "--exclude-pattern=${p}" ]) (s.exclude or [ ]);
    }) github
    ++ lib.mapAttrsToList (name: s: {
      kind = "web";
      inherit name;
      args = [
        s.url
        "--scrape-mode=fetch"
        "--max-pages=${toString (s.pages or 1)}"
      ]
      ++ lib.optionals (s ? scope) [ "--scope=${s.scope}" ]
      ++ lib.concatMap (p: [ "--include-pattern=${p}" ]) (s.include or [ ])
      ++ lib.concatMap (p: [ "--exclude-pattern=${p}" ]) (s.exclude or [ ]);
    }) web;

  sourcesJson = pkgs.writeText "docs-mcp-sources.json" (
    builtins.toJSON (
      # devdocs adds its own mtime to the key at sync time, local changes
      # with the store path
      map (e: e // { key = builtins.hashString "sha256" (builtins.toJSON e); }) entries
    )
  );
  # the check compares this to the key written by the last successful update
  sourcesKey = builtins.hashString "sha256" (builtins.toJSON entries);

  sync = pkgs.writeShellApplication {
    name = "docs-mcp-sync";
    runtimeInputs = [
      docs-mcp
      pkgs.curl
      pkgs.gnutar
      pkgs.gzip
      pkgs.jq
      pkgs.python3
      pkgs.util-linux
    ];
    text = builtins.readFile ./sync.sh;
  };

  # the queued-library worker (queue.sh); ../mcp-update runs it on the GPU
  # embed under the update lock, from a path unit (now/) and an hourly timer
  # (now/ + pending/)
  queue = pkgs.writeShellApplication {
    name = "docs-mcp-queue";
    runtimeInputs = [
      docs-mcp
      pkgs.coreutils
      pkgs.jq
    ];
    text = builtins.readFile ./queue.sh;
  };

in
{
  options.dotfiles.docs-mcp = {
    enable = lib.mkEnableOption "the local docs index for the agents";
    # for ../mcp-update, the manual update from the bar
    sync = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      internal = true;
    };
    # for ../mcp-update, the queued-library worker (queue.sh)
    queue = lib.mkOption {
      type = lib.types.nullOr lib.types.package;
      default = null;
      internal = true;
    };
    sourcesJson = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
    };
    sourcesKey = lib.mkOption {
      type = lib.types.str;
      default = "";
      internal = true;
    };
    filesDir = lib.mkOption {
      type = lib.types.str;
      default = "";
      internal = true;
    };
    dedupe = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = null;
      internal = true;
    };
    proxy = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      internal = true;
    };
  };

  config = lib.mkIf cfg.enable {
    dotfiles.docs-mcp = {
      sync = sync;
      queue = queue;
      inherit sourcesKey filesDir;
      sourcesJson = "${sourcesJson}";
      dedupe = ./dedupe.py;
      inherit proxy;
    };

    assertions = [
      {
        assertion = lib.allUnique (map (e: e.name) entries);
        message = "docs-mcp/sources.nix: names must be unique";
      }
      {
        assertion = lib.all (
          e: lib.all (d: !lib.hasInfix ".." d) ((e.drop or [ ]) ++ (e.keep or [ ]))
        ) entries;
        message = "docs-mcp/sources.nix: drop/keep paths stay inside the source";
      }
      {
        assertion =
          lib.all (e: builtins.hasAttr e.name descriptions) entries
          && lib.length (lib.attrNames descriptions) == lib.length entries;
        message = "docs-mcp/sources.nix: descriptions must cover every library name exactly";
      }
    ];

    # the image runs as uid 1000
    systemd.tmpfiles.rules = [
      "d ${dataDir} 0750 1000 1000 -"
      # the cli mounts it, so it has to exist before the first sync
      "d ${filesDir} 0755 root root -"
      # root-only, all of it: agents run as the desktop user and must not
      # be able to queue or scrape anything — a missing library is only
      # ever proposed to the user in chat, and queue files are written by
      # hand with root. this also keeps the worker's log redirects and
      # record moves from ever following a planted symlink
      "d /var/lib/docs-mcp-queue 0755 root root -"
      "d /var/lib/docs-mcp-queue/now 0755 root root -"
      "d /var/lib/docs-mcp-queue/pending 0755 root root -"
      "d /var/lib/docs-mcp-queue/running 0755 root root -"
      "d /var/lib/docs-mcp-queue/done 0755 root root -"
      "d /var/lib/docs-mcp-queue/failed 0755 root root -"
    ];

    environment.systemPackages = [ docs-mcp ];

    virtualisation.oci-containers.containers.docs-mcp = {
      inherit image environment volumes;
      # only /mcp, no web ui or api. read-only: search tools only, an agent
      # can't start a scrape, and the server runs no jobs
      cmd = [
        "mcp"
        "--read-only"
      ];
      extraOptions = [
        "--network=host"
        "--memory=1g"
        # node is pid 1 in the image and ignores SIGTERM, catatonit passes it on
        "--init"
      ];
    };

    systemd.services.podman-docs-mcp = {
      wants = [ "llama-swap.service" ];
      after = [ "llama-swap.service" ];
      # the first start asks the model for its vector size. this loads embed
      # if it's down and waits for its llama-server
      serviceConfig.ExecStartPre = lib.mkAfter [
        "${lib.getExe pkgs.curl} -sf -o /dev/null --retry 30 --retry-delay 2 --retry-all-errors ${llamaSwap}/upstream/${embeddingModel}/health"
      ];
    };

  };
}
