import QtQuick
import Quickshell
import Quickshell.Io
import qs
import qs.widgets

// the themes (modules/nixos/appearance): a small card each, drawn in the
// theme's own colors. the preview is a window: a title bar, a selected row in
// the accent and two lines of text, so the card shows what the theme looks
// like instead of a block of color. enter runs theme-apply, which repoints the
// state link and refreshes what is already running. the choice lasts until
// the next rebuild, which puts the configured theme back
Menu {
    id: menu

    property int selected: 0
    property var list: []

    readonly property string current: Theme.themeName
    readonly property int cardW: menu.ch(18)
    // a short card still holds the title bar, the accent row and both lines
    readonly property int cardH: Math.max(menu.ch(9), 66)
    readonly property int columns: Math.min(3, Math.max(1, list.length))

    // h/l move by a cell, j/k by a row (Menu.qml)
    gridColumns: columns
    gridCount: list.length
    onGridMoved: step => selected = menu.gridClamp(selected + step)

    title: "theme"
    icon: "\u{f03d7}"
    status: current.replace(/-/g, " ")
    statusAccent: true
    lines: 0
    // three cards a row: the eight themes fit with their names whole
    menuWidth: Math.max(ch(46), 24 + columns * cardW + (columns - 1) * 10)
    hints: [["h/j/k/l", "pick"], ["enter", "apply"], ...upHint, ["esc", "close"]]

    signal picked(string name)

    function apply(name) {
        if (name !== "")
            menu.picked(name);
    }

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
        onLoaded: {
            menu.list = JSON.parse(text());
            // the cursor opens on the theme in use, so enter on a fresh menu
            // does nothing instead of jumping to the first one
            const at = menu.list.findIndex(theme => theme.name === menu.current);
            if (at >= 0)
                menu.selected = at;
        }
    }

    body: Component {
        // the grid, with room under the last row: the hints come right after
        // the body and were touching the cards
        Column {
            x: 12
            width: menu.implicitWidth - 24
            topPadding: 8
            bottomPadding: 10

            // a Grid, not a Flow: the number of columns is known and the
            // cards are exactly its width, so nothing depends on when the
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
                        id: card

                        required property var modelData
                        required property int index

                        readonly property var p: modelData.palette
                        readonly property bool picked: menu.selected === index
                        readonly property bool active: modelData.name === menu.current

                        width: menu.cardW
                        height: menu.cardH
                        color: p.bg
                        // the pick is a thick bright frame, the active theme an
                        // accent one; a grey accent still reads as a frame, a
                        // white one as the cursor
                        border.width: picked ? 2 : 1
                        border.color: picked ? Theme.fg : active ? Theme.selBg : Theme.line

                        // the window the theme would give you: a title bar, a
                        // selected row and two lines of text. the body lines hang
                        // from the bottom: a narrow font makes the card shorter
                        // and they still stay inside the frame
                        Rectangle {
                            id: shot

                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.top: parent.top
                            anchors.leftMargin: 6
                            anchors.rightMargin: 6
                            anchors.topMargin: 6
                            height: menu.cardH - 28
                            color: p.bg1
                            border.width: 1
                            border.color: p.border

                            Rectangle {
                                id: titleBar

                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: parent.top
                                height: 10
                                color: p.bg2
                            }

                            // the selected row: the accent, with text on it
                            Rectangle {
                                anchors.left: parent.left
                                anchors.right: parent.right
                                anchors.top: titleBar.bottom
                                anchors.leftMargin: 4
                                anchors.rightMargin: 4
                                anchors.topMargin: 5
                                height: 7
                                color: p.sel

                                Rectangle {
                                    x: 3
                                    y: 2
                                    width: Math.round(parent.width * 0.45)
                                    height: 3
                                    color: p.selFg
                                }
                            }

                            // two lines of body text, from the bottom up
                            Rectangle {
                                id: bodyLine

                                anchors.left: parent.left
                                anchors.bottom: parent.bottom
                                anchors.leftMargin: 4
                                anchors.bottomMargin: 4
                                width: Math.round((parent.width - 8) * 0.45)
                                height: 3
                                color: p.dim
                            }

                            Rectangle {
                                anchors.left: parent.left
                                anchors.bottom: bodyLine.top
                                anchors.leftMargin: 4
                                anchors.bottomMargin: 4
                                width: Math.round((parent.width - 8) * 0.65)
                                height: 3
                                color: p.fg2
                            }
                        }

                        // the name; the active one is the accent frame and the
                        // accent word, no marker needed
                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 7
                            anchors.right: parent.right
                            anchors.rightMargin: 6
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 3
                            text: card.modelData.name.replace(/-/g, " ")
                            color: card.active ? p.sel : p.fg
                            elide: Text.ElideRight
                            font: menu.rowFont
                        }

                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                menu.selected = card.index;
                                menu.apply(card.modelData.name);
                            }
                        }
                    }
                }
            }
        }
    }
}
