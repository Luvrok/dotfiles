import QtQuick
import Quickshell
import Quickshell.Io
import qs

// llama-swap in the bar (Llama.qml): the loaded model while it idles, "34t/s"
// while it decodes, "…" while it loads the weights or reads the prompt. dim
// while it idles, orange while it works. a click opens llama-swap's web ui
Text {
    id: root

    readonly property string icon: "\u{f09cb}"
    // the last answer's speed lingers for a while after the request
    readonly property bool recent: Llama.lastAt > 0

    property int barHeight: Theme.barHeight

    visible: Llama.phase !== "off"
    text: {
        const name = Llama.model;
        if (Llama.phase === "loading")
            return `${icon} ${name} …`;
        if (Llama.phase === "gen")
            return Llama.tps >= 1 ? `${icon} ${name} ${Math.round(Llama.tps)}t/s` : `${icon} ${name} …`;
        if (recent)
            return `${icon} ${name} ${Math.round(Llama.lastTps)}t/s`;
        return `${icon} ${name}`;
    }
    color: Llama.phase === "gen" ? Theme.selBg : Llama.phase === "loading" ? Theme.fg : Theme.dim
    font.family: Theme.barFont
    font.pixelSize: Theme.barFontSize
    verticalAlignment: Text.AlignVCenter
    height: barHeight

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
            root.opacity = 1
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
