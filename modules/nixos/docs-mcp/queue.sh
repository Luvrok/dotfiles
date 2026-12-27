# docs-mcp-queue <dir>... — scrape the libraries agents queued in <dir>.
#
# A missing library is queued by hand, with root: a JSON file in
# /var/lib/docs-mcp-queue/now (immediate) or .../pending (deferred). The
# whole queue tree is root-only — agents run as the desktop user, cannot
# write here at all, and only ever propose a library to the user in chat;
# whether and when it gets indexed is the user's manual decision. The
# queue units are not auto-enabled for now. mcp-update runs this script
# on the GPU when the user starts it
# embed (OPENAI_API_BASE is already pointed there) under the update lock, so
# it never runs next to a bar update. A queued library is hand-added as far
# as sync.sh is concerned: the sources sync never removes it, the done/
# record here is its provenance, and promoting it into sources.nix later
# makes it managed like the rest.
#
# Request JSON: {"name": "...", "url": "https://...", "description": "...",
#   "version": "...", "maxPages": 1000, "scope": "subpages",
#   "include": ["pattern"], "exclude": ["pattern"]}
# name and url are required; everything else defaults to the scraper's own.
# Only https urls on public hosts are accepted (no credentials in the host,
# no loopback or RFC1918 host names) and only regular files are read, so a
# queue file can never point the scraper at a local file or the LAN; the
# scraper's own network policy refuses private targets a second time.
# Scraped always with --replace, so re-queueing a name rebuilds it. Records
# and logs land in done/ or failed/ under unique names. now/ and pending/
# are group-writable for the agent; running/, done/ and failed/ are
# root-only, so no log redirect or record move can follow an agent symlink.

queue_root=/var/lib/docs-mcp-queue
failed=0

# leftovers of a run that died mid-scrape (kill, timeout): the request goes
# back to pending/ for the next trigger, its log to failed/
shopt -s nullglob
stale=("$queue_root"/running/*.json)
stale_logs=("$queue_root"/running/*.log)
shopt -u nullglob
for file in "${stale[@]}"; do
  dest="$queue_root/pending/$(date +%s%N)-$$-${file##*/}"
  mv "$file" "$dest" 2>/dev/null || true
done
for file in "${stale_logs[@]}"; do
  mv "$file" "$queue_root/failed/$(date +%s%N)-$$-${file##*/}" 2>/dev/null || true
done

# shellcheck disable=SC2016 # $hp/$this below are jq variables, not shell ones
valid='type == "object"
  and (.name | type == "string" and test("^[A-Za-z0-9][A-Za-z0-9._-]*$"))
  and (.url | type == "string" and test("^https://")
    and (split("://")[1] | split("/")[0] as $hp
      | ($hp | test("^[^/@]+$")
        and ((if startswith("[") then .[0:(index("]") + 1)] else split(":")[0] end)
          | test("^localhost$|^0\\.0\\.0\\.0$|^\\[::1\\]$|^127\\.|^10\\.|^192\\.168\\.|^172\\.(1[6-9]|2[0-9]|3[01])\\.")
          | not))))
  and (((if has("description") then .description else "" end) | type == "string"))
  and (((if has("version") then .version else "" end) | type == "string" and test("^[^ \t\r\n\"<>]*$")))
  and (((if has("maxPages") then .maxPages else 1000 end) | type == "number" and . >= 1 and . <= 10000 and . == floor))
  and (((if has("scope") then .scope else "subpages" end) | IN("subpages", "hostname", "domain")))
  and (((if has("include") then .include else [] end) | type == "array" and all(type == "string" and test("^[^\\n\\r\\t]+$"))))
  and (((if has("exclude") then .exclude else [] end) | type == "array" and all(type == "string" and test("^[^\\n\\r\\t]+$"))))'

for dir in "$@"; do
  [ -d "$dir" ] || continue
  shopt -s nullglob
  files=("$dir"/*.json)
  shopt -u nullglob
  for file in "${files[@]}"; do
    base="${file##*/}"
    # claim by rename onto a fresh root-owned name in running/: a file
    # another run took first is skipped, and records never collide
    running=$(mktemp "$queue_root/running/queue-XXXXXX.json")
    mv "$file" "$running" 2>/dev/null || continue
    stem="${running##*/}"
    stem="${stem%.json}"
    log="$queue_root/running/$stem.log"
    stamp="$(date +%s%N)-$$"

    # only a regular file is ever read; a symlink or fifo the agent planted
    # is filed away unread (the move itself follows nothing)
    if ! { [ -f "$running" ] && [ ! -L "$running" ]; }; then
      echo "docs-mcp-queue: $base is not a regular file, marked failed" >&2
      mv "$running" "$queue_root/failed/$stamp-$base"
      failed=$((failed + 1))
      continue
    fi

    if ! jq -e "$valid" "$running" >/dev/null 2>&1; then
      echo "docs-mcp-queue: $base is not a valid request, marked failed" >&2
      jq . "$running" >"$queue_root/failed/$stamp-$stem.log" 2>/dev/null || true
      mv "$running" "$queue_root/failed/$stamp-$base"
      failed=$((failed + 1))
      continue
    fi

    name=$(jq -r .name "$running")
    args=(--max-pages="$(jq -r 'if has("maxPages") then .maxPages else 1000 end' "$running")" --scope="$(jq -r 'if has("scope") then .scope else "subpages" end' "$running")")
    version=$(jq -r 'if has("version") then .version else "" end' "$running")
    [ -n "$version" ] && args+=(--version="$version")
    while IFS= read -r pattern; do
      args+=("--include-pattern=$pattern")
    done < <(jq -r '(if has("include") then .include else [] end)[]' "$running")
    while IFS= read -r pattern; do
      args+=("--exclude-pattern=$pattern")
    done < <(jq -r '(if has("exclude") then .exclude else [] end)[]' "$running")

    rc=0
    # || rc=$? keeps errexit (writeShellApplication adds it) from killing
    # the run on the first failed scrape; the failed/ branch below is the
    # whole point of capturing the code
    {
      echo "docs-mcp-queue: scraping $name"
      docs-mcp scrape "$name" "$(jq -r .url "$running")" "${args[@]}" --replace </dev/null
    } >"$log" 2>&1 || rc=$?

    if [ "$rc" -eq 0 ]; then
      mv "$running" "$queue_root/done/$stamp-$base"
      mv "$log" "$queue_root/done/$stamp-$stem.log"
      echo "docs-mcp-queue: indexed $name, record in done/$stamp-$base"
    else
      mv "$running" "$queue_root/failed/$stamp-$base"
      mv "$log" "$queue_root/failed/$stamp-$stem.log"
      echo "docs-mcp-queue: scraping $name failed (exit $rc), see the failed/ log" >&2
      failed=$((failed + 1))
    fi
  done
done

exit "$failed"
