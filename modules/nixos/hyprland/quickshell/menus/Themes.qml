import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.widgets

// the themes (modules/nixos/appearance): a swatch each, the one in use gets
// the orange border. enter runs theme-apply, which repoints the state link
// and refreshes what is already running: the bar and the menus fade over,
// kitty reloads, the running neovims switch colorscheme, the xwayland apps
// pick it up, and gtk and qt apps follow on their next start. the choice
// lasts until the next rebuild, which puts the configured theme back
Menu {
    id: menu

    property int selected: 0
    property var list: []

    readonly property string current: Theme.themeName
    readonly property int side: menu.ch(13)
    readonly property int columns: Math.min(3, Math.max(1, list.length))

    // h/l move by a cell, j/k by a row (Menu.qml)
    gridColumns: columns
    gridCount: list.length
    onGridMoved: step => selected = menu.gridClamp(selected + step)

    // the shell switches after it has closed the menu: a new layer surface
    // during the switch would clear hyprland's focus grab, and the fade
    // belongs to the desktop, not to a menu on top of it
    signal picked(string name)

    function apply(name) {
        if (name !== "")
            menu.picked(name);
    }

    title: "theme"
    icon: "\u{f03d7}"
    status: current.replace(/-/g, " ")
    statusAccent: true
    lines: 0
    menuWidth: Math.max(ch(46), 24 + columns * (side * 2 + 10) + (columns - 1) * 10)
    hints: [["h/j/k/l", "pick"], ["enter", "apply"], ...upHint, ["esc", "close"]]

    keys: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter) {
            const theme = menu.list[menu.selected];
            if (theme)
                menu.apply(theme.name);
        } else
            return false;
        return true;
    }

    Component.onCompleted: show([])

    FileView {
        id: file

        path: Quickshell.shellPath("themes.json")
        onLoaded: menu.list = JSON.parse(text())
    }

    body: Component {
        // a Grid, not a Flow: the number of columns is known and the swatches
        // are exactly its width, so nothing depends on when the list arrives
        Grid {
            id: grid

            x: 12
            y: 6
            width: menu.implicitWidth - 24
            columns: menu.columns
            columnSpacing: 10
            rowSpacing: 10

            Repeater {
                model: menu.list

                delegate: Rectangle {
                    id: swatch

                    required property var modelData
                    required property int index

                    readonly property var p: modelData.palette
                    readonly property bool picked: menu.selected === index
                    readonly property bool active: modelData.name === menu.current

                    width: menu.side * 2
                    height: menu.side
                    color: p.bg
                    border.width: picked ? 2 : 1
                    // the accent can be a grey (cursor): the cursor uses the
                    // text color, which stands out on every palette
                    border.color: picked ? Theme.fg : active ? Theme.selBg : Theme.line

                    // a strip of the surfaces and the accent, the three
                    // colors that say what a theme looks like
                    Rectangle {
                        anchors.left: parent.left
                        anchors.top: parent.top
                        anchors.bottom: parent.bottom
                        width: 6
                        color: p.sel
                    }

                    Rectangle {
                        anchors.right: parent.right
                        anchors.top: parent.top
                        width: parent.width * 0.3
                        height: parent.height * 0.55
                        color: p.bg2
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 12
                        anchors.baseline: name.baseline
                        text: swatch.active ? "\u{f00c}" : ""
                        color: Theme.selBg
                        font.family: Theme.font
                        font.pixelSize: 10
                    }

                    Text {
                        id: name

                        anchors.left: parent.left
                        anchors.leftMargin: 22
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 7
                        text: swatch.modelData.name.replace(/-/g, " ")
                        color: p.fg
                        font: menu.rowFont
                    }

                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 22
                        anchors.top: parent.top
                        anchors.topMargin: 6
                        text: swatch.modelData.mode
                        color: p.dim
                        font.family: Theme.font
                        font.pixelSize: 9
                    }

                    MouseArea {
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            menu.selected = swatch.index;
                            menu.apply(swatch.modelData.name);
                        }
                    }
                }
            }
        }
    }
}
