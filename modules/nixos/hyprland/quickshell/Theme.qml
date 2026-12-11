pragma Singleton

import QtQuick
import Quickshell

// gruvbox, the same colors as the gtk and qt themes (modules/nixos/gtk, qt)
Singleton {
    // menus
    readonly property color bg: "#e6171717"
    readonly property color fg: "#ebdbb2"
    readonly property color border: "#d65d0e"
    readonly property color sel: "#fbf1c7"
    readonly property color selBg: "#d65d0e"
    // fg at 45% and the dark line, like the eww wifi menu
    readonly property color dim: "#73ebdbb2"
    readonly property color line: "#3c3836"
    readonly property string font: "OpenMono Nerd"
    readonly property int fontSize: 10

    // bar
    readonly property color barBg: "#171717"
    readonly property color urgent: "#cc241d"
    readonly property color hover: "#40d65d0e"
    readonly property string barFont: "OpenMono Nerd"
    // px: 14 is the eww bar's 10pt plus a bit
    readonly property int barFontSize: 14
    // openmono draws the nerd glyphs inside the cap height, the jetbrains
    // ones ran past it: at the text size the icons read small next to the
    // digits, so they get their own size (a 14 px bell is 9 px, 17 is 11)
    readonly property int barIconSize: 17
    readonly property int barHeight: 24
}
