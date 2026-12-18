pragma Singleton

import QtQuick
import Quickshell

// the fixed palette and font of the desktop. the appearance module
// (modules/nixos/appearance) fills the tokens at build time
Singleton {
    id: theme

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

    // the palette comes from the tokens, so the values are strings: the
    // typed properties below do the conversion once
    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    readonly property color pBg: p.bg
    readonly property color pFg: p.fg
    readonly property color pSel: p.sel

    // menus
    readonly property color bg: withAlpha(pBg, 0.9)
    readonly property color fg: pFg
    readonly property color border: pSel
    // the text and icons on selBg, and nothing else: on a dark or light
    // surface the text is fg
    readonly property color sel: p.selFg
    readonly property color selBg: pSel
    // the palette's own dim, not the fg at 45%: on a dark theme the alpha
    // mix lands on text nobody can read
    readonly property color dim: p.dim
    readonly property color line: p.border
    readonly property string font: "@font@"
    readonly property int fontSize: 10

    // bar
    readonly property color barBg: pBg
    readonly property color urgent: p.red
    readonly property color hover: withAlpha(pSel, 0.25)
    // px: 14 is the eww bar's 10pt plus a bit
    readonly property int barTextSize: 14
    // the bar's icons are a little larger than its text: nerd glyphs sit
    // inside the cap height, so at the text size they read small
    readonly property int barIconSize: 17
    readonly property int barHeight: 24
}
