import QtQuick
import Quickshell
import qs

// the two manual index updates (Mcp.qml): notes and docs. dim when the
// index is fresh, orange when the check says it is behind, bouncing while
// the update runs. a click starts the unit, the polkit rule allows it
Item {
    id: root

    property int barHeight: Theme.barHeight

    implicitWidth: row.implicitWidth
    implicitHeight: barHeight
    width: implicitWidth
    height: barHeight

    Row {
        id: row
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6

        Repeater {
            model: [
                {
                    key: "notes",
                    icon: "\u{f040}",
                    dirty: Mcp.notesDirty,
                    run: Mcp.notesRun
                },
                {
                    key: "docs",
                    icon: "\u{f02d}",
                    dirty: Mcp.docsDirty,
                    run: Mcp.docsRun
                }
            ]

            delegate: Text {
                id: label

                required property var modelData

                text: modelData.icon
                color: modelData.dirty || modelData.run ? Theme.selBg : Theme.dim
                font.family: Theme.barFont
                font.pixelSize: Theme.barFontSize
                verticalAlignment: Text.AlignVCenter
                height: root.barHeight

                transform: Translate {
                    id: shift
                    y: 0
                }

                // a slow bounce and pulse, not a linear spin. two pixels
                // vanished against a 24 px bar, this is the minimum that reads
                SequentialAnimation {
                    running: modelData.run
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        shift.y = 0
                    NumberAnimation {
                        target: shift
                        property: "y"
                        to: -3
                        duration: 180
                        easing.type: Easing.OutQuad
                    }
                    NumberAnimation {
                        target: shift
                        property: "y"
                        to: 0
                        duration: 260
                        easing.type: Easing.InOutSine
                    }
                }

                SequentialAnimation on opacity {
                    running: modelData.run
                    loops: Animation.Infinite
                    onRunningChanged: if (!running)
                        label.opacity = 1
                    NumberAnimation {
                        to: 0.35
                        duration: 450
                        easing.type: Easing.InOutSine
                    }
                    NumberAnimation {
                        to: 1
                        duration: 450
                        easing.type: Easing.InOutSine
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    cursorShape: Mcp.notesRun || Mcp.docsRun ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: Mcp.start(modelData.key)
                }
            }
        }
    }
}
