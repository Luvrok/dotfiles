---
name: electron-app
description: Screenshot a running Electron app and read its console through the electron MCP server over CDP. Use when the target is a desktop Electron app, dev or packaged, and it needs a screenshot, console errors, or a look at its UI.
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

- `mcp__electron__get_electron_window_info` — running apps, windows and their ports. An empty result means no debugging port.
- `mcp__electron__electron_take_screenshot` — base64 image of the window, returned in the result. No file is written unless `outputPath` is passed.
- `mcp__electron__read_electron_logs` — `{"logType": "all", "lines": 100}`; `logType` is `console`, `main`, `renderer` or `all`.

Click, fill and eval tools exist in the same server but are hidden in pi; do not look for them.

## Steps

1. `get_electron_window_info` to confirm the app and port.
2. `read_electron_logs` for errors, then screenshot.
3. Report the exact message and the window it came from.

## Limits

- CDP sees renderer windows, not native menus, tray icons or system dialogs.
- The screenshot is the app window, not the whole desktop.
- Main process logs are only available when the app prints them to the console the server can see.
