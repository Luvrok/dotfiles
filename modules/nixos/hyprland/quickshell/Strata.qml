pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// rustingstrata (modules/home/services/rustingstrata.nix): the second local
// engine, for MoE models that do not fit in vram. /api/stats is the chat
// page's own status, so the menu shows the same numbers. /api/stats answers
// 200 even with no model; /health answers 503 then, so stats is the probe.
Singleton {
    id: root

    readonly property string api: "http://127.0.0.1:11435"

    // the server is up: /api/stats answered. a model is not required
    property bool running: false
    // the loaded model, "" with none or the service down
    property string model: ""
    // off, loading, unloaded, idle, prefill, decode
    property string phase: "off"
    property bool unloading: false

    property real prefillPct: 0
    property double prefillTps: 0
    property int decoded: 0
    property double decodeTps: 0
    property double lastPromptTps: 0
    property double lastDecodeTps: 0

    property int ctxSize: 0
    property int ctxUsed: 0

    // the same system meters as the llama page: one card, one set of numbers
    readonly property double vramUsed: Llama.vramUsed
    readonly property double vramTotal: Llama.vramTotal
    readonly property double ramUsed: Llama.ramUsed
    readonly property double ramTotal: Llama.ramTotal
    readonly property int gpuBusy: Llama.gpuBusy
    readonly property int gpuTemp: Llama.gpuTemp
    readonly property bool gpuKnown: Llama.gpuKnown

    // the decode samples of the last five seconds, for the live rate
    property var samples: []
    property int fails: 0

    function rate(seconds) {
        if (samples.length < 2)
            return 0;
        const last = samples[samples.length - 1];
        let first = samples[0];
        for (const s of samples) {
            if ((last.t - s.t) / 1000 <= seconds) {
                first = s;
                break;
            }
        }
        const dt = (last.t - first.t) / 1000;
        const d = last.n - first.n;
        return dt < 1 || d < 0 ? 0 : d / dt;
    }

    function reset() {
        running = false;
        model = "";
        phase = "off";
        unloading = false;
        prefillPct = 0;
        prefillTps = 0;
        decoded = 0;
        decodeTps = 0;
        lastPromptTps = 0;
        lastDecodeTps = 0;
        ctxSize = 0;
        ctxUsed = 0;
        samples = [];
    }

    // the server keeps one history across models: the last request shown
    // under a model has to be that model's
    function lastRecent(d) {
        const r = d.recent ?? [];
        const m = d.model ?? "";
        for (let i = r.length - 1; i >= 0; i--)
            if ((r[i].model ?? "") === m)
                return r[i];
        return null;
    }

    function parseStats(text) {
        let d;
        try {
            d = JSON.parse(text);
        } catch (e) {
            return;
        }
        running = true;
        fails = 0;
        // the stats keep the last model's name after an unload; clear it, or
        // the menu's unload button keys on a name with nothing to unload
        model = d.unloaded ? "" : (d.model ?? "");
        const state = d.state ?? "idle";
        phase = d.loading ? "loading" : d.unloaded ? "unloaded" : state === "reading" ? "prefill" : state === "generating" ? "decode" : "idle";
        ctxSize = d.ctx ?? 0;
        const prompt = d.live_prompt ?? 0;
        const live = d.live_tokens ?? 0;
        const last = lastRecent(d);
        prefillPct = phase === "prefill" && prompt > 0 ? Math.min(1, (d.live_prompt_read ?? 0) / prompt) : 0;
        prefillTps = phase === "prefill" ? (d.live_prefill_tok_s ?? 0) : 0;
        if (phase === "decode") {
            decoded = live;
            ctxUsed = prompt + live;
            samples.push({ t: Date.now(), n: live });
            while (samples.length > 0 && Date.now() - samples[0].t > 5000)
                samples.shift();
            decodeTps = rate(3);
        } else {
            decoded = 0;
            decodeTps = 0;
            samples = [];
            if (phase === "prefill")
                ctxUsed = prompt;
            else if (phase === "unloaded" || phase === "off")
                ctxUsed = 0;
            else if (last)
                ctxUsed = (last.prompt_tokens ?? 0) + (last.completion_tokens ?? 0);
            else
                ctxUsed = 0;
        }
        if (last) {
            // the page's own formula: the first reply token is not decoded
            lastDecodeTps = (last.completion_tokens ?? 0) > 1 && (last.decode_ms ?? 0) > 0 ? (last.completion_tokens - 1) * 1000 / last.decode_ms : 0;
            const fresh = (last.prompt_tokens ?? 0) - Math.min(last.cached_tokens ?? 0, last.prompt_tokens ?? 0);
            lastPromptTps = fresh > 0 && (last.prefill_ms ?? 0) > 0 ? fresh * 1000 / last.prefill_ms : 0;
        } else {
            lastDecodeTps = 0;
            lastPromptTps = 0;
        }
    }

    // POST /api/unload: the page's slash command; an empty JSON object
    function unload() {
        if (model === "" || unloading)
            return;
        unloading = true;
        unloadProc.command = ["curl", "-sf", "-X", "POST", "-H", "Content-Type: application/json", "-d", "{}", "--max-time", "10", `${api}/api/unload`];
        unloadProc.running = true;
    }

    // every second while it answers, every three while it is down
    Timer {
        interval: root.running ? 1000 : 3000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: statsProc.running = true
    }

    Process {
        id: statsProc
        command: ["curl", "-sf", "--max-time", "2", `${root.api}/api/stats`]
        stdout: StdioCollector {
            id: statsOut
        }
        onExited: code => {
            if (code !== 0) {
                // a restart is a few seconds: hide only after three misses
                if (++root.fails >= 3)
                    root.reset();
                return;
            }
            root.fails = 0;
            root.parseStats(statsOut.text);
        }
    }

    Process {
        id: unloadProc
        onExited: code => {
            root.unloading = false;
        }
    }
}
