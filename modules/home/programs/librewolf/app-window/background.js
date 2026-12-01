// Turns a page into an "app window": firefox's own popup window, which has no
// tabs, no toolbar and no sidebar, so the page takes the whole window.
//
// Three ways in:
//   * Ctrl+Alt+A, from any tab;
//   * "Open in app window" in the page and link context menu;
//   * a page opened by the helper script as about:blank#app-window=<url>:
//     the placeholder window is swapped for a popup of the same size.

const MARK = /^about:blank#app-window=(.*)$/;

// onCreated and onUpdated can both see the same marker tab, and each would
// open a window; one window id is handled once until the swap is done
const opening = new Set();

// the tab's own container is kept, so cookies, localStorage and the
// container's proxy come along
function create(url, cookieStoreId, size) {
  const options = { url, type: "popup" };
  if (cookieStoreId) options.cookieStoreId = cookieStoreId;
  if (size) {
    options.width = size.width;
    options.height = size.height;
  }
  return browser.windows.create(options).catch(() => null);
}

async function fromMarker(tab) {
  const match = tab && tab.url && tab.url.match(MARK);
  if (!match || opening.has(tab.windowId)) return;
  opening.add(tab.windowId);
  try {
    let url;
    try {
      url = decodeURIComponent(match[1]);
    } catch (e) {
      return;
    }
    const win = await browser.windows.get(tab.windowId).catch(() => null);
    if (!win) return;
    const created = await create(url, tab.cookieStoreId, win);
    if (created) await browser.windows.remove(tab.windowId).catch(() => {});
  } finally {
    opening.delete(tab.windowId);
  }
}

browser.tabs.onUpdated.addListener((id, info, tab) => {
  if (info.url || info.status === "complete") fromMarker(tab);
});
browser.tabs.onCreated.addListener(tab => fromMarker(tab));

browser.commands.onCommand.addListener(async command => {
  if (command !== "open-app") return;
  const [tab] = await browser.tabs.query({ active: true, currentWindow: true });
  if (!tab || !tab.url) return;
  const win = await browser.windows.getCurrent().catch(() => null);
  await create(tab.url, tab.cookieStoreId, win);
});

browser.menus.removeAll().then(() =>
  browser.menus.create({
    id: "open-app",
    title: "Open in app window",
    contexts: ["page", "link"],
  }),
);

browser.menus.onClicked.addListener(async (info, tab) => {
  if (info.menuItemId !== "open-app") return;
  const url = info.linkUrl || info.pageUrl;
  if (!url) return;
  const win = await browser.windows.getCurrent().catch(() => null);
  await create(url, tab && tab.cookieStoreId, win);
});
