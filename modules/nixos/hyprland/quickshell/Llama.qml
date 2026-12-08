pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the local llama.cpp model llama-swap keeps up (modules/nixos/llama-swap):
// the bar shows the model while it's loaded and its decode speed while it
// generates. /running says which model is up and on which port, that model's
// own /slots says whether a slot is busy and how many tokens it has decoded.
// the backend port is polled directly, not through /upstream: llama-swap
// counts that as a request, and a model with a ttl would never swap out.
// unload() posts /api/models/unload/<model>, so the bar can free the gpu
// without waiting for the model's ttl
Singleton {
    id: root

    readonly property string api: "http://127.0.0.1:11434"

    // the model llama-swap has up, "" while none or the service is down
    property string model: ""
    // state "starting": the weights are still loading
    property bool loading: false
    // a request is in the slot, tps is the speed of the last second
    property bool busy: false
    property double tps: 0
    // the last request's speed, the bar shows it dim for a while after
    property double lastTps: 0
    property double lastAt: 0
    // the unload request is in flight
    property bool unloading: false

    readonly property string phase: model === "" ? "off" : loading ? "loading" : busy ? "gen" : "idle"

    property string proxy: ""
    property double prevTokens: 0
    property double prevAt: 0
    property bool prevBusy: false
    property int runFails: 0
    property int slotFails: 0

    function reset() {
        model = "";
        proxy = "";
        loading = false;
        busy = false;
        tps = 0;
        lastTps = 0;
        lastAt = 0;
        prevTokens = 0;
        prevAt = 0;
        prevBusy = false;
    }

    function parseRunning(text) {
        let list;
        try {
            list = JSON.parse(text).running ?? [];
        } catch (e) {
            reset();
            return;
        }
        // local llama.cpp models only: sd-server has no tokens, --embeddings
        // is a different kind of work
        const chat = list.filter(m => (m.cmd ?? "").includes("llama-server") && !(m.cmd ?? "").includes("--embeddings"));
        const active = chat.find(m => m.state === "ready") ?? chat.find(m => m.state === "starting");
        if (!active) {
            reset();
            return;
        }
        if (active.model !== model) {
            model = active.model;
            proxy = active.proxy ?? "";
            busy = false;
            tps = 0;
            lastTps = 0;
            lastAt = 0;
            prevTokens = 0;
            prevAt = 0;
            prevBusy = false;
        }
        loading = active.state !== "ready";
    }

    function parseSlots(text) {
        let list;
        try {
            list = JSON.parse(text);
        } catch (e) {
            return;
        }
        let tokens = 0;
        let any = false;
        for (const s of list) {
            if (!s.is_processing)
                continue;
            any = true;
            const nt = s.next_token;
            tokens += (Array.isArray(nt) ? nt[0]?.n_decoded : nt?.n_decoded) ?? 0;
        }
        const now = Date.now();
        if (any && prevBusy && prevAt > 0) {
            const dt = (now - prevAt) / 1000;
            const d = tokens - prevTokens;
            // n_decoded restarts at 0 between requests, and a prefill sample
            // stands still; only a sane positive step is a rate
            if (dt > 0.2 && d >= 0 && d / dt < 1000)
                tps = d / dt;
        } else if (any) {
            tps = 0;
        }
        if (!any && prevBusy) {
            // a request shorter than one poll has no rate to keep
            if (tps >= 1) {
                lastTps = tps;
                lastAt = now;
            }
            tps = 0;
        }
        busy = any;
        prevBusy = any;
        prevTokens = any ? tokens : 0;
        prevAt = now;
    }

    // stop the model now: llama-swap keeps it in vram until its ttl runs out
    function unload() {
        if (model === "" || unloading)
            return;
        unloading = true;
        // the id is read now: a swap in between must not stop another model
        unloadProc.command = ["curl", "-sf", "-X", "POST", "--max-time", "10", `${api}/api/models/unload/${encodeURIComponent(model)}`];
        unloadProc.running = true;
    }

    // which model is up, every two seconds
    Timer {
        interval: 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: up.running = true
    }

    Process {
        id: up
        command: ["curl", "-sf", "--max-time", "2", `${root.api}/running`]
        stdout: StdioCollector {
            id: upOut
        }
        onExited: code => {
            if (code !== 0) {
                // llama-swap restarts: hide only after a few misses, not on
                // one slow reply
                if (++root.runFails >= 3)
                    root.reset();
                return;
            }
            root.runFails = 0;
            root.parseRunning(upOut.text);
        }
    }

    // whether the model's slot works, and how fast, every second
    Timer {
        interval: 1000
        running: root.model !== "" && !root.loading && root.proxy !== ""
        repeat: true
        onTriggered: slotProc.running = true
    }

    Process {
        id: slotProc
        command: ["curl", "-sf", "--max-time", "2", `${root.proxy}/slots`]
        stdout: StdioCollector {
            id: slotOut
        }
        onExited: code => {
            if (code !== 0) {
                if (++root.slotFails >= 3)
                    root.busy = false;
                return;
            }
            root.slotFails = 0;
            root.parseSlots(slotOut.text);
        }
    }

    Process {
        id: unloadProc
        onExited: code => {
            root.unloading = false;
            // the model is stopped: hide it at once, the next /running poll
            // would only confirm it
            if (code === 0)
                root.reset();
        }
    }

    // the speed of a short answer stays visible for a while
    Timer {
        interval: 1000
        running: root.lastAt > 0
        repeat: true
        onTriggered: {
            if (Date.now() - root.lastAt > 15000)
                root.lastAt = 0;
        }
    }
}
