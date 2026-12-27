pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Who answers name lookups. The choice is laid over the live connection
// (`nmcli device modify`): no password, no saved profile touched, nothing to
// undo later. NOCTRA puts it back whenever that network connects again.
Singleton {
    id: root
    readonly property var presets: [
        { id: "auto",       text: Lang.t("Automático"),  note: Lang.t("El de tu red"), v4: [], v6: [] },
        { id: "cloudflare", text: "Cloudflare",  note: "1.1.1.1",        v4: ["1.1.1.1", "1.0.0.1"], v6: ["2606:4700:4700::1111", "2606:4700:4700::1001"] },
        { id: "google",     text: "Google",      note: "8.8.8.8",        v4: ["8.8.8.8", "8.8.4.4"], v6: ["2001:4860:4860::8888", "2001:4860:4860::8844"] },
        { id: "quad9",      text: "Quad9",       note: Lang.t("9.9.9.9, bloquea sitios maliciosos"), v4: ["9.9.9.9", "149.112.112.112"], v6: ["2620:fe::fe", "2620:fe::9"] },
        { id: "adguard",    text: "AdGuard",     note: Lang.t("94.140.14.14, bloquea anuncios"), v4: ["94.140.14.14", "94.140.15.15"], v6: ["2a10:50c0::ad1:ff", "2a10:50c0::ad2:ff"] },
        { id: "opendns",    text: "OpenDNS",     note: "208.67.222.222", v4: ["208.67.222.222", "208.67.220.220"], v6: ["2620:119:35::35", "2620:119:53::53"] }
    ]
    property string uuid: ""
    property string name: ""
    property string device: ""
    property bool has6: true              // the profile uses IPv6
    property var using: []                // servers answering right now
    property bool busy: false
    property string failure: ""
    readonly property bool ready: uuid !== ""
    // What was chosen for this network, or for all of them.
    readonly property var choice: Config.network.dns[uuid] ?? Config.network.dns["*"] ?? { id: "auto" }
    readonly property bool everywhere: Config.network.dns["*"] !== undefined

    function serversOf(c) { const p = presets.find(x => x.id === c.id); return p ? { v4: p.v4, v6: p.v6 } : { v4: c.v4 ?? [], v6: c.v6 ?? [] } }
    // Splits typed text into addresses; null when something is not one.
    function parse(text) {
        const r = { v4: [], v6: [] }
        for (const a of String(text).split(/[\s,;]+/).filter(x => x)) {
            if (/^(\d{1,3}\.){3}\d{1,3}$/.test(a) && a.split(".").every(n => +n < 256)) r.v4.push(a)
            else if (a.includes(":") && /^[0-9a-f:]+$/i.test(a) && (a.match(/::/g) ?? []).length <= 1 && a.split(":").length <= 8 && a.split(":").every(h => h.length <= 4)) r.v6.push(a)
            else return null
        }
        return r.v4.length + r.v6.length ? r : null
    }
    function choose(c) {
        const all = Object.assign({}, Config.network.dns), k = everywhere ? "*" : uuid
        if (!k) return
        if (c.id === "auto" && k !== "*") delete all[k]; else all[k] = c
        Config.network.dns = all
        apply()
    }
    function setEverywhere(on) {
        const c = choice
        Config.network.dns = on ? { "*": c } : c.id === "auto" || !uuid ? {} : { [uuid]: c }
        apply()
    }
    function apply() {
        if (!device) return
        const s = serversOf(choice)
        failure = ""
        busy = true
        // With no servers of our own, the saved profile rules again.
        put.command = s.v4.length + s.v6.length === 0 ? ["nmcli", "device", "reapply", device]
            : ["nmcli", "device", "modify", device, "ipv4.dns", s.v4.join(","), "ipv4.ignore-auto-dns", "yes",
               ...(has6 ? ["ipv6.dns", s.v6.join(","), "ipv6.ignore-auto-dns", "yes"] : [])]
        put.running = true
    }
    Process {
        id: put
        environment: ({ LC_ALL: "C.UTF-8" })
        stderr: StdioCollector { id: complaint }
        onExited: code => {
            root.busy = false
            if (code) root.failure = complaint.text.replace(/^Error:\s*/, "").trim() || Lang.t("NetworkManager no aceptó el cambio")
            again.restart()
        }
    }
    function refresh() { if (Net.available && !look.running) look.running = true }
    Process {
        id: look
        environment: ({ LC_ALL: "C.UTF-8" })
        command: ["sh", "-c", `l=$(nmcli -t -f UUID,TYPE,DEVICE,NAME connection show --active | grep -E '^[^:]*:802-(3-ethernet|11-wireless):' | head -n1)
[ -n "$l" ] || exit 0
u=\${l%%:*}; r=\${l#*:*:}; d=\${r%%:*}
printf '%s\\n%s\\n%s\\n' "$u" "$d" "\${r#*:}"
nmcli -e no -g ipv6.method connection show "$u"
nmcli -e no -g IP4.DNS,IP6.DNS device show "$d"`]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = text.split("\n"), fresh = l[0] !== root.uuid || l[1] !== root.device
                root.uuid = l[0] ?? ""; root.device = l[1] ?? ""; root.name = (l[2] ?? "").replace(/\\:/g, ":")
                root.has6 = !["ignore", "disabled"].includes(l[3])
                root.using = l.slice(4).join("|").split("|").map(x => x.trim()).filter(x => x)
                // a network that just came up speaks with its own servers until told otherwise
                const s = root.serversOf(root.choice)
                if (fresh && root.uuid && s.v4.length + s.v6.length && ![...s.v4, ...s.v6].some(a => root.using.includes(a))) root.apply()
            }
        }
    }
    readonly property string link: (Net.wired?.name ?? "") + "|" + (Net.active?.name ?? "")
    onLinkChanged: { uuid = ""; again.restart() }
    Component.onCompleted: again.restart()
    Timer { id: again; interval: 900; onTriggered: root.refresh() }
}
