---
name: web-screenshot
description: Screenshot a web page and read its browser console through the Playwright MCP server, including local file:// pages. Use when asked to look at a page, check how HTML renders, capture a screenshot, or find JavaScript errors.
---

# Web page screenshots

The `playwright` MCP server runs headless Chromium at 1600x900 and allows `file://`. It is already configured: do not start chromium or firefox from bash, install Playwright, or write a screenshot script.

## Tools

Tools are named `<server>_<tool>`:

- `playwright_browser_navigate` — open `file:///abs/path.html` or an http(s) URL. The result gives the page title and console message count.
- `playwright_browser_wait_for` — `{"time": 3}` seconds (max 30), or `{"text": "..."}`, or `{"textGone": "..."}`.
- `playwright_browser_take_screenshot` — without `filename` the image comes back in the result; with `filename` it is saved in the session directory and must be read with `read`.
- `playwright_browser_console_messages` — `{"level": "error"}`; `{"all": true}` for everything since navigation.
- `playwright_browser_close` — close the browser when the task is done. The server keeps it for an hour otherwise, and a page with an animation can spin the headless GPU at hundreds of percent CPU.

The same server also has `playwright_browser_click`, `playwright_browser_fill_form`, `playwright_browser_evaluate`, `playwright_browser_snapshot`, `playwright_browser_network_requests` and tab management. Use `browser_snapshot` before clicking when you need element refs.

## Steps

1. Navigate. A blank page with console errors is a JS failure, not a layout problem.
2. Wait for animations or async drawing. Never sleep in bash.
3. Screenshot without `filename` when you only need to look at it.
4. For an error, report the exact message and source line from the console.
5. Call `playwright_browser_close` at the end, even after a failed page. Do not leave the browser for the idle timeout.

## Failures

- `Access to "file:" protocol is blocked` means the server started without `--allow-unrestricted-file-access`. Report it, do not retry with another browser.
- Console output is cumulative since navigation; `all: true` includes messages from before the last reload.
