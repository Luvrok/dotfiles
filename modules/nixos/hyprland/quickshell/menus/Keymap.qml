import QtQuick
import Quickshell
import Quickshell.Io
import qs

// the iris ce keymap (mod+apostrophe, right click on the bar's layout):
// the via layers and the xkb legends of both layouts (EN/RU), from
// hypr-keymap. tab/1-3 switch layers, space switches the layout, a click on
// a layer key or a tab opens that layer
Menu {
    id: menu

    readonly property string keyFont: "FiraCode Nerd Font Mono"
    readonly property real scale: 0.75
    readonly property real keySize: 54
    readonly property real padX: 16
    readonly property real boardWidth: 894
    readonly property real boardHeight: 339
    // key centers in the iris_ce/rev1 keymap-drawer layout, 72px keys
    readonly property var geo: [
        [40, 70], [120, 70], [200, 50], [280, 40], [360, 50], [440, 60],
        [760, 60], [840, 50], [920, 40], [1000, 50], [1080, 70], [1160, 70],
        [40, 150], [120, 150], [200, 130], [280, 120], [360, 130], [440, 140],
        [760, 140], [840, 130], [920, 120], [1000, 130], [1080, 150], [1160, 150],
        [40, 230], [120, 230], [200, 210], [280, 200], [360, 210], [440, 220],
        [760, 220], [840, 210], [920, 200], [1000, 210], [1080, 230], [1160, 230],
        [40, 310], [120, 310], [200, 290], [280, 280], [360, 290], [440, 300],
        [532, 340], [668, 340],
        [760, 300], [840, 290], [920, 280], [1000, 290], [1080, 310], [1160, 310],
        [320, 380], [400, 390], [488, 420], [712, 420], [800, 390], [880, 380]
    ]

    property var data: null
    property string failure: ""
    property int layerIndex: 0

    readonly property var layouts: data?.layouts ?? []
    readonly property var layers: data?.layers ?? []
    readonly property var layer: layers[layerIndex] ?? null
    readonly property int layoutIndex: {
        const i = layouts.indexOf(Hypr.layout);
        return i >= 0 ? i : 0;
    }
    // the 56 keys of the open layer in the current layout
    readonly property var cells: layer?.groups?.[layoutIndex] ?? []
    readonly property string layerName: layer?.name ?? ""

    function selectLayer(i) {
        if (i < 0 || i >= layers.length || i === layerIndex)
            return;
        layerIndex = i;
    }

    function cycleLayer(step) {
        const n = layers.length;
        if (n === 0)
            return;
        layerIndex = (layerIndex + step + n) % n;
    }

    title: "keymap"
    icon: "\u2328"
    status: data !== null ? (layouts[layoutIndex] ?? "") : ""
    menuWidth: data !== null ? boardWidth + 2 * padX + 2 : ch(42)
    lines: 0
    hints: [["tab", "layer"], ["space", "layout"], ["esc", "close"]]

    keys: e => {
        const k = e.key;
        const mods = e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
        if (mods !== 0)
            return false;
        if (k === Qt.Key_Tab || k === Qt.Key_Backtab) {
            cycleLayer(k === Qt.Key_Backtab || (e.modifiers & Qt.ShiftModifier) ? -1 : 1);
            return true;
        }
        if (k === Qt.Key_Space) {
            Quickshell.execDetached(["hyprctl", "switchxkblayout", "current", "next"]);
            return true;
        }
        if (k >= Qt.Key_1 && k <= Qt.Key_9) {
            selectLayer(k - Qt.Key_1);
            return true;
        }
        return false;
    }

    Component.onCompleted: {
        show([]);
        reader.exec(["hypr-keymap"]);
    }

    Process {
        id: reader

        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const d = JSON.parse(text);
                    if (!d || !Array.isArray(d.layers) || d.layers.length === 0)
                        throw new Error("empty keymap");
                    menu.data = d;
                    menu.layerIndex = 0;
                    menu.failure = "";
                } catch (e) {
                    menu.data = null;
                    menu.failure = "keyboard not connected";
                }
            }
        }
        onExited: code => {
            if (code !== 0) {
                menu.data = null;
                menu.failure = "keyboard not connected";
            }
        }
    }

    body: Component {
        Item {
            id: body

            width: parent?.width ?? 0
            implicitHeight: menu.data !== null ? tabs.height + 7 + menu.boardHeight + 4 : 46

            Item {
                id: tabs

                x: menu.padX
                y: 0
                width: tabRow.width
                height: tabRow.height

                Row {
                    id: tabRow

                    Repeater {
                        model: menu.layers

                        delegate: Item {
                            id: tab

                            required property var modelData
                            required property int index
                            readonly property bool active: index === menu.layerIndex

                            width: tabLabel.implicitWidth + 18
                            height: tabLabel.implicitHeight + 6

                            Rectangle {
                                anchors.fill: parent
                                color: tab.active ? Theme.selBg : "transparent"
                            }

                            Text {
                                id: tabLabel
                                anchors.centerIn: parent
                                text: tab.modelData.name
                                textFormat: Text.PlainText
                                color: tab.active ? Theme.sel : tabMouse.containsMouse ? Theme.fg : Theme.dim
                                font.family: Theme.font
                                font.pixelSize: 11
                            }

                            MouseArea {
                                id: tabMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: menu.selectLayer(tab.index)
                            }
                        }
                    }
                }
            }

            Item {
                id: board

                x: menu.padX
                y: tabs.height + 7
                width: menu.boardWidth
                height: menu.boardHeight
                visible: menu.data !== null

                Repeater {
                    model: menu.cells

                    delegate: Item {
                        id: cell

                        required property var modelData
                        required property int index
                        readonly property var pos: menu.geo[index] ?? [40, 40]
                        readonly property string kind: modelData.kind ?? "blank"
                        readonly property bool blank: kind === "blank"
                        readonly property bool trans: kind === "trans"
                        readonly property bool layerKey: kind === "layer"
                        readonly property bool small: kind === "mod" || kind === "tap" || kind === "layer"
                        readonly property bool ghost: layerKey && (modelData.target ?? "") === menu.layerName

                        x: (pos[0] - 40) * menu.scale
                        y: (pos[1] - 40) * menu.scale
                        width: menu.keySize
                        height: menu.keySize

                        Rectangle {
                            anchors.fill: parent
                            color: cell.trans ? "transparent" : Theme.p.bg1
                            border.width: cell.trans ? 0 : 1
                            border.color: cell.ghost || keyMouse.containsMouse ? Theme.selBg : Theme.line
                        }

                        Canvas {
                            anchors.fill: parent
                            visible: cell.trans

                            onVisibleChanged: {
                                if (visible)
                                    requestPaint();
                            }
                            onPaint: {
                                const ctx = getContext("2d");
                                ctx.clearRect(0, 0, width, height);
                                ctx.strokeStyle = Theme.line;
                                ctx.lineWidth = 1;
                                ctx.setLineDash([3, 3]);
                                ctx.strokeRect(0.5, 0.5, width - 1, height - 1);
                            }
                        }

                        Text {
                            visible: !cell.blank
                            anchors.fill: parent
                            anchors.leftMargin: cell.small ? 4 : 0
                            anchors.rightMargin: cell.small ? 4 : 0
                            text: cell.trans ? "▽" : cell.small ? String(cell.modelData.main ?? "").replace(/ /g, "\n") : (cell.modelData.main ?? "")
                            textFormat: Text.PlainText
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            wrapMode: Text.Wrap
                            color: cell.trans ? Theme.dim : cell.layerKey ? Theme.selBg : Theme.fg
                            font.family: menu.keyFont
                            font.pixelSize: cell.trans ? 13 : cell.small ? 10 : 18
                            font.weight: Font.Medium
                            font.letterSpacing: cell.small ? 0.5 : 0.1
                            lineHeight: cell.small ? 1.15 : 1
                        }

                        Text {
                            visible: !cell.blank && (cell.modelData.shift ?? "") !== ""
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.topMargin: 4
                            anchors.rightMargin: 5
                            text: cell.modelData.shift ?? ""
                            textFormat: Text.PlainText
                            color: keyMouse.containsMouse ? Theme.fg : Theme.p.fg2
                            font.family: menu.keyFont
                            font.pixelSize: 11
                        }

                        MouseArea {
                            id: keyMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: cell.layerKey ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (!cell.layerKey)
                                    return;
                                const i = menu.layers.findIndex(l => l.name === cell.modelData.target);
                                if (i >= 0)
                                    menu.selectLayer(i);
                            }
                        }
                    }
                }
            }

            Text {
                visible: menu.data === null
                anchors.horizontalCenter: parent.horizontalCenter
                y: 12
                text: menu.failure !== "" ? menu.failure : "reading keymap…"
                color: Theme.dim
                font.family: Theme.font
                font.pixelSize: 12
            }
        }
    }
}
