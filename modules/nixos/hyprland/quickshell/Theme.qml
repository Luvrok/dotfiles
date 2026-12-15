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

    // theme-apply keeps this copy in sync with ~/.local/state/hypr-theme.
    // not Quickshell.cachePath: that is per shell instance, the script
    // writes one file for the whole session
    readonly property string cacheHome: Quickshell.env("XDG_CACHE_HOME") || `${Quickshell.env("HOME")}/.cache`

    FileView {
        id: current

        path: `${theme.cacheHome}/hypr-theme/theme.json`
        watchChanges: true
        // the scripts write the file in place; wait a beat so a reload never
        // catches it in the middle of the write
        onFileChanged: themeReload.restart()
        onLoaded: theme.read(text())
    }

    Timer {
        id: themeReload
        interval: 40
        onTriggered: current.reload()
    }

    // font-apply writes this one, the font menu switches it
    property string fontName: "@font@"

    FileView {
        id: fontFile

        path: `${theme.cacheHome}/hypr-font/font.json`
        watchChanges: true
        onFileChanged: fontReload.restart()
        onLoaded: theme.readFont(text())
    }

    Timer {
        id: fontReload
        interval: 40
        onTriggered: fontFile.reload()
    }

    function readFont(text) {
        try {
            const t = JSON.parse(text);
            if (t && t.font)
                theme.fontName = t.font;
        } catch (e) {
        }
    }

    // the name and the mode of the theme, for the menu and anything that
    // asks; the palette below is the colors themselves
    property string themeName: "@name@"
    property string themeMode: "@mode@"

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
        aqua: "@aqua@",
        warn: "@warn@",
        danger: "@danger@"
    })

    // theme-apply writes the file again even when the theme is the same: the
    // same text is nothing new. the first read at start is not a switch
    property string loadedText: ""
    signal switched()

    function read(text) {
        if (text === loadedText)
            return;
        const first = loadedText === "";
        loadedText = text;
        try {
            const t = JSON.parse(text);
            if (t && t.palette) {
                p = t.palette;
                theme.themeName = t.name ?? theme.themeName;
                theme.themeMode = t.mode ?? theme.themeMode;
                if (!first)
                    theme.switched();
            }
        } catch (e) {
        }
    }

    // the palette comes from json, so the values are strings: the typed
    // properties below do the conversion once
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
    readonly property string font: fontName
    readonly property int fontSize: 10

    // bar
    // same light veil as the menus, so the wallpaper shows through a little
    readonly property color barBg: withAlpha(pBg, 0.9)
    readonly property color urgent: p.red
    readonly property color hover: withAlpha(pSel, 0.25)
    // the bar is a fixed reference face: the nerd glyphs and their sizes
    // differ from font to font, and a 24 px strip has to look the same
    // whichever desktop font is picked
    readonly property string barFont: "@bar-font@"
    // px: 14 is the eww bar's 10pt plus a bit
    readonly property int barFontSize: 14
    // the bar's icons are a little larger than its text: openmono draws the
    // nerd glyphs inside the cap height, so at the text size they read small
    readonly property int barIconSize: 17
    readonly property int barHeight: 24

    // the desktop is set to dark or light (org.freedesktop.appearance)
    readonly property bool dark: themeMode !== "light"
}
