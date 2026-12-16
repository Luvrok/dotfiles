# Verification, deploy and adding a host

Part of the repository map in `AGENTS.md`; read this before building,
deploying or verifying a change, or adding a host.

## Verification

- Format: `nixfmt --check <files>` (nixfmt is in system packages).
- Evaluate: `nix eval .#nixosConfigurations.<host>.config...` for the option.
- Build: `nix build --no-link .#nixosConfigurations.<host>.config.system.build.toplevel`.
  This is the real check; a full VPS build can take time, a unit/option eval is
  enough for a config-only change.
- Shell scripts: `writeShellApplication` runs shellcheck at build; build the
  unit or package.
- Xray: decrypt the config to `0600`, get `geoip.dat`/`geosite.dat` from
  `pkgs.v2ray-geoip`/`v2ray-domain-list-community`, run
  `XRAY_LOCATION_ASSET=<dir> xray -test -config <file>`. `Configuration OK` is
  required; warnings are listed in `docs/xray.md`.
- Sops: type string/object as expected, normalized roundtrip, other secrets
  unchanged; never print values.
- Nginx: `nix build` catches evaluation, not syntax; after deploy run
  `nginx -t` and check the certificate/SNI with `curl`/`openssl`.
- Live: `systemctl status`, `journalctl -u`, `ss -ltnp`, `curl`, `mtr`;
  compare the deployed generation to the repo before claiming a change is live.
- Git: `git diff --check`, clean status, neutral subject; no secrets in the
  diff.

## Deploy

`snix` (in `~/.local/bin`) wraps `nh os`:
`switch`, `boot`, `update`, `update-boot`, `clean`. `sapply`, `sboot`,
`supdate`, `sclean` are wrappers. Local:

```
sapply            # switch the current host, flake attr $USER
sboot
supdate           # flake update + switch; -b for boot
sclean
```

Remote (host name and address; `/etc/hosts` on desktops has the names):

```
sapply kessel kessel
sapply mos-eisley mos-eisley
sapply jedha jedha
```

The agent must not run these. The user runs them. A first kessel deploy of the
nginx-stream change can race the old xray on 443; nginx is ordered after xray,
but if it fails to bind, `systemctl restart nginx` after xray is active.

## Add a host

1. Add a `nixosConfiguration` in `flake.nix`, a `hosts/<name>/` dir, hardware
   and disk config, and the modules it needs.
2. Add the host key to `.sops.yaml` and a `secrets/<name>.yaml` rule; set
   `sops.age.sshKeyPaths` or `keyFile`.
3. Add `/etc/hosts` entries (git-crypt `private-hosts.nix`) and, if it is a VPN
   exit, a client profile in `secrets/barnard-xray.yaml`.
4. Update the host table in `AGENTS.md` and the relevant docs (flake,
   secrets, xray, services, nixos).

## Gotchas

- Deployed state can lag the repo. `git log`/`git status` says what is
  committed; `systemctl`/`journalctl`/live config says what runs.
