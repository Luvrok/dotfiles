import QtQuick

// the palette and the font of the desktop. the appearance module fills the
// tokens at build time; there is one fixed look
QtObject {
    id: theme

    property string fontFamily: "@font@"

    property var p: ({
        bg: "@bg@",
        bg1: "@bg1@",
        bg2: "@bg2@",
        bg3: "@bg3@",
        border: "@border@",
        fg: "@fg@",
        fg2: "@fg2@",
        gray: "@gray@",
        dim: "@dim@",
        sel: "@sel@",
        selFg: "@selFg@",
        red: "@red@",
        orange: "@orange@",
        yellow: "@yellow@",
        yellow2: "@yellow2@",
        green: "@green@",
        blue: "@blue@",
        purple: "@purple@",
        aqua: "@aqua@",
        warn: "@warn@",
        danger: "@danger@"
    })

    readonly property color bg: p.bg
    readonly property color bg1: p.bg1
    readonly property color bg2: p.bg2
    readonly property color bg3: p.bg3
    readonly property color border: p.border
    readonly property color fg: p.fg
    readonly property color fg2: p.fg2
    readonly property color gray: p.gray
    readonly property color dim: p.dim
    readonly property color sel: p.sel
    readonly property color selFg: p.selFg
    readonly property color danger: p.danger
    readonly property color warn: p.warn
}
