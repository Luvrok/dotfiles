import QtQuick
import Quickshell
import qs
import qs.widgets

// the local model under the bar glyph: what it is doing, the server's own
// smoothed speeds, how much of the prompt is left, the context and the
// memory. u stops the model now instead of waiting for its ttl
Menu {
    id: menu

    readonly property var model: Llama

    function tokens(n) {
        if (n >= 1000000)
            return (n / 1000000).toFixed(1) + "M";
        if (n >= 1000)
            return (n / 1000).toFixed(1) + "k";
        return `${n}`;
    }

    function bytes(n) {
        if (n <= 0)
            return "0";
        const g = n / 1073741824;
        return g >= 10 ? `${Math.round(g)} GiB` : `${g.toFixed(1)} GiB`;
    }

    function rate(v) {
        return v >= 0.1 ? `${v.toFixed(1)} t/s` : "—";
    }

    function state() {
        switch (model.phase) {
        case "loading":
            return "loading the weights";
        case "prefill":
            return "reading the prompt";
        case "decode":
            return "generating";
        case "idle":
            return "loaded, idle";
        default:
            return "off";
        }
    }

    title: "llama"
    icon: "\u{f09cb}"
    status: model.model !== "" ? model.model : "off"
    statusAccent: model.phase !== "off"
    lines: 0
    menuWidth: menu.ch(56)
    hints: [
        ...(model.model !== "" ? [["u", model.unloading ? "unloading…" : "unload"]] : []),
        ["esc", "close"]
    ]

    Component.onCompleted: show([])

    keys: e => {
        if (key(e, "u")) {
            model.unload();
            return true;
        }
        return false;
    }

    body: Component {
        Column {
            id: lines

            width: parent?.width ?? 0
            topPadding: 2
            bottomPadding: 8

            Meter {
                width: lines.width
                label: "state"
                text: menu.state()
                value: -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "decode"
                text: menu.rate(menu.model.decodeTps)
                info: menu.model.lastDecodeTps > 0.1 ? `last ${menu.rate(menu.model.lastDecodeTps)}` : ""
                value: -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "prefill"
                text: menu.model.phase === "prefill" ? `${menu.rate(menu.model.promptTps)} · ${menu.tokens(menu.model.prefillLeft)} left` : menu.rate(menu.model.lastPromptTps)
                value: menu.model.phase === "prefill" ? menu.model.prefillPct : -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "context"
                text: `${menu.tokens(menu.model.ctxUsed)} / ${menu.tokens(menu.model.ctxSize)}`
                info: menu.model.promptCached > 0 ? `${menu.tokens(menu.model.promptCached)} cached` : ""
                value: menu.model.ctxSize > 0 ? menu.model.ctxUsed / menu.model.ctxSize : -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "vram"
                text: `${menu.bytes(menu.model.vramUsed)} / ${menu.bytes(menu.model.vramTotal)}`
                value: menu.model.vramTotal > 0 ? menu.model.vramUsed / menu.model.vramTotal : -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "ram"
                text: `${menu.bytes(menu.model.ramUsed)} / ${menu.bytes(menu.model.ramTotal)}`
                value: menu.model.ramTotal > 0 ? menu.model.ramUsed / menu.model.ramTotal : -1
                labelWidth: 58
                barWidth: 150
                font: menu.rowFont
            }
        }
    }
}
