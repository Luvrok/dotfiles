import QtQuick
import Quickshell
import qs
import qs.widgets

// the local model under the bar glyph: what it is doing, the live decode
// and prefill rates, the context and the memory. the button under the
// meters, or u, unloads the model now instead of waiting for its ttl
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

    // the last finished request, from llama-server's print_timing line: tg,
    // the average over the whole decode, is the number that counts
    function last(v, digits) {
        return v > 0.1 ? `last ${v.toFixed(digits)} t/s` : "";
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

    readonly property bool working: model.phase === "prefill" || model.phase === "decode" || model.phase === "loading"

    title: "llama"
    icon: "\u{f09cb}"
    status: model.model !== "" ? model.model : "off"
    statusAccent: model.phase !== "off"
    lines: 0
    menuWidth: menu.ch(48)
    // the meters follow the font, like the system menu: a narrow face
    // shortens the label and the bar and the value still fits
    readonly property real labelW: menu.ch(8) + 2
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

    // one of the two big cards at the top: the live number while the phase
    // runs, no data and the last request otherwise. the prefill card fills
    // its bottom edge as the prompt is read
    component StatTile: Rectangle {
        id: tile

        property string label: ""
        property bool live: false
        property string value: ""
        property string unit: "t/s"
        property string sub: ""
        property real progress: -1

        implicitHeight: 68
        color: live ? Qt.rgba(Theme.selBg.r, Theme.selBg.g, Theme.selBg.b, 0.06) : "transparent"
        border.width: 1
        border.color: live ? Theme.border : Theme.line

        Behavior on color {
            ColorAnimation {
                duration: 200
            }
        }

        Behavior on border.color {
            ColorAnimation {
                duration: 200
            }
        }

        Text {
            x: 10
            y: 7
            text: tile.label
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
        }

        Text {
            anchors.right: parent.right
            anchors.rightMargin: 10
            y: 7
            text: tile.sub
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 9
        }

        Text {
            id: valueText

            x: 10
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 4
            visible: tile.live
            text: tile.value
            color: Theme.fg
            font.family: Theme.font
            font.pixelSize: 24
        }

        Text {
            anchors.left: valueText.right
            anchors.leftMargin: 4
            anchors.baseline: valueText.baseline
            visible: tile.live
            text: tile.unit
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 10
        }

        Text {
            x: 10
            anchors.verticalCenter: parent.verticalCenter
            anchors.verticalCenterOffset: 4
            visible: !tile.live
            text: "no data"
            color: Theme.dim
            font.family: Theme.font
            font.pixelSize: 11
        }

        // the prefill's progress, a hairline along the bottom edge
        Rectangle {
            visible: tile.progress >= 0
            anchors.left: parent.left
            anchors.bottom: parent.bottom
            width: Math.round(parent.width * Math.max(0, Math.min(1, tile.progress)))
            height: 2
            color: Theme.selBg

            Behavior on width {
                NumberAnimation {
                    duration: 400
                    easing.type: Easing.OutCubic
                }
            }
        }
    }

    body: Component {
        Column {
            id: lines

            // the window's width, not the loader's
            width: menu.implicitWidth - 2
            topPadding: 8
            bottomPadding: 10
            spacing: 9

            // the short state line, small and out of the meters' way
            Row {
                x: 12
                spacing: 6

                Rectangle {
                    width: 5
                    height: 5
                    anchors.verticalCenter: parent.verticalCenter
                    color: menu.working ? Theme.selBg : Theme.dim
                }

                Text {
                    text: menu.state()
                    color: Theme.dim
                    font.family: Theme.font
                    font.pixelSize: 9
                    anchors.verticalCenter: parent.verticalCenter
                }
            }

            // the two numbers that move: decode and prefill
            Row {
                x: 12
                width: lines.width - 24
                spacing: 8

                StatTile {
                    width: (parent.width - parent.spacing) / 2
                    label: "decode"
                    live: menu.model.phase === "decode"
                    value: menu.model.decodeTps.toFixed(1)
                    sub: menu.model.phase === "decode" ? "live 3s" : menu.last(menu.model.lastDecodeTps, 1)
                }

                StatTile {
                    width: (parent.width - parent.spacing) / 2
                    label: "prefill"
                    live: menu.model.phase === "prefill"
                    value: `${Math.round(menu.model.prefillTps)}`
                    sub: menu.model.phase === "prefill" ? `${Math.round(menu.model.prefillPct * 100)}%` : menu.last(menu.model.lastPromptTps, 0)
                    progress: menu.model.phase === "prefill" ? menu.model.prefillPct : -1
                }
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

            // the glass: thicker than the hairline meters, the orange part
            // is the busy percent, and it slides over the one-second samples
            Meter {
                width: lines.width
                visible: menu.model.model !== ""
                label: "gpu"
                text: `${menu.model.gpuBusy}%`
                value: menu.model.gpuBusy / 100
                thickness: 9
                animation: 900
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
