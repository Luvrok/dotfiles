pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// what the switches menu turns on and off, and the bar shows while it's
// on: vpn (xray-kessel/xray-finland/xray-finland-hysteria,
// hosts/barnard/xray.nix), zapret,
// dnscrypt-proxy, rutracker-proxy. a check says if it's on, on and off do
// it. the vpn profile is picked in the vpn menu (menus/Vpn.qml), the toggle
// uses the selected one. xray has a polkit rule, so plain systemctl, the
// other system units go through scripts/units and sudo asks in the askpass
// menu. a new switch is a line in `list`: restart is what the menu's r key
// runs on the selected one
Singleton {
    id: root

    readonly property string units: Quickshell.shellPath("scripts/units")
    readonly property var list: [
        {
            key: "v",
            id: "vpn",
            name: "vpn",
            icon: "\u{f0582}",
            check: "systemctl is-active -q xray-kessel || systemctl is-active -q xray-finland || systemctl is-active -q xray-finland-hysteria",
            on: "systemctl start xray-$(cat /var/lib/xray/profile 2>/dev/null || echo kessel)",
            // two calls: systemctl denies EnqueueUnitJobMany to a plain user
            off: "systemctl stop xray-kessel; systemctl stop xray-finland; systemctl stop xray-finland-hysteria",
            restart: "systemctl restart xray-$(cat /var/lib/xray/profile 2>/dev/null || echo kessel)"
        },
        {
            key: "z",
            id: "zapret",
            name: "zapret",
            icon: "\u{f0499}",
            check: "systemctl is-active -q zapret-discord-youtube",
            on: `bash ${units} do system start zapret-discord-youtube`,
            off: `bash ${units} do system stop zapret-discord-youtube`,
            restart: `bash ${units} do system restart zapret-discord-youtube`
        },
        {
            key: "d",
            id: "dns",
            name: "dnscrypt",
            icon: "\u{f048b}",
            check: "systemctl is-active -q dnscrypt-proxy",
            on: `bash ${units} do system start dnscrypt-proxy`,
            off: `bash ${units} do system stop dnscrypt-proxy`,
            restart: `bash ${units} do system restart dnscrypt-proxy`
        },
        {
            key: "t",
            id: "rutracker",
            name: "rutracker",
            icon: "\u{f019}",
            check: "systemctl is-active -q rutracker-proxy",
            on: `bash ${units} do system start rutracker-proxy`,
            off: `bash ${units} do system stop rutracker-proxy`,
            restart: `bash ${units} do system restart rutracker-proxy`
        }
    ]
    // id: true or false, from the last check
    property var states: ({})
    // ids being switched
    property var pending: ({})
    // checks every 2 s while something looks, every 10 s for the bar
    property bool watched: false

    function isOn(id) {
        return states[id] === true;
    }

    function mode(id) {
        return pending[id] ? "busy" : isOn(id) ? "on" : "off";
    }

    function toggle(t) {
        if (pending[t.id])
            return;
        pending = Object.assign({}, pending, {
            [t.id]: true
        });
        const p = switcher.createObject(root, {
            sid: t.id
        });
        p.exec(["sh", "-c", isOn(t.id) ? t.off : t.on]);
    }

    function reload(t) {
        if (pending[t.id] || !t.restart)
            return;
        pending = Object.assign({}, pending, {
            [t.id]: true
        });
        const p = switcher.createObject(root, {
            sid: t.id
        });
        p.exec(["sh", "-c", t.restart]);
    }

    function refresh() {
        // one line per switch, 1 or 0
        checker.exec(["sh", "-c", list.map(t => `{ ${t.check}; } >/dev/null 2>&1 && echo 1 || echo 0`).join("; ")]);
    }

    Component {
        id: switcher
        Process {
            property string sid
            onExited: {
                root.pending = Object.assign({}, root.pending, {
                    [sid]: false
                });
                root.refresh();
                destroy();
            }
        }
    }

    Process {
        id: checker
        stdout: StdioCollector {
            onStreamFinished: {
                const bits = text.trim().split("\n");
                const next = {};
                root.list.forEach((t, i) => next[t.id] = bits[i] === "1");
                root.states = next;
            }
        }
    }

    Timer {
        interval: root.watched ? 2000 : 10000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }
}
