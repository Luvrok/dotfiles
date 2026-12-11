import QtQuick
import Quickshell
import qs

// the local model in the bar: one glyph, no numbers. dim while it sits in
// vram, pulsing while it loads, prefill or decodes; the menu under it has the
// speeds, the prefill progress and the memory. a click opens that menu
Item {
    id: root

    property int barHeight: Theme.barHeight
    // the left edge of the glyph on the screen, for the menu
    signal openAt(int x)

    readonly property bool working: Llama.phase === "prefill" || Llama.phase === "decode"
    readonly property bool pulsing: working || Llama.phase === "loading"

    visible: Llama.phase !== "off"
    implicitWidth: visible ? glyph.implicitWidth + 8 : 0
    width: implicitWidth
    height: barHeight

    Text {
        id: glyph

        anchors.centerIn: parent
        text: "\u{f09cb}"
        color: Llama.phase === "decode" ? Theme.selBg : working ? Theme.fg : Theme.dim
        font.family: Theme.barFont
        font.pixelSize: Theme.barIconSize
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

        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.PointingHandCursor
            onClicked: root.openAt(Math.round(root.mapToItem(null, 0, 0).x))
        }
    }
}
