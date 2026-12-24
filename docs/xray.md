# Xray / VPN stack

Part of the repository map in `AGENTS.md`; read this before touching xray
config, `hosts/barnard/xray.nix`, `xray-subscription`/`xray-traffic`, tunnel
inbounds or VPN client profiles.

All server/client configs are **sops**, not plain files: kessel/mos `xray.config`,
jedha `xray.config` in its own file, barnard profiles in `barnard-xray.yaml`.
There is no `hosts/*/xray.json` for kessel/mos/jedha.

## Servers

Both VPS run `services.xray` with `DynamicUser`, credentials via
`LoadCredential`, `MemoryMax=512M`, `Restart=always`, state in `/run/xray`.

- Inbound `xhttp-in`: VLESS + REALITY + xhttp, listens `127.0.0.1:10443`.
  The public listener is nginx stream on `443`.
- Mos-eisley only: inbound `hy2-in`, hysteria2 + TLS with the host's ACME
  cert and salamander obfuscation on UDP `443` — a personal test exit for
  barnard's `finland-hysteria` profile, one test user. No masquerade: with
  salamander on, plain probes are dropped before masquerade can answer
  (sandbox-verified). The subscription module does not read it (it renders
  only `xhttp-in` clients).
- nginx stream reads SNI: the REALITY SNI goes to xray `10443`; every other SNI
  goes to the local TLS vhosts on `127.0.0.1:8443`. Unknown SNI goes to web, not
  xray: sending it to xray makes REALITY close the handshake, which is an
  active-probe fingerprint.
- REALITY target is the local nginx TLS vhost on `127.0.0.1:8443`; `serverNames`,
  the cert SAN, the nginx `server_name` and DNS must all match.
- Stats API on `127.0.0.1:10085`; `xray-traffic` samples it.
- Kessel has the camouflage site and `/s/` subscription files on the camo
  vhost. Mos-eisley has the public service vhosts on `:8443` and `/s/` on the
  landing vhost; its `in-*` tunnel inbounds on localhost forward to jedha via
  the `portal` route. For mail, mos nginx has a dedicated stream server for
  `mail.vxrnt.ru` on 443 with `proxy_protocol on`; `in-mail` (8444) and
  `in-mail-acme` (8445) forward raw TLS (with the PROXY header) and HTTP to
  jedha nginx; the default stream server and its SNI map are unchanged.

## Routing and security invariants

On `xhttp-in` and mos-eisley `hy2-in` (not on the jedha tunnel inbounds):
the `hy2-in` rules mirror the `xhttp-in` ones, so the test exit has the
same DNS/block/direct behavior and cannot reach private destinations.

- DNS (port 53) goes to `dns-out` (`127.0.0.1:5053`, dnscrypt).
- Private/loopback/link-local/cloud-metadata destinations are blocked:
  `geoip:private`, `0.0.0.0/8`, `10/8`, `100.64/10`, `127/8`, `169.254/16`,
  `172.16/12`, `192.0.0.0/24`, `192.168/16`, `198.18/15`, `::1/128`,
  `fc00::/7`, `fe80::/10`. This stops a VPN client reaching the xray API, the
  local nginx, dnscrypt, the jedha tunnel ports or cloud metadata.
- RU is blocked by `geosite:category-ru`, `domain:ru` and `geoip:ru`; the
  user's own domains are direct before the block, including their subdomains.
  The actual domains are in the host's sops xray config, the public nginx
  config and the git-crypt camouflage file; do not repeat them here.
- `routing.domainStrategy = IPIfNonMatch`; the direct outbound uses
  `streamSettings.sockopt.domainStrategy = ForceIPv4` so IPv6 does not leak.
  `dns.queryStrategy = UseIPv4`.
- Keep `sniffing.routeOnly` on the existing inbounds (jedha `mail-egress`
  is the deliberate exception, see Gotchas) and `log.maskAddress`; keep the
  API local.
- The old `freedom.domainStrategy` is deprecated; use `sockopt`. The old
  `nonIPQuery` still warns and is not fixed yet.

## Clients

- Barnard: `hosts/barnard/xray.nix` has three conflicting services,
  `xray-kessel`, `xray-finland` and the test `xray-finland-hysteria` (the
  finland exit over hysteria2), each loading a full config from
  `secrets/barnard-xray.yaml`. The selected profile is in
  `/var/lib/xray/profile` (default `kessel`). Switch with
  `systemctl start xray-profile@finland` (polkit allows barnard; no sudo),
  or pick a profile in the quickshell VPN menu; the unit stops the others
  and starts the chosen one. The mixed proxy is
  `127.0.0.1:10808`; `xray-selected-restart` restarts the selected profile when
  its secret changes.
- Jedha: `services.xray` loads `secrets/jedha.yaml`; its local mixed inbound on
  `127.0.0.1:10808` is used by the chair bot, RSSHub, metube and others. The
  `direct` outbound has a `finalRules` allowlist of loopback ports for the
  reverse bridge; 8444/8445 (mail TLS and ACME) are in it. The `mail-egress`
  inbound listens on `0.0.0.0:10818` (firewall allows only `ve-mail`) for the
  Roundcube container's redsocks; it sniffs TLS SNI and resets the destination
  to the sniffed domain (`routeOnly` false), then routes only Yahoo and Gmail
  IMAP/SMTP domains to the `mail-direct` freedom outbound (which resolves the
  domain with `UseIPv4`); everything else from that inbound is blocked. Direct from
  jedha works for both 993 and 465; the FI VPS blocks outbound SMTP ports, and
  the dead US VPS is not used.
- xray is also the proxy for opencode/pi, Kodi/arr, SearXNG, chair bot,
  metube, RSSHub, `shell-proxy` and the Run menu's xray mode.

## Subscription and traffic

- `xray-subscription` reads the xray config and a params secret (`host`, `port`,
  `publicKey`, `pepper`, optional protocol fallbacks), renders plain and base64
  files per client, and atomically switches a release symlink at
  `/var/lib/xray-subscription`. It validates the inbound, clients, duplicates
  and fields; a bad config leaves the previous links. `/s/` serves it; the
  root-only `index.tsv` in `/var/lib/xray-subscription-admin` maps email to
  token. Tokens are `sha256(email:pepper)[:32]`; a pepper change changes all
  tokens. Timer every 15 min; a deploy does not immediately rerun it.
- `xray-traffic` samples `xray api statsquery -reset=true` every 5 min,
  appends `ts,email,up,down` to `/var/lib/xray-traffic/<YYYY-MM>.tsv`, keeps
  400 days, and exposes `xray-traffic` (`-d`, `-m`, `-u`). The user list is
  dynamic; adding a client needs no code. Missing a run loses that slice; the
  first slice after an xray restart is lost; stored TSV is untouched.
  A `flock` prevents overlapping runs.
- Adding a client: edit the sops `xray.config` clients array, `xray -test` it,
  `sops set`, deploy. Subscription files/tokens and traffic rows follow; no
  changes in these modules. Existing UUIDs, tokens and links must stay
  unchanged; verify hashes.
- SNI/DNS/cert: the SNI must resolve to the same host and match the nginx cert,
  the REALITY `serverNames` and the stream map. The own domains are in `.ru`,
  so `xray -test` warns about GFW blocking; own-domain consistency is a
  deliberate trade-off. Do not change one of SNI/DNS/cert/config without the
  others.

## Add or remove an xray client

1. Read the host's sops `xray.config`; do not print keys/IDs.
2. Decrypt to a `0600` temp, edit only `.inbounds[] | .tag == "xhttp-in" |
   .settings.clients`, keep existing entries byte-identical where possible.
3. `jq` unique emails/IDs; `xray -test` with geodata; `sops set
   --value-file`; verify type/roundtrip and other secrets unchanged.
4. Deploy; subscription/traffic pick it up. Existing links/tokens must not
   change; verify hashes. New subscription tokens appear in the admin index
   after the timer (or `systemctl start xray-subscription`).

## Change SNI/domain/cert

Treat these as one change: DNS A/AAAA, the REALITY `serverNames`, the nginx
`server_name`/cert SAN, the stream map, the client profiles and subscription
params/links. Run `xray -test`, `dig`, `openssl s_client`/`curl -v`, and test
an unknown SNI; it must reach web (TLS completes, possibly a cert mismatch),
not a REALITY EOF. Beware `.ru`/Apple/Microsoft serverNames: `xray -test` warns
about GFW blocking; own-domain consistency is deliberate.

## Gotchas

- Kessel is often down; barnard's default xray profile is kessel. If the local
  proxy fails while `xray-finland` is inactive, check `/var/lib/xray/profile`
  and switch to `finland`; don't debug the client config first.
- xray configs are sops; there is no `xray.json` for kessel/mos/jedha. Do not
  create one. The old kessel file and old generations may still exist in store
  history; rotate the REALITY key if that exposure matters.
- `xray-subscription` output is a symlink to a release dir; `ls -la
  /var/lib/xray-subscription` and the admin `index.tsv` are the truth. A
  pepper change changes all tokens; a bad config keeps the previous release.
  The 15-min timer is not a deploy hook; start the unit for immediate output.
- `xray-traffic` resets counters: stored TSV is safe, the slice since the last
  run is not. The first run after an xray restart can be empty.
- `xray`/REALITY: `freedom.domainStrategy` is deprecated; `nonIPQuery` still
  warns. The REALITY own-domain warning is expected for `.ru`; see Routing and
  security invariants above.
- Jedha's direct outbound `finalRules` only allows explicitly listed loopback
  ports; a new mos tunnel inbound without its port added there just fails.
  Mail uses 8444/8445. The jedha `mail-egress` inbound with TLS sniffing is
  deliberate: redsocks sends SOCKS5 with the Yahoo IP, sniffing resets the
  destination to the TLS SNI (`routeOnly: false`), and `mail-direct` resolves
  `imap.mail.yahoo.com` / `smtp.mail.yahoo.com` itself with
  `sockopt.domainStrategy: UseIPv4`; this pins the connection to the allowed
  domain's DNS result instead of trusting the IP from the container. The
  allowed targets go to `mail-direct`, not to `direct`, because `direct`
  carries the loopback allowlist. The mos stream server for `mail.vxrnt.ru`
  sends PROXY protocol through the tunnel; jedha nginx 8444 listens with
  `proxy_protocol` and trusts 127.0.0.1, so `$remote_addr` is the real client.
