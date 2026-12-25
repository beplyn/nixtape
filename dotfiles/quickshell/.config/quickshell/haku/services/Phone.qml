pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// KDE Connect phones in reach: charge, signal, and what can be sent. Polled over D-Bus
// every 30 s (and when the battery page opens); their notifications arrive as ours.
Singleton {
    id: root

    // [{ id, name, type, charge, charging, network, strength }]
    property var devices: []
    readonly property var phone: devices[0] ?? null

    function refresh() {
        if (!probe.running) probe.running = true
    }

    function run(id, args) {
        Quickshell.execDetached(["kdeconnect-cli", "-d", id].concat(args))
    }
    function ring(id) { run(id, ["--ring"]) }
    function ping(id) { run(id, ["--ping-msg", "Hello from " + Quickshell.env("HOSTNAME")]) }
    function sendClipboard(id) { run(id, ["--send-clipboard"]) }
    function share(id, path) { run(id, ["--share", path]) }
    // newest screenshot to the phone
    function shareScreenshot(id) {
        Quickshell.execDetached(["sh", "-c", "f=$(ls -t \"$HOME\"/Pictures/Screenshots/*.png 2>/dev/null | head -1) && [ -n \"$f\" ] && kdeconnect-cli -d \"$1\" --share \"$f\"", "sh", id])
    }
    function browse(id) {
        Quickshell.execDetached(["sh", "-c", "p=$(kdeconnect-cli -d \"$1\" --get-mount-point) && kdeconnect-cli -d \"$1\" --mount && xdg-open \"$p\"", "sh", id])
    }

    Process {
        id: probe
        command: ["sh", "-c", `
            get() { busctl --user get-property org.kde.kdeconnect "/modules/kdeconnect/devices/$1$2" "org.kde.kdeconnect.device$3" "$4" 2>/dev/null | cut -d' ' -f2- | tr -d '"'; }
            for id in $(kdeconnect-cli -a --id-only 2>/dev/null); do
                printf '%s\\t%s\\t%s\\t%s\\t%s\\t%s\\t%s\\n' "$id" \\
                    "$(get "$id" "" "" name)" "$(get "$id" "" "" type)" \\
                    "$(get "$id" /battery .battery charge)" "$(get "$id" /battery .battery isCharging)" \\
                    "$(get "$id" /connectivity_report .connectivity_report cellularNetworkType)" \\
                    "$(get "$id" /connectivity_report .connectivity_report cellularNetworkStrength)"
            done`]
        stdout: StdioCollector {
            onStreamFinished: {
                root.devices = text.trim().split("\n").filter(l => l !== "").map(l => {
                    const f = l.split("\t")
                    return {
                        id: f[0], name: f[1] || "Phone", type: f[2] || "phone",
                        charge: f[3] === "" ? -1 : Number(f[3]), charging: f[4] === "true",
                        network: f[5] ?? "", strength: f[6] === "" ? -1 : Number(f[6])
                    }
                })
            }
        }
    }

    // latest message per conversation, newest first:
    // [{ thread, body, address, name, date, sent, read }]
    property var conversations: []
    readonly property int unread: conversations.filter(c => !c.sent && !c.read).length
    // number -> name, from synced contacts (if shared)
    property var contacts: ({})

    function digits(n) {
        return (n ?? "").replace(/[^\d+]/g, "")
    }
    function nameFor(address) {
        const d = digits(address)
        return contacts[d] ?? contacts[d.slice(-9)] ?? address
    }

    function refreshMessages() {
        if (!phone || sms.running) return
        sms.command = ["sh", "-c", `
            o=org.kde.kdeconnect; p="/modules/kdeconnect/devices/$1"; i=org.kde.kdeconnect.device.conversations
            busctl --user call $o "$p" $i requestAllConversationThreads >/dev/null 2>&1
            sleep 2
            busctl --user --json=short call $o "$p" $i activeConversations
            echo
            for f in "$HOME/.local/share/kpeoplevcard/kdeconnect-$1"/*.vcf; do
                [ -f "$f" ] || continue
                n=$(grep -m1 '^FN' "$f" | cut -d: -f2- | tr -d '\r')
                grep '^TEL' "$f" | cut -d: -f2- | tr -d '\r' | while read -r t; do printf 'C\t%s\t%s\n' "$t" "$n"; done
            done`, "sh", phone.id]
        sms.running = true
    }

    // reply in an existing conversation
    function reply(thread, text) {
        if (!phone || text.trim() === "") return
        Quickshell.execDetached(["busctl", "--user", "call", "org.kde.kdeconnect", "/modules/kdeconnect/devices/" + phone.id,
            "org.kde.kdeconnect.device.conversations", "replyToConversation", "xsav", String(thread), text, "0"])
        later.restart()
    }
    // new one, to a number
    function send(number, text) {
        if (!phone || text.trim() === "" || digits(number) === "") return
        run(phone.id, ["--send-sms", text, "--destination", digits(number)])
        later.restart()
    }
    // the sent message shows once the phone has it
    Timer {
        id: later
        interval: 4000
        onTriggered: root.refreshMessages()
    }

    Process {
        id: sms
        stdout: StdioCollector {
            onStreamFinished: {
                const lines = text.split("\n")
                const c = {}
                for (const l of lines.filter(l => l.startsWith("C\t"))) {
                    const f = l.split("\t")
                    const d = root.digits(f[1])
                    if (d !== "") { c[d] = f[2]; c[d.slice(-9)] = f[2] }
                }
                root.contacts = c
                try {
                    const d = JSON.parse(lines[0])
                    // (event, body, addresses, date, type, read, thread, uid, sub, attachments)
                    root.conversations = d.data[0].map(m => m.data).map(m => ({
                        thread: m[6], body: m[1], address: m[2]?.[0]?.[0] ?? "", date: m[3],
                        sent: m[4] === 2, read: m[5] === 1
                    })).map(m => Object.assign(m, { name: root.nameFor(m.address) }))
                        .sort((a, b) => b.date - a.date)
                } catch (e) {}
            }
        }
    }

    Timer {
        interval: 300000
        running: root.phone !== null
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refreshMessages()
    }

    Timer {
        interval: 30000
        running: true
        repeat: true
        triggeredOnStart: true
        onTriggered: root.refresh()
    }

    IpcHandler {
        target: "phone"
        function ring(): void { if (root.phone) root.ring(root.phone.id) }
        function share(path: string): void { if (root.phone) root.share(root.phone.id, path) }
    }
}
