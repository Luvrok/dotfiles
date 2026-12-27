import QtQuick
import Quickshell
import qs
import qs.widgets

// the local model under the bar glyph: what it is doing, the live decode
// and prefill rates, the context and the memory. the button under the
// meters, or u, unloads the model now instead of waiting for its ttl
Menu {
    id: menu

    readonly property var eng: Llama

    function tokens(n) {
        if (n >= 1000000)
            return (n / 1000000).toFixed(1) + "M";
        if (n >= 1000)
            return (n / 1000).toFixed(1) + "k";
        return `${n}`;
    }

    // up to two decimals, trailing zeros dropped: 15.23 GiB, 11.5 GiB, 16 GiB
    function bytes(n) {
        if (n <= 0)
            return "0";
        const g = n / 1073741824;
        return `${g.toFixed(2).replace(/\.?0+$/, "")} GiB`;
    }

    // the pale second segment: llama's own share of the system row
    readonly property color llamaColor: "#ebdbb2"

    // the gpu edge temperature, in gruvbox dark: cold blue, normal aqua,
    // warm yellow, red at the limit. the rx 7800 xt's temp1_crit is 100 °C
    // (its junction crit is 110 °C, a different sensor), so 95 °C is the
    // last stop before the card throttles, not a number to sit at
    function gpuColor(t) {
        if (t <= 0)
            return Theme.selBg;
        if (t >= 95)
            return Theme.p.danger;
        if (t >= 80)
            return Theme.p.yellow;
        if (t >= 60)
            return Theme.p.aqua;
        return Theme.p.blue;
    }

    // the last finished request, from llama-server's print_timing line: tg,
    // the average over the whole decode, is the number that counts
    function last(v, digits) {
        return v > 0.1 ? `last ${v.toFixed(digits)} t/s` : "";
    }

    function state() {
        if (visionActive)
            return "analyzing image";
        switch (eng.phase) {
        case "loading":
            return "loading the weights";
        case "prefill":
            return "reading the prompt";
        case "decode":
            return "generating";
        case "idle":
            return eng.model === "" ? "no model" : "loaded, idle";
        case "unloaded":
            return "unloaded, wakes on a message";
        default:
            return "off";
        }
    }

    readonly property bool working: eng.phase === "prefill" || eng.phase === "decode" || eng.phase === "loading"

    // a vision model whose projector runs on the cpu (--no-mmproj-offload)
    // encodes the image while the gpu stays idle; text prefill on its target
    // keeps the gpu busy. the image chunk can be anywhere in the prompt, so
    // the state is the quiet gpu during prefill, held for a couple of polls
    // so a stale sample between requests does not flash. a gpu projector is
    // too fast to tell from text prefill without a patch
    readonly property bool visionCandidate: eng.phase === "prefill" && !!eng.visionCpu && eng.gpuBusy < 30
    property bool visionSettled: false
    readonly property bool visionActive: visionCandidate && visionSettled

    onVisionCandidateChanged: if (!visionCandidate)
        visionSettled = false

    Timer {
        interval: 2000
        repeat: false
        running: menu.visionCandidate
        onTriggered: menu.visionSettled = true
    }

    title: "llama"
    icon: "\u{f09cb}"
    status: eng.model !== "" ? eng.model : "off"
    statusAccent: eng.phase !== "off"
    lines: 0
    menuWidth: menu.ch(48)
    // the meters follow the font, like the system menu: a narrow face
    // shortens the label and the bar and the value still fits
    readonly property real labelW: menu.ch(8) + 2
    readonly property real barW: menu.ch(13)
    hints: [
        ...(eng.model !== "" ? [["u", eng.unloading ? "unloading…" : "unload"]] : []),
        ...upHint,
        ["esc", "close"]
    ]

    keys: e => {
        if (key(e, "u")) {
            eng.unload();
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
        property bool indeterminate: false
        property int valueSize: 24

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
            font.pixelSize: tile.valueSize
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

        // the vision encode has no inner progress: a short bar runs along
        // the bottom edge instead. the clip lives on this strip, not the
        // tile: clipping the tile itself ate its left border
        Item {
            id: runnerClip

            visible: tile.indeterminate
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 2
            clip: true

            Rectangle {
                id: runner

                width: Math.round(tile.width * 0.28)
                height: parent.height
                color: Theme.selBg

                NumberAnimation on x {
                    running: tile.indeterminate
                    loops: Animation.Infinite
                    from: -runner.width
                    to: runnerClip.width
                    duration: 1500
                    easing.type: Easing.Linear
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
                    live: menu.eng.phase === "decode"
                    value: menu.eng.decodeTps.toFixed(1)
                    sub: menu.eng.phase === "decode" ? "live 3s" : menu.last(menu.eng.lastDecodeTps, 1)
                }

                StatTile {
                    width: (parent.width - parent.spacing) / 2
                    label: menu.visionActive ? "vision" : "prefill"
                    live: menu.eng.phase === "prefill"
                    value: menu.visionActive ? "mmproj" : `${Math.round(menu.eng.prefillTps)}`
                    valueSize: menu.visionActive ? 18 : 24
                    unit: menu.visionActive ? "" : "t/s"
                    sub: menu.visionActive ? "cpu" : menu.eng.phase === "prefill" ? `${Math.round(menu.eng.prefillPct * 100)}%` : menu.last(menu.eng.lastPromptTps, 0)
                    progress: menu.eng.phase === "prefill" && !menu.visionActive ? menu.eng.prefillPct : -1
                    indeterminate: menu.visionActive
                }
            }

            Meter {
                width: lines.width
                label: "context"
                text: `${menu.tokens(menu.eng.ctxUsed)} / ${menu.tokens(menu.eng.ctxSize)}`
                value: menu.eng.ctxSize > 0 ? menu.eng.ctxUsed / menu.eng.ctxSize : -1
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "ram"
                text: `${menu.bytes(menu.eng.ramUsed)} / ${menu.bytes(menu.eng.ramTotal)}`
                value: menu.eng.ramTotal > 0 ? menu.eng.ramUsed / menu.eng.ramTotal : -1
                subValue: menu.eng.model !== "" && menu.eng.ramTotal > 0 ? menu.eng.llamaRam / menu.eng.ramTotal : -1
                subColor: menu.llamaColor
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            Meter {
                width: lines.width
                label: "vram"
                text: `${menu.bytes(menu.eng.vramUsed)} / ${menu.bytes(menu.eng.vramTotal)}`
                value: menu.eng.vramTotal > 0 ? menu.eng.vramUsed / menu.eng.vramTotal : -1
                subValue: menu.eng.model !== "" && menu.eng.vramTotal > 0 ? menu.eng.llamaVram / menu.eng.vramTotal : -1
                subColor: menu.llamaColor
                reserve: true
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            // the glass: thicker than the hairline meters, the busy percent
            // and the edge temperature, both in the temperature's color,
            // and it slides over the one-second samples. it stays up with
            // no model loaded, so an idle card's temperature is visible
            Meter {
                width: lines.width
                visible: menu.eng.model !== "" || menu.eng.gpuKnown
                label: "gpu"
                text: menu.eng.gpuTemp > 0 ? `${menu.eng.gpuBusy}% · ${menu.eng.gpuTemp}°C` : `${menu.eng.gpuBusy}%`
                value: menu.eng.gpuBusy / 100
                thickness: 9
                animation: 900
                fillColor: menu.gpuColor(menu.eng.gpuTemp)
                textColor: menu.gpuColor(menu.eng.gpuTemp)
                labelWidth: menu.labelW
                barWidth: menu.barW
                font: menu.rowFont
            }

            // the unload, a button under the meters while a model is up
            Item {
                width: lines.width
                height: 36
                visible: menu.eng.model !== ""

                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    anchors.topMargin: 6
                    anchors.bottomMargin: 4
                    color: unloadMouse.containsMouse && !menu.eng.unloading ? Theme.hover : "transparent"
                    border.width: 1
                    border.color: unloadMouse.containsMouse && !menu.eng.unloading ? Theme.border : Theme.line

                    Text {
                        anchors.centerIn: parent
                        text: menu.eng.unloading ? "unloading…" : "unload model · u"
                        color: menu.eng.unloading ? Theme.dim : Theme.fg
                        font: menu.rowFont
                    }

                    MouseArea {
                        id: unloadMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !menu.eng.unloading
                        cursorShape: Qt.PointingHandCursor
                        onClicked: menu.eng.unload()
                    }
                }
            }
        }
    }
}
