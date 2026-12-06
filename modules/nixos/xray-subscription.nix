# per-user xray subscription links. the service reads the clients from the
# xray config and renders one file per email: a token derived from the email
# and the pepper, so the url stays stable while servers and configs change.
#
# the xray config is the source of truth for the protocol fields (sni, xhttp
# path, short id, mode); the sops secret carries host, port, public key and
# the pepper, and may add the protocol fields as a fallback if the config
# does not have them.
#
# the new release is built next to the old one and the stable symlink is
# switched with rename(2), so a malformed config or a failed render leaves
# the previous links in place instead of deleting them first.
{
  config,
  lib,
  pkgs,
  ...
}:

let
  cfg = config.services.xray-subscription;

  render = pkgs.writeShellApplication {
    name = "xray-subscription";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.jq
    ];
    text = ''
      set -euo pipefail
      umask 0027

      params=${lib.escapeShellArg cfg.paramsFile}
      conf=${lib.escapeShellArg cfg.settingsFile}
      out=${lib.escapeShellArg cfg.outputDir}
      admin=${lib.escapeShellArg cfg.adminDir}
      tag=${lib.escapeShellArg cfg.inboundTag}
      group=${lib.escapeShellArg cfg.group}

      [ -r "$params" ] || { echo "params file is not readable: $params" >&2; exit 1; }
      [ -r "$conf" ] || { echo "xray config is not readable: $conf" >&2; exit 1; }

      get_param() {
        jq -er "$1" "$params" || { echo "missing or invalid $1 in $params" >&2; exit 1; }
      }

      host=$(get_param '.host')
      port=$(get_param '.port')
      public_key=$(get_param '.publicKey')
      pepper=$(get_param '.pepper')

      [[ "$port" =~ ^[0-9]+$ ]] && [ "$port" -ge 1 ] && [ "$port" -le 65535 ] || {
        echo "invalid port: $port" >&2
        exit 1
      }
      [ ''${#public_key} -eq 43 ] || { echo "publicKey must be 43 base64url chars" >&2; exit 1; }
      [ -n "$pepper" ] || { echo "pepper is empty" >&2; exit 1; }

      # validate the inbound before touching the live directory
      jq -e --arg tag "$tag" '([.inbounds[] | select(.tag == $tag)] | length) == 1' "$conf" >/dev/null || {
        echo "inbound $tag not found exactly once in $conf" >&2
        exit 1
      }
      jq -e --arg tag "$tag" '([.inbounds[] | select(.tag == $tag) | .settings.clients | type] | all(. == "array"))' "$conf" >/dev/null || {
        echo "inbound $tag has no clients array" >&2
        exit 1
      }
      jq -e --arg tag "$tag" '[.inbounds[] | select(.tag == $tag) | .settings.clients[] | select(.email == null or .email == "" or .id == null or .id == "")] | length == 0' "$conf" >/dev/null || {
        echo "a client in $tag has no email or id" >&2
        exit 1
      }
      duplicate_emails=$(jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .settings.clients[].email' "$conf" | sort | uniq -d)
      [ -z "$duplicate_emails" ] || {
        echo "duplicate client emails: $duplicate_emails" >&2
        exit 1
      }

      fingerprint=$(jq -r '.fingerprint // empty' "$params")
      [ -n "$fingerprint" ] || fingerprint=firefox

      sni=$(jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .streamSettings.realitySettings.serverNames[0] // empty' "$conf")
      [ -n "$sni" ] || sni=$(jq -r '.sni // empty' "$params")
      [ -n "$sni" ] || { echo "no sni in $conf or $params" >&2; exit 1; }

      path=$(jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .streamSettings.xhttpSettings.path // empty' "$conf")
      [ -n "$path" ] || path=$(jq -r '.path // empty' "$params")
      [ -n "$path" ] || { echo "no xhttp path in $conf or $params" >&2; exit 1; }
      case "$path" in
        /*) ;;
        *) path="/$path" ;;
      esac

      short_id=$(jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .streamSettings.realitySettings.shortIds[0] // empty' "$conf")
      [ -n "$short_id" ] || short_id=$(jq -r '.shortId // empty' "$params")
      [ -n "$short_id" ] || { echo "no shortId in $conf or $params" >&2; exit 1; }

      mode=$(jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .streamSettings.xhttpSettings.mode // empty' "$conf")
      [ -n "$mode" ] || mode=$(jq -r '.mode // empty' "$params")
      [ -n "$mode" ] || mode=auto

      releases="$out.releases"
      install -d -m 0750 -o root -g "$group" "$releases"
      install -d -m 0700 -o root -g root "$admin"
      stage=$(mktemp -d "$releases/.new.XXXXXX")
      out_new="$out.new"
      admin_tmp=""
      trap 'if [ -n "''${stage:-}" ]; then rm -rf "$stage"; fi; if [ -n "''${out_new:-}" ]; then rm -f "$out_new"; fi; if [ -n "''${admin_tmp:-}" ]; then rm -f "$admin_tmp"; fi' EXIT
      install -d -m 0750 -o root -g "$group" "$stage"
      admin_tmp=$(mktemp "$admin/.index.XXXXXX")
      : > "$admin_tmp"

      jq -r --arg tag "$tag" '.inbounds[] | select(.tag == $tag) | .settings.clients[] | [.email, .id] | @tsv' "$conf" |
      while IFS=$'\t' read -r email id; do
        token=$(printf '%s' "$email:$pepper" | sha256sum | cut -c1-32)
        label=$(jq -rn --arg v "$email" '$v|@uri')
        epath=$(jq -rn --arg v "$path" '$v|@uri')

        link="vless://''${id}@''${host}:''${port}?encryption=none&security=reality&sni=''${sni}&fp=''${fingerprint}&pbk=''${public_key}&sid=''${short_id}&type=xhttp&path=''${epath}&mode=''${mode}#''${label}"

        printf '%s\n' "$link" > "$stage/$token.txt"
        printf '%s\n' "$link" | base64 -w0 > "$stage/$token"

        printf '%s\t%s\n' "$email" "$token" >> "$admin_tmp"
      done

      find "$stage" -maxdepth 1 -type f -exec chown "root:$group" {} +
      find "$stage" -maxdepth 1 -type f -exec chmod 0640 {} +
      chown root:root "$admin_tmp"
      chmod 0600 "$admin_tmp"

      # the stable path is a symlink to the current release: rename(2) swaps
      # it atomically, so nginx never sees a missing directory
      rm -f "$out_new"
      ln -s "$stage" "$out_new"
      if [ -e "$out" ] && [ ! -L "$out" ]; then
        legacy="$out.legacy.$$"
        rm -rf "$legacy"
        mv "$out" "$legacy"
        if ! mv -T "$out_new" "$out"; then
          mv "$legacy" "$out"
          exit 1
        fi
        stage=""
        rm -rf "$legacy"
      else
        mv -T "$out_new" "$out"
        stage=""
      fi
      mv "$admin_tmp" "$admin/index.tsv"
      admin_tmp=""

      current=$(readlink "$out")
      [ -n "$current" ] || { echo "cannot read the $out symlink" >&2; exit 1; }
      find "$releases" -mindepth 1 -maxdepth 1 -type d ! -path "$current" -mtime +1 -exec rm -rf {} +
    '';
  };
in
{
  options.services.xray-subscription = {
    enable = lib.mkEnableOption "per-user xray subscription links";

    settingsFile = lib.mkOption {
      type = lib.types.nullOr lib.types.path;
      default = config.services.xray.settingsFile;
      defaultText = lib.literalExpression "config.services.xray.settingsFile";
      description = "xray config to read clients and stream settings from.";
    };

    paramsFile = lib.mkOption {
      type = lib.types.path;
      description = ''
        JSON file, usually a sops secret, with the fields that cannot be read
        from the xray config: `host`, `port`, `publicKey` and `pepper`.
        `sni`, `shortId`, `path`, `mode` may be added as a fallback for a
        config that does not provide them; `fingerprint` defaults to firefox.
      '';
    };

    inboundTag = lib.mkOption {
      type = lib.types.str;
      default = "xhttp-in";
      description = "Inbound tag whose clients get subscription links.";
    };

    outputDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/xray-subscription";
      description = "Directory with the rendered links, served by nginx at /s/.";
    };

    adminDir = lib.mkOption {
      type = lib.types.path;
      default = "/var/lib/xray-subscription-admin";
      description = "Root-only directory with the email to token index.";
    };

    group = lib.mkOption {
      type = lib.types.str;
      default = "nginx";
      description = "Group that can read the subscription files.";
    };

    interval = lib.mkOption {
      type = lib.types.str;
      default = "15min";
      description = "How often to regenerate the links.";
    };
  };

  config = lib.mkIf cfg.enable {
    assertions = [
      {
        assertion = cfg.settingsFile != null;
        message = "services.xray-subscription needs services.xray.settingsFile or its own settingsFile";
      }
      {
        assertion = config.services.xray.enable;
        message = "services.xray-subscription needs services.xray.enable";
      }
    ];

    systemd.services.xray-subscription = {
      description = "Render per-user subscription links";
      wantedBy = [ "multi-user.target" ];
      wants = [ "sops-install-secrets.service" ];
      after = [ "sops-install-secrets.service" ];
      serviceConfig = {
        Type = "oneshot";
        Group = cfg.group;
        UMask = "0027";
        ExecStart = lib.getExe render;
      };
    };

    systemd.timers.xray-subscription = {
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnBootSec = "2min";
        OnUnitActiveSec = cfg.interval;
      };
    };
  };
}
