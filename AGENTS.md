# Dotfiles

> **AI: read this file before changing anything here.** It is the short map of
> the repository. General agent rules (language, tools, safety, git) live in
> `modules/home/programs/opencode/AGENTS.md`, installed as
> `~/.config/opencode/AGENTS.md`; this file adds the repo-specific map,
> invariants and pointers to the detailed docs. Read the relevant doc from the
> table below and the host/module file as well, not the map alone.
>
> **Code tools:** the `serena` MCP server (LSP) is the best first tool for
> exploring and editing code — overview, symbols, references, diagnostics,
> symbolic edits; it understands the repo, so start code work with it.
> `rg`/`read` stay available and are fine whenever they fit better or Serena
> has no useful answer. The full rule is in
> `modules/home/programs/opencode/AGENTS.md`.
>
> **Keep this file and `docs/` current.** This file is loaded into every
> session from this repo, so keep it short; details belong in the matching
> `docs/` file. When a change alters a host, service, port, module layout,
> secret file, deploy path or xray config, update the matching doc in the same
> commit. If code and a doc disagree, the code is right: fix the doc. Never
> invent facts to fill a gap; point to the file or say it is unknown.
>
> Last full review: 2026-12-18. Deployed hosts may be older than the repo;
> check the live unit (`systemctl`, `journalctl`, `ss`, `curl`) before saying a
> change is live. The repo is public: no secret values, addresses, client
> names, tokens or private domains belong in this file or `docs/`.

## 1. What this repo is

A NixOS flake for five machines, plus a home-manager environment for the two
desktops. It owns the whole system: boot, disks, networking, DNS, VPN exits,
nginx sites, media services, the Hyprland/Quickshell desktop, browser profiles,
the local AI stack and the OpenCode/pi agent configuration.

```
flake.nix                  hosts, pins, overlays, home-manager wiring
hosts/<host>/              per-host NixOS config, hardware, disks, services
modules/nixos/             shared NixOS modules (all hosts)
modules/nixos/desktop/     desktop-only modules (barnard, dash)
modules/home/              home-manager modules (barnard, dash)
secrets/                   sops files and git-crypt material
docs/                      detailed repository docs, split by topic
```

`README.md` is the short human entry point; this file is the map.
`nixos/` has no active modules.

## 2. Hosts

| host | role | platform | secrets | deploy |
|---|---|---|---|---|
| `barnard` | main desktop, AMD GPU, Hyprland/Quickshell, AI stack, Kodi, xray client | x86_64, `amdgpu`, kernel 7.2 | `secrets/barnard.yaml` (default), `secrets/barnard-xray.yaml`, optional `secrets/arr.yaml` | local: `sapply` / `snix switch` |
| `dash` | second desktop, NVIDIA + Intel hybrid, Hyprland, zapret | x86_64, NVIDIA PRIME | none (no sops-nix in its output) | local: `sapply` / `snix switch` |
| `kessel` | US VPS: xray VPN exit, camouflage nginx, subscription, traffic accounting | 10 GB VPS, disko LVM, small disk | `secrets/kessel.yaml` (default) | remote: `sapply kessel kessel` |
| `mos-eisley` | FI VPS: xray VPN exit, public nginx/TLS sites, xray tunnel to jedha, subscription, traffic | 2 GB VPS, disko LVM, small disk | `secrets/mos-eisley.yaml` (default) | remote: `sapply mos-eisley mos-eisley` |
| `jedha` | home media/server: music, books, torrents, bots, translation, xray client | home LAN, disko, iwd/networkd | `secrets/barnard.yaml` (default) + explicit `secrets/jedha.yaml` for xray | remote on LAN: `sapply jedha jedha` |

Real addresses are in git-crypt: `hosts/*/address.nix`, `hosts/jedha/network.nix`
and `modules/nixos/desktop/private-hosts.nix`. Do not copy them into plaintext.
The desktop `/etc/hosts` names come from the last file, so `ssh root@kessel`,
`root@mos-eisley` and `root@jedha` work from barnard/dash.

`kessel` is a server only: xray, nginx camouflage, subscription/traffic, no
user services. `mos-eisley` is the public web edge: nginx TLS vhosts, ACME,
xray, and localhost tunnel inbounds that reach jedha. `jedha` runs the actual
media/services and reaches the internet through xray to mos-eisley.

## 3. Documentation map

Open the matching file when a task touches that area, before changing it.
Gotchas live in the doc for their topic, not in one list.

| file | what is inside | open when |
|---|---|---|
| `docs/flake.md` | `flake.nix` pins and overlays, outputs, the `nixpkgs-hypr` freeze, `xray`/AI stack/`opencode`/`serena`/`rustingstrata` pins, craft AppImages and `update-craft-apps` | changing `flake.nix`, inputs, pins, overlays, package sets or upgrade commands |
| `docs/nixos.md` | NixOS layer: shared `modules/nixos` modules, appearance (fixed gruvbox look), SDDM greeter/lock, Plymouth, desktop network (`network-link-boot`, iwd/wifi), Hyprland/Quickshell, shared NixOS services (`llama-swap`, SearXNG, docs/notes MCP, mcp-update, opencode-keys, jedha-tunnel, pipewire, qmk), host-specific pieces, and their gotchas | touching `modules/nixos/`, `hosts/*/` NixOS config, desktop session/look/greeter, desktop network or a shared NixOS service |
| `docs/home.md` | home-manager layer: `modules/home/`, local scripts, textfoxy browsers, yazi, neovim, `opencode`/`pi`/`serena` agents and skills, user services (`rustingstrata`, `vault-git`), and their gotchas | touching `modules/home/`, user packages/configs, agent config/skills/serena, user services |
| `docs/secrets.md` | sops and git-crypt layers, recipients and creation rules, the secret files table, secret rules, the "Change a secret" workflow, sops+git-crypt gotcha | touching `secrets/**`, `.sops.yaml`, `.gitattributes`, `sops.secrets` or encrypted host files |
| `docs/xray.md` | xray/REALITY stack: servers, routing/security invariants, clients/profiles, subscription and traffic, SNI/DNS/cert, add/remove xray client and change-SNI workflows, xray gotchas | touching xray config, `hosts/barnard/xray.nix`, `xray-subscription`/`xray-traffic`, tunnel inbounds or VPN client profiles |
| `docs/services.md` | service ports table, networking/DNS/firewalls, mos-eisley nginx/ACME vhosts, jedha services and media pipeline, add public vhost and add jedha service workflows, media/tunnel/kiss-translator gotchas | adding or changing a service, port, vhost, firewall rule, DNS/network behavior or the jedha media stack |
| `docs/deploy.md` | verification checklist, `snix`/`sapply` deploy commands, remote deploy notes, "Add a host" workflow, deployed-vs-repo gotcha | before building, deploying or verifying a change, or adding a host |

## 4. Conventions and invariants

- Modules are off by default; a host enables them via `dotfiles.*` or
  `services.*`. Shared behavior belongs in `modules/nixos`; host-only behavior
  in `hosts/<host>`.
- Comments are English, lowercase, explain why; no secrets. Nix code is
  formatted with `nixfmt`.
- State lives in `/var/lib/<service>`; use systemd `StateDirectory` or
  `install -d`; secrets live under `/run/secrets` and never in the store.
- Prefer `DynamicUser`, `ProtectSystem`, `ProtectHome`, `PrivateTmp`,
  `NoNewPrivileges`, a small `CapabilityBoundingSet` and `Restart=on-failure`
  for new services, unless the service needs a real user/state.
- `system.activationScripts.copyConfig` copies the repo to `/root/nixos-config`
  on kessel/mos/jedha; `environment.etc."nixos".source = ./.` on all hosts.
- `stateVersion = "26.05"` everywhere; do not bump without a migration.
- The public repo rule: no new addresses, domains, SNI, client names, tokens or
  keys in plaintext; code comments must not add new secrets. Commit messages
  stay neutral (area, not host/domain/IP/port/VPN exit/routing rule). Use the
  git identity from config; no AI co-author.
- Do not hand-edit `/etc`, `/nix/store`, `.git`, `/run/secrets`, or installed
  store copies (`~/.config/opencode/opencode.json`, `~/.pi/agent/settings.json`,
  `~/.pi/agent/mcp.json`). Edit the flake/module. The nvim `lazy-lock.json` is
  intentionally an out-of-store link to the repo; `:Lazy update` writes the
  repo copy. Do not create `xray.json` for kessel/mos/jedha: the config is the
  sops `xray.config`.
- Do not run `nixos-rebuild`, `nh`, `nix flake update`, `nix-collect-garbage`
  or `sudo`; tell the user. Read-only `systemctl status/list/show/cat`, `ssh`,
  `curl`, `journalctl` are fine.

## 5. Maintaining this file and docs

When you change anything that a future agent would otherwise have to
rediscover, update the matching file in the same commit:

- hosts/roles → `AGENTS.md` §2; pins/overlays → `docs/flake.md`; NixOS layer
  → `docs/nixos.md`; home-manager/agents → `docs/home.md`; secrets →
  `docs/secrets.md`; xray/routing/links → `docs/xray.md`; services/ports/
  network → `docs/services.md`; verification/deploy/add host →
  `docs/deploy.md`; gotchas → the topic doc.
- Update `Last full review:` at the top.
- Prefer a file path over a copied fact; if you cannot verify a statement, do
  not write it as fact.
- If a doc and the code disagree, fix the doc to match the code, and mention
  the discrepancy in the commit body if it matters.
- Keep `AGENTS.md` short: if a section grows into detailed reference, move it
  to the right `docs/` file and leave the pointer in the table.
