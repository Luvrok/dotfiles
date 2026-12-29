---
name: radarr-import
description: Download a manually found torrent (magnet from a tracker) into qBittorrent and import it into Radarr, instead of hand-rolled curl and sqlite checks. Use when the user picks a release from a tracker screenshot (1337x, The Pirate Bay, RuTracker, Uindex), wants it in Radarr, or asks about digital release dates, HDR/SDR, or which release to take. Covers lookup, choosing a release, adding with category radarr, waiting, importing, and verifying with ffprobe.
---

# Radarr import of a manually found torrent

The script is `scripts/radarr_import.py` (Python 3, stdlib only). Run it with
`python3 <skill-dir>/scripts/radarr_import.py <subcommand>`. The API key is
never hard-coded: read it from Settings > General in the Radarr UI
(input `name=apiKey`) and pass it as `RADARR_API_KEY` in the environment.

## Facts this skill is built on

- Radarr's qBittorrent client uses category `radarr` and download folder
  `/media/outer-1/downloads/radarr`. A torrent added manually without those
  is invisible to Radarr's queue and Manual Import stays empty.
- `add` must set `category` and `savepath` at add time (`downloadDir` as fallback). `setDownloadFolder`
  does not exist in this qBittorrent build; `setCategory` wants `hashes`,
  not `hash`. `urls` works for adding; `magnetUri` gave `Conflict`.
- A manually added torrent is not in Radarr's queue, so the UI has no Import
  button. `POST /api/v3/manualimport` only reprocesses items. The real
  import is a command: `POST /api/v3/command` with
  `{name: "ManualImport", files: [...], importMode: "auto"}`.
- With category + savepath set at add time, Radarr's periodic import scan often imports the file by itself (Fjord, 2026-12-29). Run `check` before `import`; `import` is the fallback when it did not.
- The movie must already exist in Radarr (Add New in the UI). Import needs
  an existing movie record; the script errors clearly when it is missing.
- `digitalRelease` in `lookup` is TMDb data via Radarr/SkyHook, not tracker
  data. `status` `inCinemas` + `digitalRelease` null means no WEB-DL yet.
- 10-bit alone is not HDR. SDR is BT.709 primaries/transfer; HDR/DV is
  BT.2020 + PQ + ST 2086. Verify with `probe`, not with the release name.
- A release's weight is mostly video bitrate, not audio: one EAC3 5.1 track
  is ~0.7 GB per 147 minutes. Compare total Mb/s before blaming dub audio.
- A 2160p WEBRip at ~6 GB (~5 Mb/s) is weaker per pixel than a 1080p
  encode at ~6.5 Mb/s. Resolution alone does not win on a 2560x1440 monitor.

## Flow

1. **Check the film.** `RADARR_API_KEY=... python3 scripts/radarr_import.py lookup "Title"`.
   Report `release`, `digital`, `status`. If `digital` is null and status is
   `inCinemas`, say no WEB-DL exists yet.
2. **Choose a release from the user's screenshot.** Prefer SDR, no HDR/DV,
   no dub unless the user asked for one, highest video bitrate for the
   resolution. Show the bitrate comparison before picking.
3. **Find the exact torrent on the tracker named in the screenshot** in the
   built-in browser. The user passes captchas. Take the magnet from the
   torrent page (INFOHASH / MAGNET DOWNLOAD), with the full tracker list.
   If metadata stalls at `metaDL`, re-add with the full magnet.
4. **Add.** `python3 scripts/radarr_import.py add '<magnet>'`.
5. **Wait.** `python3 scripts/radarr_import.py wait <hash>` (polls every
   30 s). Speed ramps up from near zero; do not judge by the first check.
6. **Import.** `RADARR_API_KEY=... python3 scripts/radarr_import.py import <hash>`
   (add `--movie-id N` if the auto-detected movie is wrong). The script
   verifies `hasFile=True` and a changed `movieFileId` itself.
7. **Verify.** `RADARR_API_KEY=... python3 scripts/radarr_import.py check <movie-id>`
   (it prints the video `file=` path, not just the movie folder), then
   `python3 scripts/radarr_import.py probe "<that file path>"`. Confirm
   SDR, resolution, and audio (codec, channels, language) before reporting done.

## Don't

- Do not import by hand with a hard link into the movies folder and call it
  imported: Radarr registers nothing. Use `import`.
- Do not delete the in-progress download to retry; re-add only when
  `metaDL` stalls, and then with the full tracker list.
- Do not put the Radarr API key in dotfiles or in a note: it is public.
  Pass it via the environment, read from the UI when needed.
- Do not report "imported" from the command's queue response alone: wait
  for `hasFile=True` from `check`/`import`.
