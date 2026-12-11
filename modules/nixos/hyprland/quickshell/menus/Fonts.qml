import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.widgets

// the fonts (modules/nixos/appearance.fonts): every name is drawn in its own
// face, so the list is the preview. enter runs font-apply, which repoints the
// state link: kitty reloads at once, the bar and the menus redraw, xwayland
// apps take it from the x resources; gtk and qt apps read their font at start
// and the rebuild owns that value, so they follow on the next switch
Menu {
    id: menu

    property int selected: 0
    property var list: []

    readonly property string current: Theme.fontName
    readonly property int side: menu.ch(26)
    readonly property int columns: Math.min(2, Math.max(1, list.length))

    // h/l move by a cell, j/k by a row (Menu.qml)
    gridColumns: columns
    gridCount: list.length
    onGridMoved: step => selected = menu.gridClamp(selected + step)

    title: "font"
    icon: "\u{f0311}"
    status: current
    statusAccent: true
    lines: 0
    menuWidth: Math.max(ch(46), 24 + columns * (side + 10) + (columns - 1) * 10)
    hints: [["h/j/k/l", "pick"], ["enter", "apply"], ...upHint, ["esc", "close"]]

    signal picked(string name)

    function apply(name) {
        if (name !== "")
            menu.picked(name);
    }

    keys: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            const font = menu.list[menu.selected];
            if (font)
                menu.apply(font);
        } else
            return false;
        return true;
    }

    Component.onCompleted: show([])

    FileView {
        id: file

        path: Quickshell.shellPath("fonts.json")
        onLoaded: menu.list = JSON.parse(text())
    }

    body: Component {
        Flow {
            id: grid

            width: parent?.width ?? 0
            leftPadding: 12
            rightPadding: 12
            topPadding: 6
            bottomPadding: 4
            spacing: 10

            Repeater {
                model: menu.list

                delegate: Rectangle {
                    id: tile

                    required property var modelData
                    required property int index

                    readonly property bool picked: menu.selected === index
                    readonly property bool active: modelData === menu.current

                    width: menu.side
                    height: menu.ch(7)
                    color: "transparent"
                    border.width: picked ? 2 : 1
                    border.color: picked ? Theme.fg : active ? Theme.selBg : Theme.line

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.top: parent.top
                        anchors.topMargin: 8
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        text: tile.modelData
                        color: Theme.fg
                        elide: Text.ElideRight
                        font.family: tile.modelData
                        font.pixelSize: 15
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 10
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 6
                        text: tile.active ? "\u{f00c} the desktop" : "Aa 0123 {} [] () ->"
                        color: tile.active ? Theme.selBg : Theme.dim
                        elide: Text.ElideRight
                        font.family: tile.modelData
                        font.pixelSize: 10
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menu.selected = tile.index;
                            menu.apply(tile.modelData);
                        }
                    }
                }
            }
        }
    }
}
