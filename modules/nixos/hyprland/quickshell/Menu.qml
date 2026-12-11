import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import qs.widgets

// rofi -dmenu in quickshell, built
// out of the parts in widgets/: the head, a
// text line, the rows and the keys. it sits under the bar on the right,
// hyprland slides it in from the right edge and dims the screen around it
// (layer rule for "menu"). a menu in menus/ sets it up and calls show(rows)
// for every page, like a rofi call. rows are things to pick, actions are
// keys. esc or a click outside closes the whole menu, like rofi exiting
// the script
PanelWindow {
    id: root

    // the text line has the keys: a prompt, or a search that filters the
    // rows as you type (case insensitive, every word must match). a menu
    // that opens on its list and is searchable opens it with /, or with tab
    // when it has the field, tab (keeps the filter) flips back to the list,
    // q types in the field. in the list
    // j/k and g/G work too. letter keys go by where they are on the
    // keyboard, so they work on the ru layout, and only with the ctrl, alt
    // or super they ask for
    property bool input: false
    property bool searchable: false
    // the search text field has the focus (not the list). only meaningful
    // when input && searchable: tab flips it on and off
    property bool searchFocused: false
    // openSearch opened the text line itself: the menu has no prompt of its
    // own (input was false), so closeSearch folds it away and the list gets
    // its keys back
    property bool searchOpened: false
    // a searchable menu starts on its search field, not on its list
    property bool startInSearch: false
    property bool password: false
    // the text line's placeholder
    property string prompt: ""
    // the head, no title no head. busy pulses next to the status while the
    // menu waits for something, keys do nothing then but esc. activity
    // pulses too but keys work
    property string title: ""
    property string icon: ""
    property string status: ""
    property bool statusAccent: false
    // dim text under the head, like what pinentry asks for
    property string note: ""
    // more under the head, above the text line: the system menu's meters,
    // the calendar. bodyUnder puts it under the text line, the keys menu's
    // search sits on top of its pages
    property Component body: null
    property bool bodyUnder: false
    // the cursor starts on the first row. false: on none until j/k, for a
    // list that sorts itself every second
    property bool startOnFirst: true
    property string busy: ""
    property string activity: ""
    // hidden while a password prompt is up (Prompt.qml), shown again after
    property bool suspended: false
    // this menu itself is the password prompt: it never suspends on its own prompt
    property bool isAskpass: false
    // what enter does, the menu's own keys (in the list, or with ctrl or alt
    // in a prompt), and all the keys at the bottom: [[key, what], ...], []
    // hides them
    property string enterHint: "pick"
    property var actions: []
    property var hints: input && !searchable ? [["enter", enterHint], ...(lines > 0 ? [["j/k, ↑↓", "move"]] : []), ...actions, ...upHint, ["esc", "close"]] : input && searchable ? [["enter", enterHint], ["j/k, ↑↓", "move"], ...(searchFocused ? [["tab", "list"]] : [["tab", "search"]]), ...actions, ...upHint, ["esc", "close"]] : [["j/k", "move"], ["enter", enterHint], ...actions, ...(searchable ? [["/", "search"]] : []), ...upHint, ["esc", "close"]]
    // back to the menu it came from: q, or backspace while typing
    readonly property var upHint: parentMenu !== "" && atTop ? [[input ? "⌫" : "q", parentMenu]] : []
    // rows in the accent color: the connected network, the default sink
    property var active: []
    // in the list when there are no rows
    property string empty: ""
    // "top-right" or "top" under the bar, "center", "right"
    property string location: "top-right"
    property real menuWidth: 520
    // list height in rows, 0 hides the list
    property int lines: 10
    property int padV: 3
    property int padH: 12
    property int align: Text.AlignLeft
    property string fontFamily: Theme.font
    property int fontSize: Theme.fontSize
    // a menu's own keys, returns true if it took the key. it gets the list's
    // keys, tab and every ctrl, alt or super key
    property var keys: null
    // the menu it was opened from (tools), q goes back there. atTop: the
    // menu is on its first page, a page of its own goes back first
    property string parentMenu: ""
    property bool atTop: true

    // a grid body (the tools, the switches, the themes): h/l move one cell,
    // j/k one row of gridColumns. the menu keeps its own cursor, clamps it
    // and gets the step; the keys are the same in every grid
    property int gridColumns: 0
    property int gridCount: 0
    signal gridMoved(int step)

    function gridClamp(i) {
        return Math.max(0, Math.min(i, gridCount - 1));
    }

    property var rows: []
    property var shown: []
    readonly property alias text: field.text
    readonly property alias rowFont: metrics.font
    // the list for the rows, they have a list property of their own
    readonly property ListView rowsView: list
    // the row under the cursor, -1 for none
    readonly property int current: list.currentIndex >= 0 && list.currentIndex < shown.length ? shown[list.currentIndex] : -1

    // rows made now come in one after another, the ones typing makes don't
    property bool cascading: false

    // index into rows, -1 for the typed text (enter with no match, ctrl+enter)
    signal accepted(int index, string text)
    // backspace in an empty text line or in the list, h in the list
    signal back
    signal cancelled
    // the shell unloads the menu
    signal done
    // the shell opens another menu instead: kill and processes, system
    signal goTo(string name)

    // a new page
    function show(newRows, selected) {
        rows = newRows;
        busy = "";
        field.input.text = "";
        filter();
        if (searchable)
            searchFocused = startInSearch;
        if (!input)
            searchOpened = false;
        if (startOnFirst || selected !== undefined)
            jump(Math.max(0, Math.min(selected ?? 0, shown.length - 1)), 1);
        list.positionViewAtIndex(Math.max(0, list.currentIndex), ListView.Contain);
        cascading = true;
        cascadeEnd.restart();
        visible = true;
        takeKeys();
    }

    // the same page with fresh rows, the filter stays. row: the row to keep
    // the cursor on, else it stays where it was
    function update(newRows, row) {
        const at = list.currentIndex;
        rows = newRows;
        filter();
        const pos = row !== undefined ? shown.indexOf(row) : -1;
        if (startOnFirst || at >= 0)
            jump(Math.max(0, Math.min(pos >= 0 ? pos : at, shown.length - 1)), 1);
    }

    function hide() {
        visible = false;
    }

    // a password prompt is opening: hide, keep the rows and the cursor,
    // come back when it is done. it is a quickshell menu too, so it has to
    // be the only one on screen
    function suspend() {
        if (!visible || isAskpass)
            return;
        suspended = true;
        visible = false;
    }

    function resume() {
        if (!suspended)
            return;
        suspended = false;
        visible = true;
        root.WlrLayershell.keyboardFocus = WlrKeyboardFocus.Exclusive;
        takeKeys();
        retake.restart();
    }

    // stay open and pulse while something runs, show() ends it
    function wait(label) {
        busy = label;
    }

    // back a page, or to the menu it came from
    function up() {
        if (parentMenu !== "" && atTop)
            goTo(parentMenu);
        else
            back();
    }

    function cancel() {
        hide();
        cancelled();
        done();
    }

    // enter the search field: focus the text line. a searchable menu that
    // opens on its list has no field yet (input is false), so it opens one
    function openSearch() {
        if (!input) {
            input = true;
            searchOpened = true;
        }
        searchFocused = true;
        field.input.forceActiveFocus();
    }

    // leave the search field: focus the list again, keep or clear the text
    function closeSearch(keep) {
        if (!keep)
            field.input.text = "";
        filter();
        searchFocused = false;
        if (searchOpened) {
            input = false;
            searchOpened = false;
        }
        takeKeys();
    }

    function takeKeys() {
        if (searchable && !searchFocused)
            keyCatcher.forceActiveFocus();
        else if (input)
            field.input.forceActiveFocus();
        else
            keyCatcher.forceActiveFocus();
    }

    // width in characters, like rofi's ch
    function ch(n) {
        return Math.ceil(metrics.averageCharacterWidth * n);
    }

    function filter() {
        const words = field.text.toLowerCase().split(/\s+/).filter(w => w !== "");
        const out = [];
        for (let i = 0; i < rows.length; i++) {
            const row = rows[i].toLowerCase();
            if (words.every(w => row.includes(w)))
                out.push(i);
        }
        shown = out;
        list.currentIndex = startOnFirst ? 0 : -1;
    }

    function divider(i) {
        return rows[shown[i]] === "";
    }

    // step over dividers, wrap or stop at the ends
    function move(step, wrap) {
        const n = shown.length;
        if (n === 0)
            return;
        // no cursor yet: the first key puts it on top
        if (list.currentIndex < 0) {
            jump(0, 1);
            return;
        }
        const dir = step < 0 ? -1 : 1;
        let i = list.currentIndex + step;
        for (let k = 0; k <= n; k++) {
            i = wrap ? (i % n + n) % n : Math.max(0, Math.min(i, n - 1));
            if (!divider(i)) {
                list.currentIndex = i;
                return;
            }
            i += dir;
        }
    }

    function jump(i, dir) {
        list.currentIndex = i;
        if (shown.length > 0 && divider(i))
            move(dir, false);
    }

    function accept() {
        if (busy !== "" || !visible)
            return;
        if (shown.length > 0 && list.currentIndex >= 0) {
            if (!divider(list.currentIndex))
                accepted(shown[list.currentIndex], rows[shown[list.currentIndex]]);
        } else if (input)
            accepted(-1, field.text);
    }

    // a key by its us name, on any layout (Kb.qml)
    function key(e, name, mods) {
        return Kb.key(e, name, mods);
    }

    function handleKey(e) {
        const k = e.key;
        e.accepted = true;
        if (!visible)
            return;
        if (k === Qt.Key_Escape) {
            cancel();
            return;
        }
        if (busy !== "")
            return;
        const mods = e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier);
        // the grids move the same way everywhere: h/l a cell, j/k a row
        if (gridColumns > 0 && !input && !mods) {
            const step = key(e, "h") ? -1 : key(e, "l") ? 1 : key(e, "k") ? -gridColumns : key(e, "j") ? gridColumns : 0;
            if (step !== 0) {
                gridMoved(step);
                return;
            }
        }
        // tab types nothing, a prompt's menu may take it
        if (keys && (!input || mods || k === Qt.Key_Tab) && keys(e))
            return;
        const ctrl = Qt.ControlModifier;
        const enter = k === Qt.Key_Return || k === Qt.Key_Enter;
        // the search text field has the focus: Run-like input, or searchable
        // with searchFocused. otherwise the list has the focus.
        const inSearchInput = input && (!searchable || searchFocused);
        if (k === Qt.Key_PageUp)
            move(-lines, false);
        else if (k === Qt.Key_PageDown)
            move(lines, false);
        else if (inSearchInput) {
            if (enter && (mods & ctrl))
                accepted(-1, field.text);
            else if (enter || key(e, "m", ctrl))
                accept();
            else if (k === Qt.Key_Up || key(e, "p", ctrl) || key(e, "k", ctrl))
                move(-1, true);
            else if (k === Qt.Key_Down || key(e, "n", ctrl) || key(e, "j", ctrl))
                move(1, true);
            else if (searchable && k === Qt.Key_Tab)
                closeSearch(true);
            else if (k === Qt.Key_Backspace && field.text === "")
                up();
            else if (key(e, "a", ctrl))
                field.input.cursorPosition = 0;
            else if (key(e, "e", ctrl))
                field.input.cursorPosition = field.text.length;
            else if (key(e, "u", ctrl)) {
                field.input.remove(0, field.input.cursorPosition);
                filter();
            } else if (key(e, "w", ctrl)) {
                field.input.text = "";
                filter();
            } else if (key(e, "h", ctrl)) {
                field.input.remove(field.input.cursorPosition - 1, field.input.cursorPosition);
                filter();
            } else
                e.accepted = false;
            return;
        }
        // the list has the focus: searchable with the field shown but not
        // focused, or no input at all
        if (enter)
            accept();
        else if (k === Qt.Key_Up || key(e, "k"))
            move(-1, true);
        else if (k === Qt.Key_Down || key(e, "j"))
            move(1, true);
        else if (k === Qt.Key_Home || (key(e, "g") && !(e.modifiers & Qt.ShiftModifier)))
            jump(0, 1);
        else if (k === Qt.Key_End || key(e, "g"))
            jump(shown.length - 1, -1);
        else if (searchable && (input ? k === Qt.Key_Tab : key(e, "/")))
            openSearch();
        else if (key(e, "q") && field.text !== "")
            closeSearch(false);
        else if (key(e, "q") && parentMenu !== "" && atTop)
            goTo(parentMenu);
        else if (k === Qt.Key_Backspace || key(e, "h"))
            up();
    }

    // a menu that hangs under the bar item that opened it: anchorX is that
    // item's left edge on the screen, -1 for the usual corner
    property int anchorX: -1

    visible: false
    color: "transparent"
    // whole pixels, a fraction would cut off the bottom border
    implicitWidth: Math.ceil(menuWidth)
    implicitHeight: frame.height

    anchors.top: location === "top" || location === "top-right" || anchorX >= 0
    anchors.left: anchorX >= 0
    anchors.right: anchorX >= 0 ? false : location === "top-right" || location === "right"
    // 10px under the 24px bar and from the right edge, or under the item
    margins.top: location === "top" || location === "top-right" || anchorX >= 0 ? 34 : 0
    margins.left: anchorX >= 0 ? Math.max(0, Math.min(anchorX, (root.screen?.width ?? 0) - implicitWidth)) : 0
    margins.right: anchorX >= 0 ? 0 : location === "top-right" || location === "right" ? 10 : 0

    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "menu"
    // all keys go here while it's open
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    // a click anywhere else closes it
    HyprlandFocusGrab {
        active: root.visible && !root.suspended
        windows: [root]
        onCleared: {
            if (root.suspended || Prompt.active)
                return;
            root.cancel();
        }
    }

    // askpass is a quickshell menu too, so only one of them can be on
    // screen: this one hides, and comes back when the prompt is done
    Connections {
        target: Prompt

        function onActiveChanged() {
            if (Prompt.active)
                root.suspend();
            else
                root.resume();
        }
    }

    // the keys stay here until esc or a click outside. hyprland hands them
    // to a window now and then anyway (after bluetooth on, a scan), so when
    // they leave quickshell, drop exclusive and take it back: hyprland
    // focuses a layer that turns exclusive. the askpass menu on top keeps
    // quickshell active, so they don't fight
    Connections {
        target: Qt.application
        function onStateChanged() {
            if (root.visible && Qt.application.state !== Qt.ApplicationActive)
                reclaim.restart();
        }
    }

    // a click outside closes the menu first
    Timer {
        id: reclaim
        interval: 100
        onTriggered: {
            if (!root.visible || root.suspended || Qt.application.state === Qt.ApplicationActive)
                return;
            root.WlrLayershell.keyboardFocus = WlrKeyboardFocus.OnDemand;
            retake.start();
        }
    }

    // a frame later, two commits
    Timer {
        id: retake
        interval: 50
        onTriggered: root.WlrLayershell.keyboardFocus = WlrKeyboardFocus.Exclusive
    }

    Timer {
        id: cascadeEnd
        interval: 200
        onTriggered: root.cascading = false
    }

    FontMetrics {
        id: metrics
        font.family: root.fontFamily
        font.pointSize: root.fontSize
    }

    Item {
        id: keyCatcher
        focus: !root.input
        Keys.onPressed: e => root.handleKey(e)
    }

    Rectangle {
        id: frame
        width: parent.width
        height: Math.ceil(column.implicitHeight) + 2
        color: Theme.bg
        border.width: 1
        border.color: Theme.border

        Column {
            id: column
            x: 1
            y: 1
            width: parent.width - 2
            topPadding: root.title !== "" || root.input ? 8 : 0
            bottomPadding: root.hints.length > 0 ? 7 : 0

            MenuHead {
                visible: root.title !== ""
                width: parent.width
                icon: root.icon
                title: root.title
                status: root.status
                statusAccent: root.statusAccent
                pulse: root.busy !== "" ? root.busy : root.activity
                centered: root.align === Text.AlignHCenter
                font: metrics.font
            }

            Text {
                visible: root.note !== ""
                x: 12
                width: parent.width - 24
                bottomPadding: 6
                text: root.note
                textFormat: Text.PlainText
                wrapMode: Text.Wrap
                color: Theme.dim
                font: metrics.font
            }

            Loader {
                active: root.body !== null && !root.bodyUnder
                visible: active
                width: parent.width
                sourceComponent: root.body
            }

            SearchField {
                id: field
                width: parent.width
                open: root.input
                placeholder: root.prompt
                count: root.lines > 0 && root.rows.length > 0 ? `${root.shown.length}/${root.rows.length}` : ""
                password: root.password
                font: metrics.font
                onEdited: root.filter()
                onPressed: e => root.handleKey(e)
            }

            Loader {
                active: root.body !== null && root.bodyUnder
                visible: active
                width: parent.width
                sourceComponent: root.body
            }

            ListView {
                id: list
                visible: root.lines > 0
                width: parent.width
                height: root.lines * rowHeight
                clip: true
                model: root.shown
                boundsBehavior: Flickable.StopAtBounds

                // the cursor glides from row to row
                highlight: Rectangle {
                    color: Theme.selBg
                    opacity: list.currentItem?.opacity ?? 1
                }
                highlightMoveDuration: 90
                highlightMoveVelocity: -1
                highlightResizeDuration: 0

                readonly property real rowHeight: Math.ceil(metrics.height) + 2 * root.padV

                delegate: MenuRow {
                    menu: root
                    list: root.rowsView
                }

                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: root.rows.length > 0 ? "nothing found" : root.empty
                    color: Theme.dim
                    font: metrics.font
                    opacity: visible ? 1 : 0
                    Behavior on opacity {
                        NumberAnimation {
                            duration: 200
                        }
                    }
                }

                Rectangle {
                    z: 1
                    visible: list.contentHeight > list.height + 1
                    anchors.right: parent.right
                    anchors.rightMargin: 2
                    width: 2
                    height: parent.height
                    color: "transparent"

                    Rectangle {
                        width: parent.width
                        height: Math.max(12, parent.height * list.visibleArea.heightRatio)
                        y: parent.height * list.visibleArea.yPosition
                        color: Theme.fg
                        opacity: 0.5
                    }
                }
            }

            KeyHints {
                visible: root.hints.length > 0
                x: 12
                width: parent.width - 24
                topPadding: 6
                hints: root.hints
            }
        }
    }
}
