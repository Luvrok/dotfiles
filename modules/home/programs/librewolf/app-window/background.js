// a page opened by librewolf-app comes as about:blank#tf-app=<url>. the
// window that carries it is a placeholder: the page goes into a popup
// window (firefox's own chrome-less window) that takes the placeholder's
// size, then the placeholder is closed. popups have no tabs, no toolbar
// and no sidebar, so nothing needs hiding in css.

const MARK = /^about:blank#tf-app=(.*)$/;

async function openApp(tab) {
  const match = tab && tab.url && tab.url.match(MARK);
  if (!match) return;
  let url;
  try {
    url = decodeURIComponent(match[1]);
  } catch (e) {
    return;
  }
  const win = await browser.windows.get(tab.windowId).catch(() => null);
  const created = await browser.windows
    .create({
      url,
      type: "popup",
      width: win && win.width,
      height: win && win.height,
    })
    .catch(() => null);
  if (created) await browser.windows.remove(tab.windowId).catch(() => {});
}

browser.tabs.onUpdated.addListener((id, info, tab) => {
  if (info.url || info.status === "complete") openApp(tab);
});
browser.tabs.onCreated.addListener(tab => openApp(tab));

// Ctrl+Alt+A in any window: the current page as an app window, in the tab's
// own container, so cookies, localStorage and the container's proxy stay
browser.commands.onCommand.addListener(async command => {
  if (command !== "open-app") return;
  const [tab] = await browser.tabs.query({ active: true, currentWindow: true });
  if (!tab || !tab.url) return;
  const win = await browser.windows.getCurrent();
  const options = {
    url: tab.url,
    type: "popup",
    width: win.width,
    height: win.height,
  };
  if (tab.cookieStoreId) options.cookieStoreId = tab.cookieStoreId;
  await browser.windows.create(options);
});
