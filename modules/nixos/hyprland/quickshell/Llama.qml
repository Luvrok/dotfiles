pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// the local llama.cpp model llama-swap keeps up (modules/nixos/llama-swap).
// /running says which model is up and on which port. that model's /slots says
// whether a slot is busy, how many tokens it has decoded and how big its
// context is: polled once a second while the model works. a slot can answer
// late during a long prefill, so a missed poll never changes the state. the
// server's own lines in the llama-swap journal carry the prefill progress and
// the speed of each request. the backend port is polled directly, not through
// /upstream: llama-swap counts that as a request, and a model with a ttl would
// never swap out
Singleton {
    id: root

    readonly property string api: "http://127.0.0.1:11434"

    // the model llama-swap has up, "" while none or the service is down
    property string model: ""
    property string proxy: ""
    // "starting" while the weights load
    property bool loading: false
    // the model has an image projector; visionCpu when it runs on the cpu
    // (--no-mmproj-offload): a slow prefill on such a model is the image
    property bool hasVision: false
    property bool visionCpu: false

    // what the model is doing: off, loading, prefill, decode, idle
    property string phase: "off"

    // the prefill of the current request, from the log: progress 0..1 and
    // tokens/s
    property real prefillPct: 0
    property double prefillTps: 0
    // the decode of the current request: tokens so far and its live speed
    property int decoded: 0
    property double decodeTps: 0
    // the server's own 3 s rate from the last print_timing line, and when
    // it arrived: fresher than the /slots delta, so it wins while it is
    property double logDecodeTps: 0
    property double logDecodeAt: 0
    // the last finished request, from the log
    property double lastPromptTps: 0
    property double lastDecodeTps: 0

    // the slot's context, tokens
    property int ctxSize: 0
    property int ctxUsed: 0

    // gpu and system memory, bytes
    property double vramUsed: 0
    property double vramTotal: 0
    property double ramUsed: 0
    property double ramTotal: 0
    // llama's own share of them, bytes
    property double llamaRam: 0
    property double llamaVram: 0
    // vramUsed while no chat model was up: llamaVram is the delta over it.
    // an approximation: desktop vram drift while the model is up is counted
    property double vramBase: 0
    // true once a sample was taken after /running confirmed no chat model:
    // a sample before the first /running reply may already include a
    // model that was up before quickshell started
    property bool vramBaseValid: false
    property bool runningKnown: false
    // the dgpu's busy percent, 0..100
    property int gpuBusy: 0
    // the dgpu's edge temperature in °C, hwmon temp1_input, 0 when unknown
    property int gpuTemp: 0
    // true once a real temperature was read, and never cleared: the gpu
    // row keys on this, not on the last sample, so one missed poll does
    // not make it blink
    property bool gpuKnown: false

    // the unload request is in flight
    property bool unloading: false

    property int runFails: 0
    // bumps when the model goes away or changes: late /slots replies of the
    // previous one are dropped
    property int generation: 0
    // the decode samples of the last five seconds, for the live rate
    property var samples: []

    // tokens/s over the last few seconds of samples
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
        generation++;
        slotProc.running = false;
        model = "";
        proxy = "";
        loading = false;
        hasVision = false;
        visionCpu = false;
        phase = "off";
        prefillPct = 0;
        prefillTps = 0;
        decoded = 0;
        decodeTps = 0;
        logDecodeTps = 0;
        logDecodeAt = 0;
        ctxSize = 0;
        ctxUsed = 0;
        // the system meters (vram, ram, gpu) are not model state: reset()
        // runs on every /running poll while no model is up, and zeroing
        // them here made the gpu row blink between polls
        llamaVram = 0;
        llamaRam = 0;
        samples = [];
        // an unloaded model has no last request to show
        lastDecodeTps = 0;
        lastPromptTps = 0;
    }

    function parseRunning(text) {
        let list;
        try {
            list = JSON.parse(text).running ?? [];
        } catch (e) {
            runningKnown = false;
            reset();
            return;
        }
        runningKnown = true;
        // local llama.cpp models only: sd-server has no tokens, --embeddings
        // is a different kind of work
        const chat = list.filter(m => (m.cmd ?? "").includes("llama-server") && !(m.cmd ?? "").includes("--embeddings"));
        const active = chat.find(m => m.state === "ready") ?? chat.find(m => m.state === "starting");
        if (!active) {
            reset();
            return;
        }
        const changed = active.model !== model;
        if (changed) {
            generation++;
            slotProc.running = false;
            model = active.model;
            proxy = active.proxy ?? "";
            const cmd = active.cmd ?? "";
            hasVision = cmd.includes("--mmproj");
            visionCpu = hasVision && cmd.includes("--no-mmproj-offload");
            // the speeds of the model before belong to it, not to this one
            decodeTps = 0;
            lastDecodeTps = 0;
            lastPromptTps = 0;
            ctxUsed = 0;
            ctxSize = 0;
        }
        const wasLoading = loading;
        loading = active.state !== "ready";
        if (loading) {
            if (!wasLoading) {
                generation++;
                slotProc.running = false;
            }
            phase = "loading";
        } else if (changed || phase === "loading" || phase === "off")
            phase = "idle";
    }

    function parseSlots(text, gen) {
        if (gen !== generation)
            return;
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
            if (s.is_processing) {
                busy = true;
                // a new request: the previous request's tg_3s is not ours
                if (n === 0 && phase !== "prefill") {
                    logDecodeTps = 0;
                    logDecodeAt = 0;
                }
                decoded = n;
                ctxUsed = (s.n_prompt_tokens ?? 0) + n;
            } else if ((s.n_prompt_tokens ?? 0) > 0 && ctxUsed === 0) {
                // the slot keeps the last request's context: the menu shows it
                // until a new request starts; the generated tokens are kept
                // from the last busy poll
                ctxUsed = s.n_prompt_tokens;
            }
        }
        if (!busy) {
            // the request is over, its speeds came from the log's lines
            decoded = 0;
            decodeTps = 0;
            logDecodeTps = 0;
            logDecodeAt = 0;
            samples = [];
            prefillPct = 0;
            prefillTps = 0;
            phase = model === "" ? "off" : loading ? "loading" : "idle";
            return;
        }
        // prefill runs before the first decoded token
        phase = decoded > 0 ? "decode" : "prefill";
        samples.push({ t: Date.now(), n: decoded });
        while (samples.length > 0 && Date.now() - samples[0].t > 5000)
            samples.shift();
        // the server's tg_3s is the same 3 s window and covers a poll that
        // came between two samples; fall back to the slot delta when it is old
        decodeTps = logDecodeAt > 0 && Date.now() - logDecodeAt < 6000 ? logDecodeTps : rate(3);
    }

    // the server's lines in the journal: the prefill progress and rate of the
    // running request, and the speeds it finished with. tg is the average of
    // the whole decode and becomes the menu's "last"; tg_3s is the server's
    // own 3 s window and wins over the /slots delta while it is fresh
    function parseLog(line) {
        let m = line.match(/prompt processing, n_tokens =\s+\d+, progress = ([\d.]+), t =\s+[\d.]+ s \/ ([\d.]+) tokens per second/);
        if (m) {
            prefillPct = Math.min(1, parseFloat(m[1]));
            prefillTps = parseFloat(m[2]);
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
        m = line.match(/print_timing:.*\btg_3s =\s+([\d.]+) t\/s/);
        if (m) {
            logDecodeTps = parseFloat(m[1]);
            logDecodeAt = Date.now();
            if (phase === "decode")
                decodeTps = logDecodeTps;
        }
        m = line.match(/print_timing:.*\btg =\s+([\d.]+) t\/s/);
        if (m)
            lastDecodeTps = parseFloat(m[1]);
    }

    // the glimmer slots' totals at 192k from the llama-swap config
    // (weights on the gpu + kv + compute + draft delta), used only
    // when no valid baseline was captured: quickshell started while
    // the model was already up
    function estimateVram(m) {
        const mib = 1048576;
        if (m.includes("ora31-draft"))
            return 13939 * mib;
        if (m.includes("ora31"))
            return 13049 * mib;
        if (m.includes("iq3xxs-draft"))
            return 13692 * mib;
        if (m.includes("iq3s-draft"))
            return 14462 * mib;
        if (m.includes("iq3xxs"))
            return 12802 * mib;
        if (m.includes("iq3s"))
            return 13572 * mib;
        return 0;
    }

    // the largest vram of the machine: the dgpu, not the igpu. the fourth
    // field is the edge temperature, millidegrees from hwmon temp1_input
    function parseVram(text) {
        const parts = text.trim().split(/\s+/);
        if (parts.length >= 2) {
            vramTotal = parseFloat(parts[0]);
            vramUsed = parseFloat(parts[1]);
            gpuBusy = parts.length > 2 ? Math.max(0, Math.min(100, Math.round(parseFloat(parts[2])) || 0)) : 0;
            const t = parts.length > 3 ? parseFloat(parts[3]) / 1000 : NaN;
            gpuTemp = isNaN(t) ? 0 : Math.round(t);
            if (gpuTemp > 0)
                gpuKnown = true;
            if (model === "") {
                vramBase = vramUsed;
                llamaVram = 0;
                if (runningKnown)
                    vramBaseValid = true;
            } else if (vramBaseValid) {
                llamaVram = Math.max(0, vramUsed - vramBase);
            } else {
                llamaVram = estimateVram(model);
            }
        }
    }

    function parseLlamaRam(text) {
        const b = parseFloat(text.trim());
        llamaRam = isNaN(b) ? 0 : b;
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
                root.runningKnown = false;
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

    // the slot, every second while the model works
    Timer {
        interval: 1000
        running: root.model !== "" && !root.loading && root.proxy !== ""
        repeat: true
        onTriggered: {
            if (!slotProc.running) {
                slotProc.gen = root.generation;
                slotProc.running = true;
            }
        }
    }

    Process {
        id: slotProc
        property int gen: 0
        command: ["curl", "-sf", "--max-time", "2", `${root.proxy}/slots`]
        stdout: StdioCollector {
            id: slotOut
        }
        onExited: code => {
            if (code === 0)
                root.parseSlots(slotOut.text, slotProc.gen);
        }
    }

    // the gpu load, vram and the system memory: every second while a model
    // is up, every two when none is, so the always-open menu has the memory
    Timer {
        interval: root.model !== "" ? 1000 : 2000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            vramProc.running = true;
            llamaRamProc.running = true;
            meminfo.reload();
        }
    }

    Process {
        id: vramProc
        // the card with the most vram: the dgpu, not the igpu that shares ram.
        // the last field is the edge temperature, from the card's hwmon
        command: [
            "sh",
            "-c",
            "for f in /sys/class/drm/card*/device/mem_info_vram_total; do d=$(dirname \"$f\"); echo \"$(cat \"$f\") $(cat \"$d/mem_info_vram_used\") $(cat \"$d/gpu_busy_percent\" 2>/dev/null || echo 0) $(cat \"$d\"/hwmon/hwmon*/temp1_input 2>/dev/null | head -n 1)\"; done | sort -n | tail -1"
        ]
        stdout: StdioCollector {
            id: vramOut
        }
        onExited: code => {
            if (code === 0)
                root.parseVram(vramOut.text);
        }
    }

    // llama-server's own rss: the persistent embed server is a different job
    // and is skipped, though it runs as the same comm; vanishing pids just
    // read as empty
    Process {
        id: llamaRamProc
        command: [
            "sh",
            "-c",
            "for p in /proc/[0-9]*; do [ \"$(cat \"$p/comm\" 2>/dev/null)\" = llama-server ] || continue; grep -qa -- --embeddings \"$p/cmdline\" 2>/dev/null && continue; awk '/^VmRSS:/ {print $2}' \"$p/status\" 2>/dev/null; done | awk '{s+=$1} END {printf \"%d\", s*1024}'"
        ]
        stdout: StdioCollector {
            id: llamaRamOut
        }
        onExited: code => {
            if (code === 0)
                root.parseLlamaRam(llamaRamOut.text);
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

    // the llama-swap journal, followed from now on. if journalctl stops, it
    // is started again after a few seconds
    Process {
        id: log

        command: ["journalctl", "-u", "llama-swap", "-f", "-n", "0", "--output=cat"]
        running: true
        stdout: SplitParser {
            onRead: line => root.parseLog(line)
        }
    }

    Timer {
        interval: 5000
        running: !log.running
        onTriggered: log.running = true
    }
}
