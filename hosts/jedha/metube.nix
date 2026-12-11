{
  config,
  lib,
  pkgs,
  ...
}:

let
  inbox = "/var/lib/media/inbox";
  image = "ghcr.io/alexta69/metube:latest";
  uid = toString config.users.users.metube.uid;
  proxyUrl = "http://127.0.0.1:10808";

  # youtube goes direct through zapret on the host; this per-download preset is
  # for the tracks that are not available from a russian ip
  ytdlPresets = pkgs.writeText "metube-ytdl-presets.json" (
    builtins.toJSON {
      proxy = {
        proxy = proxyUrl;
      };
    }
  );

  # yt-dlp breaks when youtube changes the player and the image only updates
  # on a unit restart; pull daily and restart only when the digest changed
  metubeRefresh = pkgs.writeShellApplication {
    name = "metube-refresh";
    runtimeInputs = [
      pkgs.podman
      pkgs.systemd
    ];
    text = ''
      old=$(podman image inspect --format '{{.Id}}' ${image} 2>/dev/null || true)
      podman pull --quiet ${image} >/dev/null
      new=$(podman image inspect --format '{{.Id}}' ${image})
      if [ "$old" != "$new" ]; then
        systemctl restart podman-metube.service
      fi
    '';
  };

  ytdlOptions = pkgs.writeText "metube-ytdl-options.json" (
    builtins.toJSON {
      postprocessors = [
        {
          key = "Exec";
          when = "after_move";
          exec_cmd = ''curl -fsS -X POST -H "X-API-Key: $BETANIN_API_KEY" --data-urlencode both=%(filepath)q http://127.0.0.1:9393/api/torrents'';
        }
      ];
    }
  );
in
{
  users.users.metube = {
    isSystemUser = true;
    uid = 8081;
    group = "media";
  };

  systemd.tmpfiles.rules = [
    "d ${inbox} 2775 metube media -"
    "d /var/lib/metube 0750 metube media -"
  ];

  sops.templates."metube-env".content = ''
    BETANIN_API_KEY=${config.sops.placeholder.betanin_api_key}
  '';

  virtualisation.oci-containers.containers.metube = {
    inherit image;
    pull = "newer";
    extraOptions = [ "--network=host" ];
    environmentFiles = [ config.sops.templates."metube-env".path ];

    environment = {
      HOST = "127.0.0.1";
      PORT = "8081";
      PUID = uid;
      PGID = uid;
      UMASK = "002";
      CHOWN_DIRS = "false";
      DOWNLOAD_DIR = inbox;
      TEMP_DIR = inbox;
      STATE_DIR = "/var/lib/metube";
      YTDL_OPTIONS_FILE = "/etc/metube/ytdl-options.json";
      YTDL_OPTIONS_PRESETS_FILE = "/etc/metube/ytdl-presets.json";
      DELETE_FILE_ON_TRASHCAN = "ask";
    };

    volumes = [
      "${inbox}:${inbox}"
      "/var/lib/metube:/var/lib/metube"
      "${ytdlOptions}:/etc/metube/ytdl-options.json:ro"
      "${ytdlPresets}:/etc/metube/ytdl-presets.json:ro"
    ];
  };

  systemd.services.metube-refresh = {
    description = "Pull the metube image and restart metube when it changed";
    wants = [ "network-online.target" ];
    after = [ "network-online.target" ];
    serviceConfig = {
      Type = "oneshot";
      ExecStart = lib.getExe metubeRefresh;
      TimeoutStartSec = "15min";
    };
  };

  systemd.timers.metube-refresh = {
    wantedBy = [ "timers.target" ];
    timerConfig = {
      OnCalendar = "daily";
      Persistent = true;
      RandomizedDelaySec = "1h";
    };
  };
}
