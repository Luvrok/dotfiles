---
name: electron-app
description: Screenshot, inspect and drive a running Electron app through the electron MCP server over CDP. Use when the target is a desktop Electron app, dev or packaged, and it needs a screenshot, console errors, UI clicks, form fills or queries.
---

# Electron app inspection

The `electron` MCP server attaches over the Chrome DevTools Protocol. It does not launch or restart apps: the app must already run with a debugging port.

## Start the app

```bash
npm run dev -- --remote-debugging-port=9222
npx electron . --remote-debugging-port=9222
./MyApp --remote-debugging-port=9222
```

Ports 9222-9225 are scanned. If the app is already running without the flag, ask the user to restart it; nothing can attach afterwards.

## Tools

Names are `<server>_<tool>`; the server is `electron`, so most tools start with `electron_electron_`.

- `electron_get_electron_window_info` — running apps, windows and ports. Empty result means no debugging port.
- `electron_list_electron_windows` — window ids, titles, URLs, ports. Pass `targetId` to other tools when several apps or windows are open.
- `electron_electron_take_screenshot` — base64 image in the result; `targetId` or `windowTitle` picks the window.
- `electron_read_electron_logs` — `{"logType": "all", "lines": 100}`; `logType` is `console`, `main`, `renderer` or `all`.
- `electron_electron_click_by_text`, `electron_electron_click_by_selector`, `electron_electron_fill_input`, `electron_electron_select_option`, `electron_electron_press_key` — interaction.
- `electron_electron_find_elements`, `electron_electron_get_page_structure`, `electron_electron_query_text_by_selector` — inspect before acting.
- `electron_electron_eval` — last resort only; prefer the specific tools.

## Steps

1. `get_electron_window_info` to confirm the app and port.
2. `read_electron_logs` for errors, then screenshot.
3. Before clicking, run `find_elements` or `get_page_structure` to get real names and selectors.
4. Report the exact message and the window it came from.

## Pitfalls

- Same-element clicks within ~2 seconds are rejected; wait for each click to return before the next one.
- CDP sees renderer windows, not native menus, tray icons or system dialogs.
- The screenshot is the app window, not the whole desktop.
- Main process logs are only available when the app prints them to the console the server can see.
