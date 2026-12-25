pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Services.UPower

// UPower battery, plus a per-minute charge history kept across reboots
Singleton {
    id: root

    // null without a laptop battery
    readonly property var device: UPower.devices.values.find(d => d.isLaptopBattery) ?? null
    readonly property bool present: device !== null

    // gadgets with their own charge (Bluetooth, KDE Connect phones):
    // [{ kind: "bt" | "phone", name, icon, charge 0..100, charging, detail, id }], lowest first
    readonly property var gadgets: Bluetooth.devices.values
        .filter(d => d.connected && d.batteryAvailable)
        .map(d => ({ kind: "bt", name: d.name, icon: Icons.btDevice(d.icon), charge: Math.round(d.battery * 100), charging: false, detail: "Bluetooth", id: d.address }))
        .concat(Phone.devices.filter(p => p.charge >= 0).map(p => ({
            kind: "phone", name: p.name, icon: Icons.btDevice(p.type), charge: p.charge, charging: p.charging,
            detail: [p.network, p.strength >= 0 ? "signal " + p.strength + "/4" : ""].filter(s => s).join(" · ") || "KDE Connect",
            id: p.id
        })))
        .sort((a, b) => a.charge - b.charge)
    readonly property int percent: Math.round((device?.percentage ?? 0) * 100)
    readonly property int state: device?.state ?? UPowerDeviceState.Unknown
    readonly property bool charging: state === UPowerDeviceState.Charging || state === UPowerDeviceState.PendingCharge
    readonly property bool full: state === UPowerDeviceState.FullyCharged
    // wear: full vs design capacity, 0..100
    readonly property bool healthSupported: (device?.healthPercentage ?? 0) > 0
    readonly property int health: Math.round(device?.healthPercentage ?? 0)
    readonly property real rate: Math.abs(device?.changeRate ?? 0)
    readonly property real energy: device?.energy ?? 0
    readonly property real capacity: device?.energyCapacity ?? 0

    readonly property string status: full ? "Fully charged"
        : charging ? (device?.timeToFull > 0 ? "Full in " + duration(device.timeToFull) : "Charging")
        : device?.timeToEmpty > 0 ? duration(device.timeToEmpty) + " left"
        : "On battery"

    function duration(seconds) {
        const m = Math.round(seconds / 60)
        const h = Math.floor(m / 60)
        return h > 0 ? h + " h " + (m % 60) + " min" : m + " min"
    }

    readonly property int hours: 6
    // one point per bucket, its latest sample
    readonly property int bucketSeconds: 120
    readonly property int bucketCount: hours * 3600 / bucketSeconds

    // [[unix seconds, percent, charging]], oldest first
    property var samples: []
    property bool loaded: false

    // percent per bucket, oldest first; null while off or the shell wasn't running
    readonly property var history: {
        const now = clock.now
        const out = new Array(bucketCount).fill(null)
        for (const [t, v] of samples) {
            const i = bucketCount - 1 - Math.floor((now - t) / bucketSeconds)
            if (i >= 0 && i < bucketCount) out[i] = v
        }
        return out
    }

    function sample() {
        if (!present || !loaded || !(device?.ready ?? false)) return
        const now = Math.floor(Date.now() / 1000)
        const cutoff = now - hours * 3600
        const kept = samples.filter(s => s[0] >= cutoff)
        // a reading within half a minute replaces the last
        if (kept.length && now - kept[kept.length - 1][0] < 30) kept.pop()
        kept.push([now, percent, charging])
        samples = kept
        clock.now = now
        store.setText(JSON.stringify({ samples: kept }))
    }

    QtObject {
        id: clock
        property int now: Math.floor(Date.now() / 1000)
    }

    Timer {
        interval: 60000
        running: root.present && root.loaded
        repeat: true
        triggeredOnStart: true
        onTriggered: root.sample()
    }
    // and at once on level or charger changes
    onPercentChanged: sample()
    onChargingChanged: sample()

    FileView {
        id: store
        path: Quickshell.statePath("battery-history.json")
        atomicWrites: true
        printErrors: false
        onLoaded: {
            try {
                root.samples = JSON.parse(text()).samples ?? []
            } catch (e) {
                root.samples = []
            }
            root.loaded = true
        }
        onLoadFailed: root.loaded = true
    }
}
