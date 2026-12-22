import QtQuick
import Quickshell
import Quickshell.Hyprland
import qs

// every window of every tag, searched by class and title, the tag it's on
// in the dim column. the focused one is orange, the cursor starts on the
// one focused before it, like alt-tab. enter focuses (hyprland goes to its
// tag and monitor), alt+x closes it
Menu {
    id: menu

    // the windows by row
    property var wins: []

    function cls(t) {
        return t.lastIpcObject?.class ?? t.wayland?.appId ?? "";
    }

    // rebuild while open keeps the typed filter and the cursor on the same
    // window; only a fresh open picks the previous window like alt-tab
    function build() {
        const keep = current >= 0 ? wins[current]?.address ?? "" : "";
        // most recently focused first: hyprland counts focus in focusHistoryID
        const list = Hyprland.toplevels.values.filter(t => t.workspace && t.address).slice();
        const hist = t => t.lastIpcObject?.focusHistoryID ?? 999;
        list.sort((a, b) => hist(a) - hist(b) || a.address.localeCompare(b.address));
        wins = list;
        const focused = Hyprland.activeToplevel;
        active = list.map((t, i) => t === focused ? i : -1).filter(i => i >= 0);
        lines = Math.max(1, Math.min(list.length, 14));
        const rows = list.map(t => `${cls(t) !== "" ? cls(t) + "  " : ""}${t.title}\t${Hypr.tagName(t.workspace)}`);
        if (!visible)
            show(rows, list.length > 1 ? 1 : 0);
        else {
            const at = keep !== "" ? list.findIndex(t => t.address === keep) : -1;
            update(rows, at >= 0 ? at : undefined);
        }
    }

    function addr(t) {
        return `0x${(t?.address ?? "").replace(/^0x/, "")}`;
    }

    title: "windows"
    icon: "\u{f05b2}"
    status: `${wins.length}`
    prompt: "window"
    input: true
    enterHint: "focus"
    actions: [["alt+x", "close"]]
    empty: "no windows"
    menuWidth: ch(90)

    keys: e => {
        if (!key(e, "x", Qt.AltModifier) || current < 0)
            return false;
        const t = wins[current];
        if (t && t.address) {
            Hyprland.dispatch(`hl.dsp.window.close({ window = "address:${addr(t)}" })`);
            refresh.restart();
        }
        return true;
    }

    onAccepted: index => {
        const t = wins[index];
        hide();
        if (t && t.address)
            Hypr.dispatchLater(`hl.dsp.focus({ window = "address:${addr(t)}" })`);
        done();
    }

    // the list after a close, once hyprland has let the window go
    Timer {
        id: refresh
        interval: 150
        onTriggered: {
            Hyprland.refreshToplevels();
            menu.build();
        }
    }

    // toplevels refresh is async: rebuild when the model actually changes
    Connections {
        target: Hyprland.toplevels
        function onValuesChanged() {
            if (menu.visible)
                menu.build();
        }
    }

    Component.onCompleted: {
        Hyprland.refreshToplevels();
        build();
    }
}
