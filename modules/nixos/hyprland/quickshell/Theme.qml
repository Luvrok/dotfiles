pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the palette and the font of the desktop. the nix module
// (modules/nixos/appearance) writes the configured theme into the defaults
// below; the theme menu switches the whole desktop at runtime by rewriting
// ~/.cache/hypr-theme/theme.json, and the FileView here picks that up
Singleton {
    id: theme

    // theme-apply keeps this copy in sync with ~/.local/state/hypr-theme
    FileView {
        id: current

        path: Quickshell.cachePath("hypr-theme/theme.json")
        watchChanges: true
        onFileChanged: reload()
        onLoaded: theme.read(text())
    }

    // the theme built in; replaced by the file above when there is one
    property var p: ({
        name: "@name@",
        mode: "@mode@",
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
        aqua: "@aqua@"
    })

    function read(text) {
        try {
            const t = JSON.parse(text);
            if (t && t.palette)
                p = t.palette;
        } catch (e) {
        }
    }

    function withAlpha(c, a) {
        return Qt.rgba(c.r, c.g, c.b, a);
    }

    // menus
    readonly property color bg: withAlpha(p.bg, 0.9)
    readonly property color fg: p.fg
    readonly property color border: p.sel
    readonly property color sel: p.selFg
    readonly property color selBg: p.sel
    readonly property color dim: withAlpha(p.fg, 0.45)
    readonly property color line: p.border
    readonly property string font: "@font@"
    readonly property int fontSize: 10

    // bar
    readonly property color barBg: p.bg
    readonly property color urgent: p.red
    readonly property color hover: withAlpha(p.sel, 0.25)
    readonly property string barFont: "@font@"
    // px: 14 is the eww bar's 10pt plus a bit
    readonly property int barFontSize: 14
    // openmono draws the nerd glyphs inside the cap height, the jetbrains
    // ones ran past it: at the text size the icons read small next to the
    // digits, so they get their own size (a 14 px bell is 9 px, 17 is 11)
    readonly property int barIconSize: 17
    readonly property int barHeight: 24

    // the desktop is set to dark or light (org.freedesktop.appearance)
    readonly property bool dark: p.mode !== "light"
}
