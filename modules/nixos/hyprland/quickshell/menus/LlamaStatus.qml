import QtQuick
import Quickshell
import qs
import qs.widgets

// the local model under the bar glyph: what it is doing, the speed over the
// last few seconds, how much of the prompt is left, the context and the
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

    function rate(v, last) {
        if (v >= 0.1)
            return `${v.toFixed(1)} t/s`;
        return last > 0.1 ? `last ${last.toFixed(1)} t/s` : "—";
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
    menuWidth: menu.ch(46)
    hints: [
        ...(model.model !== "" ? [["u", model.unloading ? "unloading…" : "unload"]] : []),
        ["esc", "close"]
    ]

    keys: e => {
        if (key(e, "u")) {
            model.unload();
            return true;
        }
        return false;
    }

    Component.onCompleted: show([])

    body: Component {
        Column {
            id: lines

            width: parent?.width ?? 0
            topPadding: 6
            bottomPadding: 10
            spacing: 4

            Meter {
                width: lines.width
                label: "state"
                text: menu.state()
                value: -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "decode"
                text: menu.rate(menu.model.decodeTps, menu.model.lastDecodeTps)
                value: -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "prefill"
                text: menu.model.phase === "prefill" ? `${Math.round(menu.model.prefillPct * 100)}% · ${menu.model.prefillTps.toFixed(0)} t/s` : menu.rate(0, menu.model.lastPromptTps)
                value: menu.model.phase === "prefill" ? menu.model.prefillPct : -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "context"
                text: `${menu.tokens(menu.model.ctxUsed)} / ${menu.tokens(menu.model.ctxSize)}`
                value: menu.model.ctxSize > 0 ? menu.model.ctxUsed / menu.model.ctxSize : -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "vram"
                text: `${menu.bytes(menu.model.vramUsed)} / ${menu.bytes(menu.model.vramTotal)}`
                value: menu.model.vramTotal > 0 ? menu.model.vramUsed / menu.model.vramTotal : -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "ram"
                text: `${menu.bytes(menu.model.ramUsed)} / ${menu.bytes(menu.model.ramTotal)}`
                value: menu.model.ramTotal > 0 ? menu.model.ramUsed / menu.model.ramTotal : -1
                reserve: true
                labelWidth: 62
                barWidth: 130
                font: menu.rowFont
            }
        }
    }
}
