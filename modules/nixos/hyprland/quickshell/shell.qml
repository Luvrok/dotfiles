import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.menus

// the hyprland shell: wallpaper and bar on every monitor, and the menus.
// hyprland.lua starts it and calls
//   qs -c hyprland ipc call menu open <name>
//   qs -c hyprland ipc call bar toggle
//   qs -c hyprland ipc call record stop
//   qs -c hyprland ipc call notifications close   (the popup, quiet, clear)
// hypr-dmenu calls `dmenu ask <rows file> <prompt> <row> <markup>` and waits
// for `answered`. hypr-askpass calls `askpass ask <prompt>`, hypr-pinentry
// `askpass query <kind> <prompt> <desc> <error>`, both wait for `answered`
ShellRoot {
    id: shell

    property bool barShown: true
    // anything that takes the screen's corner over: a menu, a script's
    // dmenu, the password prompt, the screenshot. the notification popup
    // stays down while one is up (NotifyPopup, Notifs.blocked)
    readonly property bool overlay: menu !== "" || picking || asking || shooting
    // the open menu, it shows on the monitor that had focus
    property string menu: ""
    property ShellScreen menuScreen: null
    // the menu the open one came from (tools), its q goes back there
    property string menuParent: ""
    // a menu waiting for the old window to release its focus grab first
    property string pendingMenu: ""
    property ShellScreen askScreen: null
    // the password prompt, it opens over a menu that waits for it (pass
    // runs gpg, gpg asks)
    property bool asking: false
    // bumped by hypr-askpass/hypr-pinentry when the caller goes away, so a
    // prompt whose waiter died does not stay on screen
    property int askCancel: 0
    // a script's rofi -dmenu (hypr-dmenu): its rows file, prompt, row,
    // markup. its own loader too, a menu may be open
    property bool picking: false
    // the screenshot: grim's frame of the focused monitor, then Shot over it
    property bool shooting: false
    property string shotFrame: ""
    property ShellScreen shotScreen: null
    property var pick: ({})
    property string askKind: "pin"
    property string askPrompt: ""
    property string askNote: ""
    property string askError: ""
    // the desktop entries are read in the background on first use, this
    // reads them at start, so run and kill have them when they open
    readonly property var apps: DesktopEntries.applications
    // the player keeps track of which one started last from the start, not
    // from when its menu first opens
    readonly property var players: Media.players
    // the audio menu's remembered sends: always on, so the streams that
    // live for a moment (a screenshot's click, a soundboard) get them too
    readonly property var audioSends: AudioSends

    // the x of the bar item that opened an anchored menu, -1 for the corner
    property int menuAnchor: -1
    readonly property var menuNames: ({
        wall: true,
        run: true,
        clip: true,
        librewolf: true,
        nix: true,
        power: true,
        bluetooth: true,
        pass: true,
        kill: true,
        processes: true,
        audio: true,
        translate: true,
        wifi: true,
        llama: true,
        system: true,
        calendar: true,
        notifications: true,
        tools: true,
        emoji: true,
        calc: true,
        record: true,
        player: true,
        units: true,
        switches: true,
        vpn: true,
        windows: true,
        jarvis: true,
        keys: true,
        keymap: true
    })

    function known(name) {
        return menuNames[name] === true;
    }

    Timer {
        id: pendingOpen

        interval: 20
        onTriggered: {
            if (shell.pendingMenu === "")
                return;
            const name = shell.pendingMenu;
            shell.pendingMenu = "";
            shell.menu = name;
        }
    }

    // unload the open menu first: its loader drops the window with
    // deleteLater, so opening the next one in the same turn left two focus
    // grabs fighting and the new menu got cleared right away. the next
    // timer tick happens after the old window is gone
    function switchTo(name, parent, screen, anchor) {
        menu = "";
        pendingMenu = name;
        menuScreen = screen ?? Hypr.focusedScreen();
        menuParent = parent;
        menuAnchor = anchor ?? -1;
        pendingOpen.restart();
    }

    // on the focused monitor, or on the one a bar was clicked on
    function open(name, screen, anchor) {
        // a menu of something the host has off doesn't open
        if (name === "jarvis" && !Features.jarvis)
            return;
        if (!known(name)) {
            console.warn(`menu: unknown menu "${name}"`);
            return;
        }
        const same = menu === name;
        if (same) {
            pendingMenu = "";
            pendingOpen.stop();
            menu = "";
            return;
        }
        const parent = name === "tools" ? "" : "tools";
        if (menu !== "") {
            switchTo(name, parent, screen, anchor);
            return;
        }
        pendingMenu = "";
        pendingOpen.stop();
        menuScreen = screen ?? Hypr.focusedScreen();
        // q goes to the tools list from any menu the keybinds open directly
        menuParent = parent;
        menuAnchor = anchor ?? -1;
        menu = name;
    }

    // another menu on the same monitor, later: the one asking is unloaded.
    // parent: the menu its q goes back to, tools when none is named
    function swap(name, parent) {
        if (!known(name))
            return;
        const p = (parent ?? "") !== "" ? parent : name === "tools" ? "" : "tools";
        // only the llama menu hangs under a bar item; any other menu opens
        // in its normal corner after leaving it
        switchTo(name, p, menuScreen, name === "llama" ? menuAnchor : -1);
    }

    // later: a menu may give up while it's being created
    function close(name) {
        Qt.callLater(() => {
            if (menu === name)
                menu = "";
            if (pendingMenu === name) {
                pendingMenu = "";
                pendingOpen.stop();
            }
        });
    }

    Variants {
        model: Quickshell.screens

        Scope {
            id: perScreen
            required property ShellScreen modelData

            Wallpaper {
                screen: perScreen.modelData
            }
            Photo {
                screen: perScreen.modelData
            }
            Bar {
                screen: perScreen.modelData
                visible: shell.barShown
                onOpenMenu: name => shell.open(name, perScreen.modelData)
                onOpenMenuAt: (name, x) => shell.open(name, perScreen.modelData, x)
            }
        }
    }

    IpcHandler {
        target: "bar"
        function toggle(): void {
            shell.barShown = !shell.barShown;
        }
    }

    // a second press closes the menu, like a key rofi grabbed
    IpcHandler {
        target: "menu"
        function open(name: string): void {
            shell.open(name);
        }
    }

    // the notification popup, one per monitor, Notifs is the server
    Variants {
        model: Quickshell.screens

        NotifyPopup {}
    }

    Connections {
        target: Notifs
        function onReplyWanted() {
            shell.menu = "";
            shell.open("notifications");
        }
    }

    // the popup and the menus never share the corner: while a menu (or the
    // screenshot, the password prompt) is up, the popup is down
    Binding {
        target: Notifs
        property: "blocked"
        value: shell.overlay
    }

    IpcHandler {
        target: "notifications"
        // the popup goes, it stays in the menu
        function close(): void {
            Notifs.drop(Notifs.current);
        }
        function quiet(): void {
            Notifs.quiet = !Notifs.quiet;
        }
        function clear(): void {
            Notifs.clear();
        }
    }

    IpcHandler {
        target: "record"
        function stop(): void {
            Quickshell.execDetached(["bash", Quickshell.shellPath("scripts/record"), "stop"]);
        }
    }

    // print and tools s: the frame first, the menu shows it frozen
    IpcHandler {
        target: "shot"
        function take(): void {
            if (shell.shooting || grim.running)
                return;
            shell.menu = "";
            shell.shotScreen = Hypr.focusedScreen();
            shell.shotFrame = `${Quickshell.env("XDG_RUNTIME_DIR")}/hypr-shot/frame-${Date.now()}.png`;
            grim.exec(["sh", "-c", 'mkdir -p "$(dirname "$2")" && rm -f "$(dirname "$2")"/frame-*.png && grim -o "$1" "$2"', "sh", shell.shotScreen.name, shell.shotFrame]);
        }
    }

    Process {
        id: grim
        onExited: code => {
            if (code === 0)
                shell.shooting = true;
        }
    }

    IpcHandler {
        id: dmenu
        target: "dmenu"
        signal answered(index: string)
        function ask(file: string, prompt: string, selected: string, markup: string): void {
            shell.pick = {
                file: file,
                prompt: prompt,
                selected: parseInt(selected) || 0,
                markup: markup === "1",
                screen: Hypr.focusedScreen()
            };
            shell.picking = true;
        }
    }

    IpcHandler {
        id: askpass
        target: "askpass"
        signal answered(text: string)
        function ask(prompt: string): void {
            query("pin", prompt, "", "");
        }
        function cancel(): void {
            shell.askCancel++;
        }
        // kind: pin, confirm or message
        function query(kind: string, prompt: string, desc: string, error: string): void {
            shell.askKind = kind;
            shell.askPrompt = prompt;
            shell.askNote = desc;
            shell.askError = error;
            shell.askScreen = Hypr.focusedScreen();
            Prompt.active = true;
            shell.asking = true;
        }
    }

    LazyLoader {
        active: shell.menu === "wall"
        WallMenu {
            screen: shell.menuScreen
            onDone: shell.close("wall")
            onToMain: shell.swap("tools")
        }
    }
    LazyLoader {
        active: shell.menu === "run"
        Run {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("run")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "clip"
        Clip {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("clip")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "librewolf"
        Librewolf {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("librewolf")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "nix"
        Nix {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("nix")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "power"
        Power {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("power")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "bluetooth"
        Bluetooth {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("bluetooth")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "pass"
        Pass {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("pass")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "kill"
        Kill {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("kill")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "processes"
        Processes {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("processes")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "audio"
        Audio {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("audio")
            // p: the player
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "translate"
        Translate {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("translate")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "wifi"
        Wifi {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("wifi")
            onGoTo: name => shell.swap(name)
        }
    }
    // the local model, hanging under its glyph in the bar
    LazyLoader {
        active: shell.menu === "llama"
        LlamaStatus {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            anchorX: shell.menuAnchor
            onDone: shell.close("llama")
            onGoTo: name => shell.swap(name)
        }
    }

    LazyLoader {
        active: shell.menu === "system"
        System {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("system")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "calendar"
        Calendar {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("calendar")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "notifications"
        Notifications {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("notifications")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "tools"
        Tools {
            screen: shell.menuScreen
            onDone: shell.close("tools")
            onGoTo: name => shell.swap(name, "tools")
        }
    }
    LazyLoader {
        active: shell.menu === "emoji"
        Emoji {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("emoji")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "calc"
        Calc {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("calc")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "record"
        Record {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("record")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "player"
        Player {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("player")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "units"
        Units {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("units")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "switches"
        Switches {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("switches")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "vpn"
        Vpn {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("vpn")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "windows"
        Windows {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("windows")
            onGoTo: name => shell.swap(name)
        }
    }
    // jarvis (Luvrok/jarvis), it says "jarvis is off" without its daemon
    LazyLoader {
        active: shell.menu === "jarvis" && Features.jarvis
        Jarvis {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("jarvis")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "keys"
        Keys {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("keys")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.menu === "keymap"
        Keymap {
            screen: shell.menuScreen
            parentMenu: shell.menuParent
            onDone: shell.close("keymap")
            onGoTo: name => shell.swap(name)
        }
    }
    LazyLoader {
        active: shell.shooting
        Shot {
            screen: shell.shotScreen
            frame: `file://${shell.shotFrame}`
            onDone: Qt.callLater(() => shell.shooting = false)
        }
    }
    LazyLoader {
        active: shell.picking
        Dmenu {
            screen: shell.pick.screen
            file: shell.pick.file
            ask: shell.pick.prompt
            selected: shell.pick.selected
            markup: shell.pick.markup
            onAnswered: index => dmenu.answered(index)
            onDone: Qt.callLater(() => shell.picking = false)
        }
    }
    LazyLoader {
        active: shell.asking
        Askpass {
            screen: shell.askScreen
            kind: shell.askKind
            prompt: shell.askPrompt
            note: shell.askNote
            error: shell.askError
            cancelSerial: shell.askCancel
            onAnswered: text => askpass.answered(text)
            onDone: Qt.callLater(() => {
                shell.asking = false;
                Prompt.active = false;
            })
        }
    }
}
