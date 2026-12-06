pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the two manual index updates (modules/nixos/mcp-update): a button is
// orange while the check says the index is behind, bounces while the unit
// runs, a click starts it. the check writes the state, systemd owns running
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
        const lines = text.trim().split("\n");
        notesRun = lines[0] === "1";
        docsRun = lines[1] === "1";
    }

    function start(what) {
        if (notesRun || docsRun)
            return;
        // the unit takes a moment to show up as active; start the animation
        // now and let the poll correct a failed start
        if (what === "notes")
            notesRun = true;
        else
            docsRun = true;
        Quickshell.execDetached(["systemctl", "start", "--no-block", `${what}-mcp-update.service`]);
    }

    Timer {
        interval: 1000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            if (!state.running)
                state.running = true;
            if (!run.running)
                run.running = true;
        }
    }

    Process {
        id: state
        command: ["cat", root.statePath]
        stdout: StdioCollector {
            id: stateOut
        }
        stderr: StdioCollector { }
        onExited: code => {
            if (code === 0)
                root.parseState(stateOut.text);
        }
    }

    Process {
        id: run
        command: [
            "bash",
            "-c",
            "for u in notes docs; do s=$(systemctl show -p ActiveState --value \"$u-mcp-update.service\"); case \"$s\" in active|activating|reloading) echo 1;; *) echo 0;; esac; done"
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
