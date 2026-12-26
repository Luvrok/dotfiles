import QtQuick
import Quickshell
import qs

// the two manual index updates (Mcp.qml): notes and docs. dim when the
// index is fresh, orange when the check says it is behind, bouncing while
// the update runs. a click starts the unit, the polkit rule allows it;
// a right click on docs also refreshes upstream (see Mcp.qml)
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
            model: ["notes", "docs"]

            delegate: Text {
                id: label

                required property string modelData
                readonly property string key: modelData
                readonly property bool dirty: key === "notes" ? Mcp.notesDirty : Mcp.docsDirty
                readonly property bool active: key === "notes" ? Mcp.notesRun : Mcp.docsRun

                text: key === "notes" ? "\u{f040}" : "\u{f02d}"
                color: dirty || active ? Theme.selBg : Theme.dim
                font.family: Theme.font
                font.pixelSize: Theme.barIconSize
                verticalAlignment: Text.AlignVCenter
                height: root.barHeight

                transform: Translate {
                    id: shift
                    y: 0
                }

                // a slow bounce and pulse, not a linear spin. two pixels
                // vanished against a 24 px bar, this is the minimum that reads
                SequentialAnimation {
                    running: label.active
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
                    running: label.active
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
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Mcp.notesRun || Mcp.docsRun ? Qt.ArrowCursor : Qt.PointingHandCursor
                    onClicked: e => Mcp.start(label.key, e.button === Qt.RightButton)
                }
            }
        }
    }
}
