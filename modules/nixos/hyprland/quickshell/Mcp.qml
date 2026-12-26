pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the two manual index updates (modules/nixos/mcp-update): a button is
// orange while the check says the index is behind, bounces while the unit
// runs, a click starts it. docs: a click syncs the changed sources, a
// right click also refreshes the unchanged ones against upstream.
// the check writes the state, systemd owns running
Singleton {
    id: root

    readonly property string statePath: "/run/mcp-update/state.json"

    property bool notesDirty: false
    property bool docsDirty: false
    property bool notesRun: false
    property bool docsRun: false

    function parseState(text) {
        try {
            const s = JSON.parse(text);
            notesDirty = !!s.notes;
            docsDirty = !!s.docs;
        } catch (e) { }
    }

    function parseRun(text) {
        const active = {};
        let unit = "";
        for (const line of text.split("\n")) {
            if (line.startsWith("Id="))
                unit = line.slice(3).trim();
            else if (line.startsWith("ActiveState="))
                active[unit] = line.slice(12).trim();
        }
        const running = u => ["active", "activating", "reloading"].includes(active[u] ?? "");
        notesRun = running("notes-mcp-update.service");
        docsRun = running("docs-mcp-update.service") || running("docs-mcp-refresh.service");
    }

    function start(what, full) {
        if (notesRun || docsRun)
            return;
        // the unit takes a moment to show up as active; start the animation
        // now and let the poll correct a failed start
        if (what === "notes")
            notesRun = true;
        else
            docsRun = true;
        const unit = what === "notes" ? "notes-mcp-update.service" : full ? "docs-mcp-refresh.service" : "docs-mcp-update.service";
        Quickshell.execDetached(["systemctl", "start", "--no-block", unit]);
    }

    // 2 s is plenty for a manual update button; one systemctl call and a
    // FileView instead of cat + bash + two systemctl processes every second
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            state.reload();
            if (!run.running)
                run.running = true;
        }
    }

    FileView {
        id: state
        path: root.statePath
        printErrors: false
        onLoaded: root.parseState(text())
    }

    Process {
        id: run
        command: [
            "systemctl",
            "show",
            "-p", "Id",
            "-p", "ActiveState",
            "notes-mcp-update.service",
            "docs-mcp-update.service",
            "docs-mcp-refresh.service"
        ]
        stdout: StdioCollector {
            id: runOut
        }
        onExited: code => {
            if (code === 0)
                root.parseRun(runOut.text);
        }
    }
}
