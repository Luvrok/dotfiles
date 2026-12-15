import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.widgets

// the fonts (modules/nixos/appearance.fonts): every name is drawn in its own
// face, so the list is the preview. enter runs font-apply, which repoints the
// state link: kitty reloads at once, the menus redraw, gtk apps follow through
// dconf, qt reads the regenerated qt6ct.conf on the next start; the bar keeps
// its fixed reference face
Menu {
    id: menu

    property int selected: 0
    property var list: []

    readonly property string current: Theme.fontName
    readonly property int columns: Math.min(2, Math.max(1, list.length))
    // the widest name at 15 px: ten pixels a glyph covers any mono face the
    // list can hold, plus the tile's padding. the current desktop font must
    // not decide it, or a narrow one leaves the names cut
    readonly property int nameWidth: {
        let widest = 0;
        for (const font of list)
            widest = Math.max(widest, font.length);
        return widest * 10 + 20;
    }
    readonly property int side: Math.max(menu.ch(26), nameWidth)

    // h/l move by a cell, j/k by a row (Menu.qml)
    gridColumns: columns
    gridCount: list.length
    onGridMoved: step => selected = menu.gridClamp(selected + step)

    title: "font"
    icon: "\u{f0311}"
    status: current
    statusAccent: true
    lines: 0
    // the frame is exactly what the grid needs: two sides of padding, one
    // gap between the columns
    menuWidth: Math.max(ch(46), 24 + columns * side + (columns - 1) * 10)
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
        onLoaded: {
            menu.list = JSON.parse(text());
            // the cursor opens on the font in use, so enter on a fresh menu
            // does not silently pick the first one
            const at = menu.list.indexOf(menu.current);
            if (at >= 0)
                menu.selected = at;
        }
    }

    Connections {
        target: Theme
        function onFontNameChanged() {
            const at = menu.list.indexOf(menu.current);
            if (at >= 0)
                menu.selected = at;
        }
    }

    body: Component {
        // the grid, with room under the last row: the hints come right after
        // the body and were touching the tiles
        Column {
            x: 12
            width: menu.implicitWidth - 24
            topPadding: 6
            bottomPadding: 10

            // a Grid, not a Flow: the number of columns is known and the
            // tiles are exactly its width, so nothing depends on when the
            // list arrives
            Grid {
                id: grid

                width: parent.width
                columns: menu.columns
                columnSpacing: 10
                rowSpacing: 10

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
                        border.width: 1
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
}
