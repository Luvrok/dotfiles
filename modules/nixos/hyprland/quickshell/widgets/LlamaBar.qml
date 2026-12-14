import QtQuick
import Quickshell
import qs

// the local engines in the bar: the glyph, and while one decodes its live
// speed. dim while nothing is loaded, pulsing while an engine loads, prefills
// or decodes; the menu under it has the detail. a click opens that menu
Item {
    id: root

    property int barHeight: Theme.barHeight
    // the left edge of the glyph on the screen, for the menu
    signal openAt(int x)

    // either engine turns the glyph on: llama-swap or rustingstrata
    readonly property bool llamaLive: Llama.phase === "decode"
    readonly property bool strataLive: Strata.phase === "decode"
    readonly property bool live: llamaLive || strataLive
    // with both decoding at once (they should not) llama gets the number
    readonly property double liveTps: llamaLive ? Llama.decodeTps : Strata.decodeTps
    readonly property bool working: Llama.phase === "prefill" || Llama.phase === "decode" || Strata.phase === "prefill" || Strata.phase === "decode"
    readonly property bool pulsing: working || Llama.phase === "loading" || Strata.phase === "loading"

    // always in the bar: the menu has the state even with no model up
    visible: true
    implicitWidth: row.implicitWidth + 8
    width: implicitWidth
    height: barHeight

    Row {
        id: row
        anchors.centerIn: parent
        spacing: root.live ? 3 : 0

        Text {
            id: glyph

            text: "\u{f09cb}"
            color: root.live ? Theme.selBg : root.working ? Theme.fg : Theme.dim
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
        // request's final average (tg) is in the menu after it ends. the
        // width is the text's own: a fixed 60 left a blank strip after a
        // two-digit rate, and the row is centered, so the empty box looked
        // like a gap between the speed and the separator
        Text {
            id: speed

            visible: root.live
            width: root.live ? Math.ceil(speed.implicitWidth) : 0
            text: `${Math.round(root.liveTps)} t/s`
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
