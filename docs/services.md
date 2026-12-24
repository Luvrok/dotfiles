# Services, ports, networking and DNS

Part of the repository map in `AGENTS.md`; read this when adding or changing a
service, port, nginx vhost, firewall rule, DNS/network behavior or the jedha
media stack.

## Services and ports

On the VPS only 22/80/443 are public. Everything else below is loopback or
LAN-only; the firewalls are in Networking and DNS below.

| where | service | port | notes |
|---|---|---|---|
| kessel/mos | nginx stream | 443 | SNI -> xray or web |
| kessel/mos | nginx TLS vhosts | 127.0.0.1:8443 | ACME certs |
| kessel/mos | xray `xhttp-in` | 127.0.0.1:10443 | REALITY/xhttp |
| kessel/mos | xray stats API | 127.0.0.1:10085 | local only |
| mos-eisley | xray `hy2-in` | UDP 39281 | hysteria2 test inbound, one test user (docs/xray.md) |
| kessel/mos | dnscrypt | 127.0.0.1:5053 | DoH |
| mos-eisley | kt-adapter | 127.0.0.1:5391 | kiss-translator Custom spec -> LibreTranslate; `location /kt` on lt.vxrnt.ru |
| mos-eisley | xray `in-mail`, `in-mail-acme` | 127.0.0.1:8444/8445 | tunnel inbounds to jedha for Roundcube TLS and ACME HTTP |
| desktop | local DoH | 127.0.0.1:3053 | browsers |
| desktop/jedha | xray mixed | 127.0.0.1:10808 | client proxy |
| desktop | llama-swap | 127.0.0.1:11434 | local models |
| barnard | rustingstrata | 127.0.0.1:11435 | MoE engine + chat page, user service |
| barnard | ccusage-dashboard | 127.0.0.1:11436 | token usage dashboard for opencode/pi, user service |
| desktop | SearXNG | 127.0.0.1:11433 | web search |
| desktop | FlareSolverr | 127.0.0.1:8191 | browser solver for mcp-searxng |
| barnard | docs/notes MCP | 127.0.0.1:6280/6281 | read-only |
| barnard | llama-embed-gpu (manual) | 127.0.0.1:5801 | GPU embed for the bar's index update, not enabled at boot |
| jedha | navidrome | 127.0.0.1:4533 | music |
| jedha | qbittorrent | 8129 | webui; torrent 51413 |
| jedha | anki sync | 127.0.0.1:8130 | |
| jedha | kavita | 127.0.0.1:4545 | books |
| jedha | koito | 127.0.0.1:4110 | listenbrainz |
| jedha | libretranslate | 127.0.0.1:5389 | translation |
| jedha | subtitle-translator | 127.0.0.1:5390 | frontend/backend |
| jedha | metube | 127.0.0.1:8081 | youtube -> inbox -> betanin |
| jedha | betanin | 127.0.0.1:9393 | beets import |
| jedha | kiss-worker | 127.0.0.1:8291 | KISS sync |
| jedha | couchdb | 127.0.0.1:5984 | obsidian livesync |
| jedha | glances | `::`:8208 | LAN monitoring; firewall |
| jedha | syncthing | 22000 tcp, 21027 udp | media sync |
| jedha | rsshub | 127.0.0.1:1200 | off |
| jedha | chair bot | outbound only | telegram via xray |
| jedha | nginx mail | 127.0.0.1:8444/8445 | Roundcube TLS and ACME/redirect via reverse bridge |
| jedha | roundcube container `mail` | 10.200.0.2:8080 | webmail on private veth; host nginx proxies |
| jedha | dovecot mail | 127.0.0.1:1143 | anchor IMAP login for Roundcube inside the container |
| jedha | dnsmasq mail | 10.200.0.1:53 | container DNS -> dnscrypt 5053, sees veth only |
| jedha | xray `mail-egress` | 0.0.0.0:10818 | SOCKS5 for Roundcube IMAP/SMTP via `mail-direct`; firewall ve-mail only |

Mos-eisley nginx vhosts proxy to the same local ports; on mos those ports are
the xray `in-*` tunnel inbounds that reach jedha. `mail.vxrnt.ru` is the
exception: nginx stream has a dedicated server for it on 443 with
`proxy_protocol on`, forwarding to the xray tunnel inbound 8444 (raw TCP with
the PROXY header to jedha nginx 8444; TLS terminates on jedha, nginx trusts
127.0.0.1 and takes the real client address from the header). Port 80 proxies
to tunnel inbound 8445 for ACME HTTP-01 and the HTTPS redirect on jedha. There
is no TLS vhost for mail on mos-eisley and no ACME cert on mos.
The desktop also has an SSH tunnel/sshfs to jedha (`jedha-tunnel.nix`) for local
media and service access. `hosts/mos-eisley/nginx.nix` has the ACME list; keep
it in sync with `nginx/http.conf` and `nginx/stream.conf`. Roundcube itself is
in the `containers.mail` NixOS container on jedha (`hosts/jedha/mail.nix`):
PostgreSQL, PHP-FPM, nginx on 10.200.0.2:8080 and a loopback Dovecot anchor
on 127.0.0.1:1143, nftables deny by default, IMAP/SMTP redirected through
redsocks to jedha's xray `mail-egress` inbound and then the `mail-direct`
outbound (the VPS provider blocks outbound SMTP ports, so mail egress is
direct from jedha, restricted to Yahoo and Gmail SNI, fail-closed in the
container). The only Roundcube login is the local anchor user; the
`ident_switch` plugin stores Yahoo and Gmail identities with encrypted app
passwords in the Roundcube DB, `login_username_filter` accepts only the
anchor user and `ident_switch.preconfig_only` allows only the configured
yahoo/gmail domains. The anchor user and password are sops secrets
(`roundcube_anchor_user`, `roundcube_anchor_password` in
`secrets/barnard.yaml`), rendered into a Dovecot passwd-file and a PHP login
filter include and bind-mounted into the container with `des_key`.

## Networking and DNS

- Desktops and jedha use systemd-networkd + iwd; DHCP addresses come from the
  router, but DNS from DHCP/RA is ignored. `dnscrypt-proxy` is the only resolver
  (`127.0.0.1:5053`), with a local DoH endpoint for browsers. On jedha a
  second, interface-bound dnsmasq on the `ve-mail` veth (`10.200.0.1:53`)
  strips AAAA and forwards the mail container to that same dnscrypt.
- Kessel/mos use static IPv4 addresses from git-crypt; mos-eisley also has a
  static IPv6 address; IPv6 RA is off on mos; `/etc/gai.conf` prefers IPv4.
- Jedha gets its home-LAN address by DHCP like the desktops; `wait-online` is
  off; the tunnel waits for the route. Its old static home-LAN addresses are
  gone, so `private-hosts.nix` and `jedha-tunnel.nix` must match the DHCP lease
  (reserve it on the router to keep it fixed).
- Desktops get `/etc/hosts` entries for the servers from
  `private-hosts.nix` (git-crypt).
- Firewalls: VPS 22/80/443; jedha 22/22000/42853 plus syncthing UDP; desktop
  22000/51413/61208 and syncthing UDP. The `ve-mail` interface on jedha opens
  53 and 10818 to the mail container only. Do not open loopback services.
- The one-link behavior, `network-link-boot`, `wifi-powersave-off` and the
  `iwd` power commands are described in `docs/nixos.md` (desktop network
  section and gotchas). `hosts/jedha/network.nix` repeats the same boot pick
  and power-save unit for `enp0s31f6`/`wlan0`; jedha has no runtime menu.

## Add a public web vhost

1. Add the TLS vhost to `hosts/mos-eisley/nginx/http.conf` (`:80` redirect +
   `127.0.0.1:8443 ssl`, ACME location, proxy to the local port).
2. Add the name to `security.acme.certs` in `hosts/mos-eisley/nginx.nix` and to
   the `wants`/`after`/`before` lists.
3. If the name must not go to xray, add it to `hosts/mos-eisley/nginx/stream.conf`
   (`name web;`). Never route the REALITY SNI to web.
4. If the backend is on jedha, it needs an xray `in-*` tunnel inbound and the
   matching nginx proxy port; see the existing services.
5. Build/deploy; `nginx -t` on the host; check cert and URL.

## Add a service on jedha

1. Add `hosts/jedha/<service>.nix`, import it in `hosts/jedha/default.nix`.
2. Bind `127.0.0.1`; set `StateDirectory` and permissions; sops for secrets.
3. Add firewall only if it must be reachable from the LAN; normally no.
4. If public, add the mos-eisley nginx vhost + xray tunnel port, or expose it
   through the existing desktop tunnel for local use.
5. Update the ports table in this file, `docs/nixos.md` (host-specific pieces)
   and the host table in `AGENTS.md`, plus the deploy notes if relevant.

## Gotchas

- `qBittorrent`/`metube`/`betanin`/`beets` share media dirs and group `media`;
  paths and triggers are in the host files. `beets-trash` runs hourly.
  `metube-refresh` pulls the metube image daily and restarts the container only
  when the digest changed (the bundled yt-dlp goes stale and youtube changes
  break format extraction); the queue survives in `STATE_DIR`. metube itself
  downloads directly, youtube is left to zapret; the xray proxy only brought
  bot checks and region blocks, and its mixed inbound is for services like
  betanin that cannot reach their API directly. a `proxy` preset
  (`YTDL_OPTIONS_PRESETS_FILE`) is picked per download for the tracks youtube
  blocks in russia.
- `jedha-tunnel` is a desktop SSH tunnel/sshfs to jedha; the host is in
  git-crypt, the ports are local. It is separate from the mos-eisley xray
  tunnel.
- The mail reverse bridge uses matching loopback ports: mos xray `in-mail` /
  `in-mail-acme` arrive on jedha `127.0.0.1:8444/8445` through jedha's direct
  outbound, so every such port must also be in the jedha xray direct
  `finalRules` port allowlist or the tunnel drops it. Deploy order for mail
  changes: mos-eisley (xray inbounds + nginx), then jedha
  (ACME needs mos port 80 proxy already live). The mos stream server for mail
  sends PROXY protocol through the xray tunnel; jedha nginx listens on 8444
  with `proxy_protocol` and `set_real_ip_from 127.0.0.1`, so logs, limits and
  `X-Real-IP` use the real client address. Do not test 127.0.0.1:8444 locally
  without a PROXY header. systemd-networkd's default `80-container-ve.network`
  also matches `ve-*` and would put a random address plus DHCP/masquerade on
  the veth, rewriting 10.200.0.1; `10-ve-mail.network` overrides it so networkd
  owns 10.200.0.1/32 and the route to 10.200.0.2, the container unit's
  postStart is idempotent, and host nginx uses `proxy_bind 10.200.0.1` to
  match the container nftables allow rule and realip trust. The Roundcube
  container's
  `des_key` and `dovecot-anchor.php` are bind-mounted read-only under
  `/var/lib/roundcube/`; host and container use uid/gid 901 for roundcube,
  the activation script creates the target files because the bind happens
  before container init. `dovecot-anchor-users` is mounted at
  `/var/lib/mail-anchor/users` in a 0750 root:dovecot2 directory, because
  the 0700 `/var/lib/roundcube` StateDirectory is not traversable by
  dovecot2. `ident_switch` 5.0.4 is packaged with
  `pkgs.roundcubePlugins.roundcubePlugin` and copied into the main package
  with `roundcube.overrideAttrs` (`withPlugins` leaves a symlink forest and
  PHP `realpath()` resolves `index.php` and `updatedb.sh` back to the main
  package without the plugin); the same override appends a small CSS rule to
  the Elastic skin (`styles.min.css` and `styles.less`) that hides the status
  dot on read messages, keeping it for unread, replied and forwarded rows, and
  replaces Roundcube's `filemtime` asset cache buster with `sha1_file` because
  Nix store mtimes are always 1 (`?s=1` would stay cached for a week across
  rebuilds). `roundcube-setup` runs the plugin setup in
  `ExecStartPost`: `psql` applies `postgres.initial.sql` when table
  `ident_switch` is absent, then `updatedb.sh --package=ident_switch` runs
  migrations. Dovecot listens only on loopback port 1143 so it bypasses the
  993/465 redsocks redirect. The container output filter accepts
  `127.0.0.1:12345` before `oifname lo`, because output NAT redirect keeps
  the original `oif eth0` and the loopback rule otherwise drops redirected
  mail connections. Roundcube stores sessions in
  PostgreSQL (peer auth over the container socket); there is no DB password
  secret. A daily timer in the container dumps the DB with `pg_dump` to
  `/var/lib/nixos-containers/mail/var/lib/roundcube-backups`, keeping 14 days.
  Mail uses `mail-direct` (direct from jedha, only Yahoo and Gmail IMAP/SMTP
  domains: sniffing resets the destination to the sniffed SNI and the outbound
  resolves it with `UseIPv4`); the container nftables still makes it
  fail-closed. mos-eisley is in FI but its provider drops outbound 465/587, so
  it cannot send SMTP even though IMAP 993 works through it.
- kiss-translator >= 2.2.9 no longer runs custom Request/Response hook
  scripts (MV3), so its Custom service type cannot speak the LibreTranslate
  protocol anymore: it POSTs `{text|texts, from, to}` with the key in the
  Authorization header, and LibreTranslate only reads `q`/`source`/`target`/
  `api_key` from the body, limiting keyless requests per IP. The `kt-adapter`
  unit on mos-eisley (`hosts/mos-eisley/kt-adapter.nix`) bridges the two
  behind `location /kt` on lt.vxrnt.ru and passes the bearer key through as
  `api_key`; point the extension's Custom URL at that location, not at
  `/translate`.
