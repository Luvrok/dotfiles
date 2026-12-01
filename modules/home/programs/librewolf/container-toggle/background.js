// Ctrl+Alt+Q: move the current tab between the default container and the
// one named below, so a page can be reopened behind the vpn proxy and back
// with the same key. firefox cannot change a tab's container in place, so
// the tab is recreated with the other cookie store; history is lost, like
// the "reopen in container" menu items.

const CONTAINER = "vpn";
const DEFAULT = "firefox-default";

browser.commands.onCommand.addListener(async command => {
  if (command !== "toggle-container") return;
  const [tab] = await browser.tabs.query({ active: true, currentWindow: true });
  if (!tab || !tab.url) return;

  const found = await browser.contextualIdentities
    .query({ name: CONTAINER })
    .catch(() => []);
  const vpn = found[0];
  if (!vpn) return;

  const target = tab.cookieStoreId === vpn.cookieStoreId ? DEFAULT : vpn.cookieStoreId;
  const created = await browser.tabs
    .create({
      url: tab.url,
      cookieStoreId: target,
      windowId: tab.windowId,
      index: tab.index,
      active: true,
      pinned: tab.pinned,
      muted: tab.mutedInfo ? tab.mutedInfo.muted : false,
    })
    .catch(() => null);
  if (created) await browser.tabs.remove(tab.id).catch(() => {});
});
