import QtQuick
import Quickshell
import qs
import qs.widgets

// the local model under the bar glyph: what it is doing, the speed over the
// last few seconds, the prefill, the context and the memory. the button under
// the meters, or u, unloads the model now instead of waiting for its ttl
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
    // the meters follow the font, like the system menu: a narrow face
    // shortens the label and the bar and the value still fits
    readonly property real labelW: menu.ch(7) + 2
    readonly property real barW: menu.ch(13)
    hints: [
        ...(model.model !== "" ? [["u", model.unloading ? "unloading…" : "unload"]] : []),
        ...upHint,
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

            // the window's width, not the loader's
            width: menu.implicitWidth - 2
            topPadding: 6
            bottomPadding: 10
            spacing: 6

            Meter {
                width: lines.width
                label: "state"
                text: menu.state()
                value: -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "decode"
                text: menu.rate(menu.model.decodeTps, menu.model.lastDecodeTps)
                value: -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "prefill"
                text: menu.model.phase === "prefill" ? `${Math.round(menu.model.prefillPct * 100)}% · ${menu.model.prefillTps.toFixed(0)} t/s` : menu.rate(0, menu.model.lastPromptTps)
                value: menu.model.phase === "prefill" ? menu.model.prefillPct : -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "context"
                text: `${menu.tokens(menu.model.ctxUsed)} / ${menu.tokens(menu.model.ctxSize)}`
                value: menu.model.ctxSize > 0 ? menu.model.ctxUsed / menu.model.ctxSize : -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "vram"
                text: `${menu.bytes(menu.model.vramUsed)} / ${menu.bytes(menu.model.vramTotal)}`
                value: menu.model.vramTotal > 0 ? menu.model.vramUsed / menu.model.vramTotal : -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "ram"
                text: `${menu.bytes(menu.model.ramUsed)} / ${menu.bytes(menu.model.ramTotal)}`
                value: menu.model.ramTotal > 0 ? menu.model.ramUsed / menu.model.ramTotal : -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            // the unload, a button under the meters while a model is up
            Item {
                width: lines.width
                height: 36
                visible: menu.model.model !== ""

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 6
                    anchors.bottomMargin: 4
                    color: unloadMouse.containsMouse && !menu.model.unloading ? Theme.hover : "transparent"
                    border.width: 1
                    border.color: unloadMouse.containsMouse && !menu.model.unloading ? Theme.border : Theme.line

                    Text {
                        anchors.centerIn: parent
                        text: menu.model.unloading ? "unloading…" : "unload model · u"
                        color: menu.model.unloading ? Theme.dim : Theme.fg
                        font: menu.rowFont
                    }

                    MouseArea {
                        id: unloadMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !menu.model.unloading
                        cursorShape: Qt.PointingHandCursor
                        onClicked: menu.model.unload()
                    }
                }
            }
        }
    }
}
