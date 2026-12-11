pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the local llama.cpp model llama-swap keeps up (modules/nixos/llama-swap).
// /running says which model is up and on which port; that model's /slots
// says whether a slot works, how much of the prompt is processed and how many
// tokens it has decoded; its /metrics (the server runs with --metrics) has the
// smoothed prompt and decode throughput and the request counters. the backend
// port is polled directly, not through /upstream: llama-swap counts that as a
// request, and a model with a ttl would never swap out
Singleton {
    id: root

    readonly property string api: "http://127.0.0.1:11434"

    // the model llama-swap has up, "" while none or the service is down
    property string model: ""
    property string proxy: ""
    // "starting" while the weights load
    property bool loading: false

    // what the model is doing: off, loading, prefill, decode, idle
    property string phase: "off"

    // prefill of the current request: progress 0..1 and tokens/s, from the
    // server's own "prompt processing" log lines (/slots has no live progress)
    property real prefillPct: 0
    property double prefillTps: 0
    property double prefillAt: 0
    property int promptCached: 0
    // decode of the current request, tokens
    property int decoded: 0

    // tokens/s, the server's own smoothed numbers (llama.cpp keeps a short
    // bucket), 0 when the model is not doing that kind of work
    property double promptTps: 0
    property double decodeTps: 0
    // the last finished request, kept for the menu
    property double lastPromptTps: 0
    property double lastDecodeTps: 0

    // context of the slot, tokens
    property int ctxSize: 0
    property int ctxUsed: 0

    // gpu and system memory, bytes
    property double vramUsed: 0
    property double vramTotal: 0
    property double ramUsed: 0
    property double ramTotal: 0

    // the unload request is in flight
    property bool unloading: false

    property int runFails: 0
    property int slotFails: 0
    property bool prevBusy: false

    // the counters from /metrics, they only move when a request ends: the
    // difference between two of them is that request's average
    property double promptTokensTotal: 0
    property double promptSecondsTotal: 0
    property double predictedTokensTotal: 0
    property double predictedSecondsTotal: 0
    property bool haveTotals: false

    // the last few slot samples, for the live rate over a couple of seconds
    property var samples: []

    function rate(list, key, seconds) {
        if (list.length < 2)
            return 0;
        const last = list[list.length - 1];
        let first = list[0];
        for (let i = list.length - 1; i >= 0; i--) {
            if ((last.t - list[i].t) / 1000 <= seconds) {
                first = list[i];
                continue;
            }
            break;
        }
        const dt = (last.t - first.t) / 1000;
        const d = last[key] - first[key];
        if (dt < 1 || d < 0)
            return 0;
        return d / dt;
    }

    function reset() {
        model = "";
        proxy = "";
        loading = false;
        phase = "off";
        prefillPct = 0;
        prefillTps = 0;
        promptCached = 0;
        decoded = 0;
        promptTps = 0;
        decodeTps = 0;
        ctxSize = 0;
        ctxUsed = 0;
        prevBusy = false;
        samples = [];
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
            promptTps = 0;
            decodeTps = 0;
            prevBusy = false;
        }
        loading = active.state !== "ready";
        if (loading)
            phase = "loading";
        else if (phase === "loading" || phase === "off")
            phase = "idle";
    }

    function parseSlots(text) {
        let list;
        try {
            list = JSON.parse(text);
        } catch (e) {
            return;
        }
        let busy = false;
        for (const s of list) {
            ctxSize = s.n_ctx ?? ctxSize;
            const nt = s.next_token;
            const n = (Array.isArray(nt) ? nt[0]?.n_decoded : nt?.n_decoded) ?? 0;
            if (!s.is_processing) {
                // the slot keeps the last task's numbers: the menu still
                // shows how much context that was
                if ((s.n_prompt_tokens ?? 0) > 0)
                    ctxUsed = s.n_prompt_tokens;
                continue;
            }
            busy = true;
            promptCached = s.n_prompt_tokens_cache ?? 0;
            decoded = n;
            ctxUsed = s.n_prompt_tokens ?? 0;
        }
        if (!busy) {
            // the request ended: the counters' difference is its average,
            // read on the next metrics poll
            if (prevBusy) {
                if (decodeTps >= 1)
                    lastDecodeTps = decodeTps;
                if (promptTps >= 1)
                    lastPromptTps = promptTps;
            }
            promptTps = 0;
            decodeTps = 0;
            decoded = 0;
            samples = [];
            prefillPct = 0;
            prefillTps = 0;
            phase = model === "" ? "off" : loading ? "loading" : "idle";
        } else {
            // prefill runs before the first decoded token
            phase = decoded > 0 ? "decode" : "prefill";
            samples.push({ t: Date.now(), n: decoded });
            while (samples.length > 0 && Date.now() - samples[0].t > 5000)
                samples.shift();
            decodeTps = rate(samples, "n", 3);
        }
        prevBusy = busy;
    }

    // the server's prometheus text. its gauges stay at zero while a request
    // runs, the counters move when it ends: keep them and diff
    function parseMetrics(text) {
        const before = {
            p: promptTokensTotal,
            ps: promptSecondsTotal,
            n: predictedTokensTotal,
            ns: predictedSecondsTotal
        };
        let seen = 0;
        for (const line of text.split("\n")) {
            if (line.startsWith("#") || !line.startsWith("llamacpp:"))
                continue;
            const i = line.indexOf(" ");
            if (i < 0)
                continue;
            const name = line.slice(9, i);
            const value = parseFloat(line.slice(i + 1));
            if (isNaN(value))
                continue;
            if (name === "prompt_tokens_total") {
                promptTokensTotal = value;
                seen++;
            } else if (name === "prompt_seconds_total") {
                promptSecondsTotal = value;
                seen++;
            } else if (name === "tokens_predicted_total") {
                predictedTokensTotal = value;
                seen++;
            } else if (name === "tokens_predicted_seconds_total") {
                predictedSecondsTotal = value;
                seen++;
            }
        }
        if (seen < 4)
            return;
        if (haveTotals && !prevBusy) {
            const dt = predictedTokensTotal - before.n;
            const dts = predictedSecondsTotal - before.ns;
            const dp = promptTokensTotal - before.p;
            const dps = promptSecondsTotal - before.ps;
            if (dt > 0 && dts > 0)
                lastDecodeTps = dt / dts;
            if (dp > 0 && dps > 0)
                lastPromptTps = dp / dps;
        }
        haveTotals = true;
    }

    // the largest vram of the machine: the dgpu, not the igpu
    function parseVram(text) {
        const parts = text.trim().split(/\s+/);
        if (parts.length >= 2) {
            vramTotal = parseFloat(parts[0]);
            vramUsed = parseFloat(parts[1]);
        }
    }

    function parseMeminfo(text) {
        const kb = name => parseFloat(text.match(new RegExp(`^${name}:\\s+(\\d+)`, "m"))?.[1]);
        const total = kb("MemTotal");
        const avail = kb("MemAvailable");
        if (!isNaN(total) && !isNaN(avail)) {
            ramTotal = total * 1024;
            ramUsed = (total - avail) * 1024;
        }
    }

    // the server's own lines in the journal: live prefill progress and rate,
    // and the final speeds of a request (the "print_timing" line)
    function parseLog(line) {
        let m = line.match(/prompt processing, n_tokens =\s+\d+, progress = ([\d.]+), t =\s+[\d.]+ s \/ ([\d.]+) tokens per second/);
        if (m) {
            prefillPct = Math.min(1, parseFloat(m[1]));
            prefillTps = parseFloat(m[2]);
            prefillAt = Date.now();
            phase = "prefill";
            return;
        }
        m = line.match(/prompt eval time =.*?([\d.]+) tokens per second/);
        if (m) {
            lastPromptTps = parseFloat(m[1]);
            return;
        }
        m = line.match(/\|\s+eval time =.*?([\d.]+) tokens per second/);
        if (m) {
            lastDecodeTps = parseFloat(m[1]);
            return;
        }
        m = line.match(/print_timing:.*tg_3s =\s+([\d.]+) t\/s/);
        if (m)
            lastDecodeTps = parseFloat(m[1]);
    }

    // the llama-swap journal: llama-server's output lands there
    Process {
        id: log

        command: ["journalctl", "-u", "llama-swap", "-f", "-n", "0", "--output=cat"]
        running: true
        stdout: SplitParser {
            onRead: line => root.parseLog(line)
        }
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

    // the slot and the server's metrics, every second while the model is up
    Timer {
        interval: 1000
        running: root.model !== "" && !root.loading && root.proxy !== ""
        repeat: true
        onTriggered: {
            slotProc.running = true;
            metricsProc.running = true;
        }
    }

    Process {
        id: slotProc
        command: ["curl", "-sf", "--max-time", "2", `${root.proxy}/slots`]
        stdout: StdioCollector {
            id: slotOut
        }
        onExited: code => {
            if (code !== 0) {
                // a slow reply during a long prefill must not look idle
                ++root.slotFails;
                return;
            }
            root.slotFails = 0;
            root.parseSlots(slotOut.text);
        }
    }

    Process {
        id: metricsProc
        command: ["curl", "-sf", "--max-time", "2", `${root.proxy}/metrics`]
        stdout: StdioCollector {
            id: metricsOut
        }
        onExited: code => {
            if (code === 0)
                root.parseMetrics(metricsOut.text);
        }
    }

    // the gpu's vram and the system memory, every two seconds while it runs
    Timer {
        interval: 2000
        running: root.model !== ""
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            vramProc.running = true;
            meminfo.reload();
        }
    }

    Process {
        id: vramProc
        // the card with the most vram: the dgpu, not the igpu that shares ram
        command: [
            "sh",
            "-c",
            "for f in /sys/class/drm/card*/device/mem_info_vram_total; do d=$(dirname \"$f\"); echo \"$(cat \"$f\") $(cat \"$d/mem_info_vram_used\")\"; done | sort -n | tail -1"
        ]
        stdout: StdioCollector {
            id: vramOut
        }
        onExited: code => {
            if (code === 0)
                root.parseVram(vramOut.text);
        }
    }

    FileView {
        id: meminfo
        path: "/proc/meminfo"
        onLoaded: root.parseMeminfo(text())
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
}
