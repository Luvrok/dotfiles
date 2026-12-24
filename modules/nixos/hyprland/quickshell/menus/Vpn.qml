import QtQuick
import Quickshell
import Quickshell.Io
import qs

// the vpn country: one line per profile, enter switches the exit. the full
// xray configs are sops secrets, the selected name lives in
// /var/lib/xray/profile and the systemd instance (hosts/barnard/xray.nix)
Menu {
    id: menu

    readonly property var profiles: [
        {
            id: "kessel",
            name: "kessel",
            country: "usa"
        },
        {
            id: "finland",
            name: "finland",
            country: "finland"
        },
        {
            id: "finland-hysteria",
            name: "finland-hysteria",
            country: "finland hy2"
        }
    ]
    property string activeProfile: ""

    function profileRows() {
        return profiles.map(p => `${p.name}\t${p.country}`);
    }

    function refresh() {
        reader.exec(["cat", "/var/lib/xray/profile"]);
    }

    function notify(text) {
        Quickshell.execDetached(["notify-send", "-a", "VPN", "VPN", text]);
    }

    function pick(id) {
        if (id === activeProfile)
            return;
        wait("switching");
        switcher.profile = id;
        switcher.exec(["systemctl", "start", `xray-profile@${id}.service`]);
    }

    title: "vpn"
    icon: "\u{f0582}"
    status: activeProfile !== "" ? (profiles.find(p => p.id === activeProfile)?.country ?? activeProfile) : "reading"
    statusAccent: true
    lines: profiles.length
    menuWidth: ch(50)
    hints: [["j/k", "move"], ["enter", "switch"], ...upHint, ["esc", "close"]]
    empty: "no vpn profiles"

    Component.onCompleted: {
        show(profileRows());
        refresh();
    }

    onAccepted: index => {
        const p = profiles[index];
        if (p)
            pick(p.id);
    }

    Process {
        id: reader
        stdout: StdioCollector {
            onStreamFinished: {
                const id = text.trim();
                menu.activeProfile = menu.profiles.some(p => p.id === id) ? id : "kessel";
                menu.active = [menu.profiles.findIndex(p => p.id === menu.activeProfile)];
            }
        }
    }

    Process {
        id: switcher
        property string profile
        onExited: code => {
            if (code !== 0) {
                menu.busy = "";
                menu.notify(`Не удалось переключить VPN на ${menu.profiles.find(p => p.id === switcher.profile)?.name ?? switcher.profile}`);
                return;
            }
            const at = menu.profiles.findIndex(p => p.id === switcher.profile);
            menu.show(menu.profileRows(), Math.max(0, at));
            menu.refresh();
        }
    }
}
