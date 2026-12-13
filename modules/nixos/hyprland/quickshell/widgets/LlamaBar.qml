import QtQuick
import Quickshell
import qs

// the local model in the bar: the glyph, and while it decodes its live
// speed. dim while it sits in vram or no model is up, pulsing while it
// loads, prefills or decodes; the menu under it has the detail. a click
// opens that menu
Item {
    id: root

    property int barHeight: Theme.barHeight
    // the left edge of the glyph on the screen, for the menu
    signal openAt(int x)

    readonly property bool working: Llama.phase === "prefill" || Llama.phase === "decode"
    readonly property bool pulsing: working || Llama.phase === "loading"
    readonly property bool live: Llama.phase === "decode"

    // always in the bar: the menu has the state even with no model up
    visible: true
    implicitWidth: row.implicitWidth + 8
    width: implicitWidth
    height: barHeight

    Row {
        id: row
        anchors.centerIn: parent
        spacing: 3

        Text {
            id: glyph

            text: "\u{f09cb}"
            color: Llama.phase === "decode" ? Theme.selBg : working ? Theme.fg : Theme.dim
            font.family: Theme.barFont
            font.pixelSize: Theme.barIconSize
            height: root.barHeight
            verticalAlignment: Text.AlignVCenter

            Behavior on color {
                ColorAnimation {
                    duration: 150
                }
            }

            SequentialAnimation on opacity {
                running: root.pulsing
                loops: Animation.Infinite
                onRunningChanged: if (!running)
                    glyph.opacity = 1
                NumberAnimation {
                    to: 0.35
                    duration: 500
                    easing.type: Easing.InOutSine
                }
                NumberAnimation {
                    to: 1
                    duration: 500
                    easing.type: Easing.InOutSine
                }
            }
        }

        // the live decode rate, the same 3 s window the menu shows; the
        // request's final average (tg) is in the menu after it ends. a fixed
        // width keeps the glyph from shifting while the number changes
        Text {
            id: speed

            visible: root.live
            width: 60
            text: `${Math.round(Llama.decodeTps)} t/s`
            color: Theme.selBg
            font.family: Theme.barFont
            font.pixelSize: Theme.barFontSize
            height: root.barHeight
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignLeft
        }
    }

    MouseArea {
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        onClicked: root.openAt(Math.round(root.mapToItem(null, 0, 0).x))
    }
}
