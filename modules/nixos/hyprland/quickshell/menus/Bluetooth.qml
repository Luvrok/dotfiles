import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Bluetooth
import qs

// rofi-bluetooth on one page: the head says on (orange) or off and pulses
// while it scans, the rows are the devices, connected ones orange, and the
// list follows bluez live: the adapter can show up after the menu opens,
// devices come in during a scan. keys act on the device under the cursor
// (enter connects or disconnects, p pairs or forgets, t trusts) or on the
// adapter (o power, s scan, a pairable, v discoverable). pairing goes
// through bluetoothctl, it's the agent for pin codes (scripts/bt-pair)
Menu {
    id: menu

    readonly property BluetoothAdapter adapter: Bluetooth.defaultAdapter
    readonly property bool powered: adapter?.enabled ?? false
    // the rows' devices
    property var devices: []
    // the device an action runs on, the cursor stays on it
    property BluetoothDevice device: null
    // a pin or passkey page for bt-pair
    property bool asking: false
    // a scan the menu started, esc stops it
    property bool scanning: false

    function notify(text, urgency, timeout) {
        Quickshell.execDetached(["notify-send", "Bluetooth", text, "-h", "string:x-dunst-stack-tag:rofi-bluetooth", "-h", "string:x-canonical-private-synchronous:rofi-bluetooth", "-u", urgency ?? "normal", "-t", String(timeout ?? 3000)]);
    }

    function alias(d) {
        return d.name || d.address;
    }

    // the dim column: connected, paired or the mac, and trusted
    function info(d) {
        const state = d.connected ? "connected" : d.paired ? "paired" : d.address;
        return d.trusted ? `${state}  trusted` : state;
    }

    // the device rows, devices and active follow
    function build() {
        // the mac is always there, the name may not be yet after a scan
        devices = powered ? adapter.devices.values.slice() : [];
        active = devices.map((d, i) => d.connected ? i : -1).filter(i => i >= 0);
        lines = Math.max(1, Math.min(devices.length, 10));
        return devices.map(d => {
            const unnamed = !d.name || d.name === d.address || d.name === d.address.replace(/:/g, "-");
            return `${unnamed ? "(без имени)" : d.name}\t${info(d)}`;
        });
    }

    function refresh() {
        asking = false;
        input = false;
        password = false;
        prompt = "";
        const rows = build();
        show(rows, Math.max(0, devices.indexOf(device)));
    }

    // fresh rows on the same page, the cursor stays on its device
    function relist() {
        if (asking || busy !== "")
            return;
        const keep = current >= 0 ? devices[current] : null;
        const rows = build();
        if (JSON.stringify(rows) !== JSON.stringify(menu.rows))
            update(rows, devices.indexOf(keep));
    }

    // the menu pulses while it waits; then gets ok = false on a timeout or
    // a vanished adapter/device, instead of reporting a false success
    function waitFor(cond, then, ms, label) {
        wait(label);
        poll.cond = cond;
        poll.then = then;
        poll.left = Math.max(1, Math.ceil((ms ?? 5000) / poll.interval));
        poll.start();
    }

    function powerOn() {
        if (!adapter)
            return;
        notify("Включаю Bluetooth...");
        adapter.enabled = true;
        waitFor(() => !!adapter && adapter.enabled, ok => {
            notify(ok ? "Bluetooth включён" : "Не удалось включить Bluetooth", ok ? "normal" : "critical");
            refresh();
        }, 5000, "powering on");
    }

    function togglePower() {
        if (!adapter)
            return;
        if (adapter.enabled) {
            notify("Выключаю Bluetooth...");
            adapter.enabled = false;
            waitFor(() => !!adapter && !adapter.enabled, ok => {
                notify(ok ? "Bluetooth выключен" : "Не удалось выключить Bluetooth", ok ? "normal" : "critical");
                refresh();
            }, 5000, "powering off");
        } else if (adapter.state === BluetoothAdapterState.Blocked) {
            notify("Снимаю блокировку rfkill...");
            Quickshell.execDetached(["rfkill", "unblock", "bluetooth"]);
            waitFor(() => false, () => powerOn(), 3000, "unblocking");
        } else
            powerOn();
    }

    // the keys keep working while it scans, devices show up as they come
    function toggleScan() {
        if (!adapter)
            return;
        if (adapter.discovering) {
            adapter.discovering = false;
            scanning = false;
            scanEnd.stop();
            notify("Поиск устройств остановлен");
        } else {
            notify("Поиск устройств... (12 сек)");
            adapter.discovering = true;
            scanning = true;
            scanEnd.restart();
        }
    }

    // pairable or discoverable
    function toggleAdapter(prop, name) {
        if (!adapter)
            return;
        const on = !adapter[prop];
        adapter[prop] = on;
        waitFor(() => !!adapter && adapter[prop] === on, ok => {
            notify(ok ? `${name}: ${on ? "включено" : "выключено"}` : `Не удалось переключить ${name}`, ok ? "normal" : "critical");
            refresh();
        }, 5000, name.toLowerCase());
    }

    // bluez says when it's done: the state leaves connecting or
    // disconnecting. wait briefly for connecting to appear so the old state
    // right after the call is not taken as the result
    function toggleConnection(d) {
        if (!d)
            return;
        device = d;
        const name = alias(d);
        const connect = !d.connected;
        let seen = false;
        const start = Date.now();
        notify(connect ? `Подключаю ${name}...` : `Отключаю ${name}...`);
        if (connect)
            d.connect();
        else
            d.disconnect();
        waitFor(() => {
            if (!d)
                return true;
            if (d.state === BluetoothDeviceState.Connecting || d.state === BluetoothDeviceState.Disconnecting) {
                seen = true;
                return false;
            }
            return seen || Date.now() - start > 500;
        }, () => {
            if (d && d.connected === connect)
                notify(connect ? `${name} подключён` : `${name} отключён`);
            else
                notify(connect ? `Не удалось подключить ${name}` : `Не удалось отключить ${name}`, "critical");
            refresh();
        }, 30000, connect ? "connecting" : "disconnecting");
    }

    function togglePaired(d) {
        if (!d)
            return;
        device = d;
        if (d.paired) {
            d.forget();
            notify("Сопряжение удалено");
            // the device is gone from bluez now
            waitFor(() => false, () => refresh(), 500, "forgetting");
        } else {
            notify("Начинаю сопряжение...");
            wait("pairing");
            pair.exec(["expect", "-f", Quickshell.shellPath("scripts/bt-pair"), d.address]);
        }
    }

    function toggleTrust(d) {
        if (!d)
            return;
        device = d;
        const trust = !d.trusted;
        const name = alias(d);
        d.trusted = trust;
        waitFor(() => !!d && d.trusted === trust, ok => {
            notify(ok ? (trust ? "Устройство добавлено в доверенные" : "Доверие снято") : `Не удалось переключить доверие ${name}`, ok ? "normal" : "critical");
            refresh();
        }, 5000, "trusting");
    }

    // a pin or passkey for bt-pair
    function askCode(kind) {
        asking = true;
        input = true;
        password = true;
        active = [];
        lines = 0;
        prompt = kind === "pin" ? "pin" : "passkey";
        show([]);
    }

    title: "bluetooth"
    icon: "\u{f00af}"
    status: !adapter ? "" : !powered ? "off" : ["on", adapter.pairable ? "pairable" : "", adapter.discoverable ? "visible" : ""].filter(s => s !== "").join(" · ")
    statusAccent: powered
    activity: powered && adapter.discovering ? "scanning" : ""
    empty: !adapter ? "looking for the adapter…" : !powered ? "bluetooth is off" : adapter.discovering ? "looking for devices…" : "no devices, s to scan"
    searchable: powered && !asking
    enterHint: asking ? "send" : "connect"
    actions: powered ? [["s", adapter.discovering ? "stop scan" : "scan"], ["p", "pair"], ["t", "trust"], ["o", "off"], ["a", "pairable"], ["v", "visible"]] : [["o", "turn on"]]
    menuWidth: ch(52)

    keys: e => {
        if (asking || !adapter)
            return false;
        const d = current >= 0 ? devices[current] : null;
        if (key(e, "o"))
            togglePower();
        else if (!powered)
            return false;
        else if (key(e, "s"))
            toggleScan();
        else if (key(e, "a"))
            toggleAdapter("pairable", "Pairable");
        else if (key(e, "v"))
            toggleAdapter("discoverable", "Discoverable");
        else if (key(e, "p") && d)
            togglePaired(d);
        else if (key(e, "t") && d)
            toggleTrust(d);
        else
            return false;
        return true;
    }

    // the scan would run on with no one to stop it
    onCancelled: {
        if (scanning && adapter)
            adapter.discovering = false;
    }

    onAccepted: (index, text) => {
        if (asking) {
            wait("pairing");
            pair.write(text + "\n");
            // hide the typed pin/passkey while pairing waits for the device
            input = false;
            password = false;
            prompt = "";
            takeKeys();
        } else if (index >= 0)
            toggleConnection(devices[index]);
    }

    // the adapter shows up a moment after bluez is first asked
    onAdapterChanged: {
        if (!asking && busy === "")
            refresh();
    }

    Connections {
        target: menu.adapter
        function onEnabledChanged() {
            menu.relist();
        }
        function onDiscoveringChanged() {
            menu.relist();
        }
    }

    // names, connections and new devices
    Timer {
        interval: 1000
        repeat: true
        running: menu.visible
        onTriggered: menu.relist()
    }

    Timer {
        id: scanEnd
        interval: 12000
        onTriggered: {
            if (menu.adapter)
                menu.adapter.discovering = false;
            menu.scanning = false;
            menu.notify("Поиск завершён");
        }
    }

    Timer {
        id: poll

        property var cond
        property var then
        property int left

        interval: 100
        repeat: true
        onTriggered: {
            let ok = false;
            try {
                ok = poll.cond ? !!poll.cond() : false;
            } catch (e) {
                console.warn(`bluetooth wait: ${e}`);
            }
            if (ok || --poll.left <= 0) {
                const fn = poll.then;
                poll.stop();
                poll.cond = null;
                poll.then = null;
                try {
                    if (fn)
                        fn(ok);
                } catch (e) {
                    console.warn(`bluetooth wait: ${e}`);
                    menu.refresh();
                }
            }
        }
    }

    Process {
        id: pair
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => menu.askCode(line)
        }
        onExited: menu.refresh()
    }

    // toggling the menu with its key or opening another one destroys the
    // loader without cancel(): stop our scan with it
    Component.onDestruction: {
        scanEnd.stop();
        poll.stop();
        if (scanning && adapter)
            adapter.discovering = false;
    }

    Component.onCompleted: refresh()
}
