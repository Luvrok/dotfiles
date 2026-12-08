import QtQuick
import Quickshell
import Quickshell.Io
import qs

// llama-swap in the bar (Llama.qml): the loaded model while it idles, "34t/s"
// while it decodes, "…" while it loads the weights or reads the prompt. dim
// while it idles, orange while it works. a click opens llama-swap's web ui in
// an app window, the power glyph unloads the model now instead of waiting
// for its ttl
Row {
    id: root

    readonly property string icon: "\u{f09cb}"
    // the last answer's speed lingers for a while after the request
    readonly property bool recent: Llama.lastAt > 0

    property int barHeight: Theme.barHeight

    visible: Llama.phase !== "off"
    height: barHeight

    Text {
        id: label

        text: {
            const name = Llama.model;
            if (Llama.phase === "loading")
                return `${root.icon} ${name} …`;
            if (Llama.phase === "gen")
                return Llama.tps >= 1 ? `${root.icon} ${name} ${Math.round(Llama.tps)}t/s` : `${root.icon} ${name} …`;
            if (root.recent)
                return `${root.icon} ${name} ${Math.round(Llama.lastTps)}t/s`;
            return `${root.icon} ${name}`;
        }
        color: Llama.phase === "gen" ? Theme.selBg : Llama.phase === "loading" ? Theme.fg : Theme.dim
        font.family: Theme.barFont
        font.pixelSize: Theme.barFontSize
        verticalAlignment: Text.AlignVCenter
        height: root.barHeight

        Behavior on color {
            ColorAnimation {
                duration: 150
            }
        }

        // weights are loading: pulse until the model answers
        SequentialAnimation on opacity {
            running: Llama.phase === "loading"
            loops: Animation.Infinite
            onRunningChanged: if (!running)
                label.opacity = 1
            NumberAnimation {
                to: 0.3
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
            onClicked: Quickshell.execDetached(["librewolf-app", `${Llama.api}/ui/`])
        }
    }

    // free the vram now, the model comes back on the next request
    Text {
        id: unload

        text: "\u{f0425}"
        color: unloadMouse.containsMouse ? Theme.fg : Theme.dim
        opacity: Llama.unloading ? 0.5 : 1
        font.family: Theme.barFont
        font.pixelSize: Theme.barFontSize
        verticalAlignment: Text.AlignVCenter
        leftPadding: 6
        height: root.barHeight

        MouseArea {
            id: unloadMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: Llama.unload()
        }
    }
}
