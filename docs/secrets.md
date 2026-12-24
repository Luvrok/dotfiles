# Secrets and encryption

Part of the repository map in `AGENTS.md`; read this before touching
`secrets/**`, `.sops.yaml`, `.gitattributes`, `sops.secrets` or encrypted host
files.

Two layers:

- **sops** for YAML/JSON values; decrypted by sops-nix at activation to
  `/run/secrets`. Barnard uses a generated age key at
  `/var/lib/sops-nix/key.txt`; kessel, mos-eisley and jedha derive the age
  identity from `/etc/ssh/ssh_host_ed25519_key`.
- **git-crypt** for files whose plaintext must not be in git; the working tree
  is plaintext, the blob is encrypted. Check with `git-crypt status`.

`.sops.yaml` recipients: barnard, jedha, kessel, mos-eisley (all age; the VPS
keys are derived from `/etc/ssh/ssh_host_ed25519_key`). Creation rules are by
path. `.gitattributes` marks the git-crypt files:
`hosts/{kessel,mos-eisley}/address.nix`, `hosts/kessel/camouflage-domain.nix`,
`hosts/mos-eisley/install/*`, `hosts/jedha/network.nix`,
`modules/nixos/jedha-tunnel.nix`, `modules/nixos/desktop/private-hosts.nix`,
`secrets/**`.

| file | used by | contents |
|---|---|---|
| `secrets/barnard.yaml` | barnard default; jedha default | app/service secrets (media, bots, MCP, mail `roundcube_des_key`, `roundcube_anchor_user`, `roundcube_anchor_password`, etc.) |
| `secrets/barnard-xray.yaml` | barnard xray | full client configs for the `kessel`, `finland` and `finland-hysteria` profiles |
| `secrets/jedha.yaml` | jedha xray, explicit `sopsFile` | jedha client xray config |
| `secrets/kessel.yaml` | kessel | xray server config, camouflage nginx config, subscription params |
| `secrets/mos-eisley.yaml` | mos-eisley | xray server config, subscription params, htpasswords |
| `secrets/arr.yaml` | barnard Kodi | optional *arr credentials; missing file only warns |
| `secrets/opencode.json` | barnard opencode | provider API keys; names only, no values here |

Rules:

- Never print, copy or commit a secret. Use `sops -d` into a `0600` temp file,
  modify, `sops set --value-file`, then delete the temp. Verify the value type
  and a normalized roundtrip; hash/compare the other keys to prove they did not
  change.
- A new sops file needs a creation rule in `.sops.yaml` and a `sops.secrets`
  entry with `sopsFile`/`key` (see `hosts/jedha/default.nix` for an explicit
  host-specific `sopsFile`; the default remains `secrets/barnard.yaml` for the
  other jedha secrets).
- A secret that must restart a unit gets `restartUnits`; a oneshot that should
  regenerate on change needs a timer or another trigger, not `restartUnits`.
- Do not put secrets in comments, commit messages or `AGENTS.md` (or the docs
  under `docs/`). The repo is public: no new addresses, domains, SNI, client
  names, tokens or keys in plaintext.
- Host addresses and the camouflage/SNI domain are git-crypt; the public web
  vhosts are in `hosts/mos-eisley/nginx/http.conf`.

## Change a secret

1. Identify the file and the consuming `sops.secrets` entry.
2. `sops -d` to a `0600` temp; edit only the target key; `sops set
   --value-file`; verify type, roundtrip and other keys.
3. Restart the consumer (`restartUnits` or a manual service restart after
   deploy); a oneshot may need `systemctl start`.
4. Never copy the plaintext into the repo or commit it.

## Gotchas

- Sops + git-crypt is double encryption for `secrets/**`; the working tree is
  plaintext, the git blob is encrypted. `git-crypt status` is the check.
