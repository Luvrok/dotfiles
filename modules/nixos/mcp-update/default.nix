# the manual notes/docs index update: two bar buttons start these units,
# a click on docs syncs only the sources whose key changed, a right click
# also refreshes the unchanged github/web ones (upstream edits).
# the check keeps a button orange while its index is behind. the update runs
# on the gpu: llama-swap pauses the chat model after the current request
# finishes, llama-embed-gpu loads the same embeddinggemma with the same
# alias (the index is keyed on it), the sync writes the index, then the gpu
# stops and llama-swap resumes. searches keep the cpu embed and never wait
# for the update. the same machinery scrapes libraries queued by hand in
# /var/lib/docs-mcp-queue (../docs-mcp queue.sh). the queue units are
# deliberately not auto-enabled for now: an agent only asks the user before
# anything is queued, and the scrape runs when the user starts the queue
# service or timer himself — nothing launches it on its own.
{
  config,
  lib,
  pkgs,
  username,
  ...
}:

let
  cfg = config.dotfiles.mcp-update;
  notes = config.dotfiles.notes-mcp;
  docs = config.dotfiles.docs-mcp;
  port = 5801;
  llamaSwap = "http://127.0.0.1:${toString config.services.llama-swap.port}";
  model = "/var/lib/models/embeddinggemma-2/embeddinggemma-2-BF16.gguf";
  notesState = "/var/lib/notes-mcp-sync";
  docsState = "/var/lib/docs-mcp-sync";
  podman = lib.getExe config.virtualisation.podman.package;
  week = 7 * 24 * 60 * 60;
  # the units below read these packages, so only wire them up when both
  # indexes are on
  deps =
    notes.sync != null
    && notes.vaultHash != null
    && docs.sync != null
    && docs.queue != null
    && docs.sourcesJson != null
    && docs.dedupe != null;

  # the gpu twin of llama-swap's cpu embed. same gguf, same pooling, same
  # alias: docs-mcp stores the alias and must not see a new model
  gpuEmbed = pkgs.writeShellApplication {
    name = "llama-embed-gpu";
    runtimeInputs = [ pkgs.llama-cpp-rocm ];
    text = ''
      exec llama-server \
        --host 127.0.0.1 --port ${toString port} --threads 8 \
        -m ${model} \
        --embeddings --pooling mean --alias embeddinggemma-2-bf16 \
        -ngl 99 --ctx-size 8192 --batch-size 8192 --ubatch-size 8192
    '';
  };

  cleanup = pkgs.writeShellApplication {
    name = "mcp-update-cleanup";
    runtimeInputs = [
      pkgs.curl
      pkgs.findutils
      pkgs.systemd
    ];
    text = ''
      for label in notes-mcp-unit=notes-mcp-sync docs-mcp-unit=docs-mcp-refresh docs-mcp-unit=docs-mcp-queue; do
        ${podman} ps -q --filter "label=$label" | xargs -r ${podman} stop >/dev/null 2>&1 || true
      done
      systemctl stop llama-embed-gpu.service >/dev/null 2>&1 || true
      curl -sf -X POST ${llamaSwap}/api/models/resume >/dev/null 2>&1 || true
    '';
  };

  update = pkgs.writeShellApplication {
    name = "mcp-update";
    runtimeInputs = [
      pkgs.curl
      pkgs.jq
      pkgs.systemd
      pkgs.util-linux
      pkgs.coreutils
    ];
    text = ''
      mode=''${1:-}
      if [ "$mode" != notes ] && [ "$mode" != docs ] && [ "$mode" != docs-refresh ] && [ "$mode" != docs-queue ] && [ "$mode" != docs-queue-now ]; then
        echo "usage: mcp-update notes|docs|docs-refresh|docs-queue|docs-queue-now" >&2
        exit 2
      fi

      exec 9>/run/lock/mcp-update.lock
      if ! flock -n 9; then
        echo "another index update is running"
        exit 0
      fi

      trap '${lib.getExe cleanup}' EXIT
      trap 'exit 143' TERM INT

      # pause cancels an in-flight generation, so wait until the chat model
      # is idle for a few seconds before taking the gpu. tool calls leave
      # gaps between turns; the grace period avoids pausing in one
      idle=0
      for _ in $(seq 1 300); do
        busy=
        proxies=$(curl -sf --max-time 2 "${llamaSwap}/running" |
          jq -r '.running[]?.proxy // empty' 2>/dev/null || true)
        while IFS= read -r proxy; do
          [ -n "$proxy" ] || continue
          if curl -sf --max-time 2 "$proxy/slots" 2>/dev/null |
            jq -e 'any(.[]; .is_processing == true)' >/dev/null 2>&1; then
            busy=1
          fi
        done <<< "$proxies"
        if [ -n "$busy" ]; then
          idle=0
        else
          idle=$((idle + 1))
          if [ "$idle" -ge 3 ]; then
            break
          fi
        fi
        sleep 1
      done
      if [ "$idle" -lt 3 ]; then
        echo "llama-swap is busy, not pausing" >&2
        exit 1
      fi

      # the chat model holds the vram and its reload is the slow part of the
      # next turn. pause also rejects a stray request mid-update
      curl -sf -X POST ${llamaSwap}/api/models/pause
      systemctl start llama-embed-gpu.service

      ready=
      for _ in $(seq 1 60); do
        if curl -sf --max-time 2 http://127.0.0.1:${toString port}/health >/dev/null; then
          ready=1
          break
        fi
        sleep 1
      done
      if [ -z "$ready" ]; then
        echo "llama-embed-gpu did not come up" >&2
        exit 1
      fi

      export OPENAI_API_BASE=http://127.0.0.1:${toString port}/v1
      if [ "$mode" = notes ]; then
        ${lib.getExe notes.sync}
      elif [ "$mode" = docs-refresh ]; then
        ${lib.getExe docs.sync} ${lib.escapeShellArg docs.sourcesJson} refresh
      elif [ "$mode" = docs-queue ]; then
        ${lib.getExe docs.queue} /var/lib/docs-mcp-queue/now /var/lib/docs-mcp-queue/pending
      elif [ "$mode" = docs-queue-now ]; then
        ${lib.getExe docs.queue} /var/lib/docs-mcp-queue/now
      else
        ${lib.getExe docs.sync} ${lib.escapeShellArg docs.sourcesJson}
      fi

      # clear the buttons now, not on the next check
      systemctl start --no-block mcp-update-check.service
    '';
  };

  check = pkgs.writeShellApplication {
    name = "mcp-update-check";
    runtimeInputs = [ pkgs.coreutils ];
    text = ''
      notes=0
      hash=$(${lib.getExe notes.vaultHash} 2>/dev/null || true)
      if [ -z "$hash" ] || [ ! -f ${notesState}/vault-hash ] ||
        [ "$hash" != "$(cat ${notesState}/vault-hash)" ]; then
        notes=1
      fi
      if [ ! -f ${notesState}/libraries-key ] ||
        [ "$(cat ${notesState}/libraries-key)" != ${lib.escapeShellArg notes.librariesKey} ]; then
        notes=1
      fi

      docs=0
      now=$(date +%s)
      if [ ! -f ${docsState}/last-success ]; then
        docs=1
      else
        last=$(cat ${docsState}/last-success)
        if ! [[ "$last" =~ ^[0-9]+$ ]]; then
          docs=1
        elif [ $((now - last)) -ge ${toString week} ]; then
          docs=1
        fi
      fi
      if [ ! -f ${docsState}/sources-key ] ||
        [ "$(cat ${docsState}/sources-key)" != ${lib.escapeShellArg docs.sourcesKey} ]; then
        docs=1
      fi

      mkdir -p /run/mcp-update
      tmp=$(mktemp /run/mcp-update/state.XXXXXX)
      printf '{"notes":%s,"docs":%s,"checked":%s}\n' "$notes" "$docs" "$now" >"$tmp"
      chmod 0644 "$tmp"
      mv "$tmp" /run/mcp-update/state.json
    '';
  };
in
{
  options.dotfiles.mcp-update.enable = lib.mkEnableOption "the manual docs/notes index update from the bar";

  config = lib.mkMerge [
    {
      assertions = [
        {
          assertion = !cfg.enable || deps;
          message = "dotfiles.mcp-update needs dotfiles.notes-mcp and dotfiles.docs-mcp enabled";
        }
      ];
    }

    (lib.mkIf (cfg.enable && deps) {
      systemd.tmpfiles.rules = [ "d /run/mcp-update 0755 root root -" ];

      systemd.services.llama-embed-gpu = {
        description = "EmbeddingGemma 2 BF16 on the GPU for the manual index update";
        serviceConfig = {
          Type = "simple";
          ExecStart = lib.getExe gpuEmbed;
          DynamicUser = true;
          SupplementaryGroups = [
            "render"
            "video"
          ];
          Environment = [
            "HIP_VISIBLE_DEVICES=0"
            "GGML_VK_VISIBLE_DEVICES=0"
          ];
          PrivateTmp = true;
          ProtectSystem = "strict";
          ProtectHome = true;
          NoNewPrivileges = true;
          MemoryDenyWriteExecute = false;
          Restart = "no";
        };
      };

      systemd.services.notes-mcp-update = {
        description = "Refresh the notes-mcp index on the GPU";
        wants = [ "podman-notes-mcp.service" ];
        after = [ "podman-notes-mcp.service" ];
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe update} notes";
          StateDirectory = "notes-mcp-sync";
          KillMode = "mixed";
          TimeoutStartSec = "2h";
          Environment = [ "MCP_LIBRARIES_KEY=${notes.librariesKey}" ];
          ExecStopPost = "-${lib.getExe cleanup}";
          Nice = 10;
        };
      };

      systemd.services.docs-mcp-update = {
        description = "Refresh the docs-mcp index on the GPU";
        wants = [ "podman-docs-mcp.service" ];
        after = [
          "podman-docs-mcp.service"
          "xray.service"
        ];
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe update} docs";
          StateDirectory = "docs-mcp-sync";
          KillMode = "mixed";
          TimeoutStartSec = "2h";
          Environment = [
            "DOCS_MCP_UNIT=docs-mcp-refresh"
            "DOCS_MCP_FILES=${docs.filesDir}"
            "DOCS_MCP_DEDUPE=${docs.dedupe}"
            "MCP_SOURCES_KEY=${docs.sourcesKey}"
          ]
          ++ lib.optional (docs.proxy != null) "https_proxy=${docs.proxy}";
          ExecStopPost = "-${lib.getExe cleanup}";
          Nice = 10;
        };
      };

      # the docs button's right click: the sync above, plus a refresh of every
      # unchanged github/web source for upstream edits
      systemd.services.docs-mcp-refresh = {
        description = "Refresh the docs-mcp index against upstream on the GPU";
        wants = [ "podman-docs-mcp.service" ];
        after = [
          "podman-docs-mcp.service"
          "xray.service"
        ];
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe update} docs-refresh";
          StateDirectory = "docs-mcp-sync";
          KillMode = "mixed";
          TimeoutStartSec = "2h";
          Environment = [
            "DOCS_MCP_UNIT=docs-mcp-refresh"
            "DOCS_MCP_FILES=${docs.filesDir}"
            "DOCS_MCP_DEDUPE=${docs.dedupe}"
            "MCP_SOURCES_KEY=${docs.sourcesKey}"
          ]
          ++ lib.optional (docs.proxy != null) "https_proxy=${docs.proxy}";
          ExecStopPost = "-${lib.getExe cleanup}";
          Nice = 10;
        };
      };

      # queued libraries, hourly when started by hand: drains now/ and
      # pending/. not auto-enabled (no wantedBy on the timer) — for now an
      # agent only asks the user, and the user starts this himself.
      # ExecCondition keeps an empty queue from pausing llama-swap and
      # loading the GPU embed for nothing; no ExecStopPost here — the
      # update trap already cleans up once the lock is held, and a second
      # trigger that lost the lock must not stop the run that holds it
      systemd.services.docs-mcp-queue = {
        description = "Scrape libraries queued by agents into the docs index (GPU)";
        wants = [ "podman-docs-mcp.service" ];
        after = [
          "podman-docs-mcp.service"
          "xray.service"
        ];
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe update} docs-queue";
          ExecCondition = "${pkgs.bash}/bin/bash -c 'compgen -G \"/var/lib/docs-mcp-queue/now/*.json\" >/dev/null || compgen -G \"/var/lib/docs-mcp-queue/pending/*.json\" >/dev/null'";
          StateDirectory = "docs-mcp-sync";
          KillMode = "mixed";
          TimeoutStartSec = "2h";
          Environment = [
            "DOCS_MCP_UNIT=docs-mcp-queue"
          ]
          ++ lib.optional (docs.proxy != null) "https_proxy=${docs.proxy}";
          Nice = 10;
        };
      };

      systemd.timers.docs-mcp-queue = {
        timerConfig = {
          OnCalendar = "hourly";
          Persistent = true;
          Unit = "docs-mcp-queue.service";
        };
      };

      # queued libraries, right away when started by hand: drains now/
      # only. like the timer above it is not auto-enabled — nothing
      # launches a scrape on its own for now
      systemd.services.docs-mcp-queue-now = {
        description = "Scrape a library queued for immediate indexing (GPU)";
        wants = [ "podman-docs-mcp.service" ];
        after = [
          "podman-docs-mcp.service"
          "xray.service"
        ];
        restartIfChanged = false;
        serviceConfig = {
          Type = "oneshot";
          ExecStart = "${lib.getExe update} docs-queue-now";
          ExecCondition = "${pkgs.bash}/bin/bash -c 'compgen -G \"/var/lib/docs-mcp-queue/now/*.json\" >/dev/null'";
          StateDirectory = "docs-mcp-sync";
          KillMode = "mixed";
          TimeoutStartSec = "2h";
          Environment = [
            "DOCS_MCP_UNIT=docs-mcp-queue"
          ]
          ++ lib.optional (docs.proxy != null) "https_proxy=${docs.proxy}";
          Nice = 10;
        };
      };

      systemd.paths.docs-mcp-queue-now = {
        pathConfig = {
          PathChanged = "/var/lib/docs-mcp-queue/now";
          Unit = "docs-mcp-queue-now.service";
        };
      };

      systemd.services.mcp-update-check = {
        description = "Check whether the notes/docs indexes are behind";
        serviceConfig = {
          Type = "oneshot";
          ExecStart = lib.getExe check;
          Nice = 19;
          IOSchedulingClass = "idle";
        };
      };

      systemd.timers.mcp-update-check = {
        wantedBy = [ "timers.target" ];
        timerConfig = {
          OnActiveSec = "1min";
          OnUnitInactiveSec = "15min";
        };
      };

      # the bar starts the two update units without a password
      security.polkit.extraConfig = ''
        polkit.addRule(function(action, subject) {
          if (action.id == "org.freedesktop.systemd1.manage-units" &&
              subject.user == "${username}") {
            var unit = action.lookup("unit");
            var verb = action.lookup("verb");
            if ((unit == "notes-mcp-update.service" ||
                 unit == "docs-mcp-update.service" ||
                 unit == "docs-mcp-refresh.service") &&
                (verb == "start" || verb == "stop" || verb == "restart"))
              return polkit.Result.YES;
          }
        });
      '';
    })
  ];
}
