import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.UPower
import Quickshell.Widgets
import qs.network
import qs.services
import qs.widgets

// The dashboard's quick settings: toggle tiles, VPN, Wi-Fi and Bluetooth lists,
// sliders and shortcuts. Shown on its Home tab; the session buttons are in its header.
ColumnLayout {
    id: root

    // the dashboard's open state, from its panel
    property bool open: false
    spacing: Theme.gapMd
    Layout.fillWidth: true


    readonly property var wifi: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
    readonly property var wifiNetwork: wifi?.networks.values.find(n => n.connected) ?? null
    readonly property var wired: Networking.devices.values.find(d => d.type === DeviceType.Wired) ?? null
    // One network tile: "wifi", "ethernet" or "offline". Ethernet only counts while a cable is in.
    readonly property bool cable: wired?.hasLink ?? false
    readonly property bool wiredUp: wired?.connected ?? false
    readonly property string netMode: wiredUp ? "ethernet"
        : (wifi && Networking.wifiEnabled) ? "wifi" : "offline"
    // wifi, then ethernet if a cable is in, then offline, around again
    function nextNetMode() {
        const modes = []
        if (wifi) modes.push("wifi")
        if (cable) modes.push("ethernet")
        modes.push("offline")
        return modes[(modes.indexOf(netMode) + 1) % modes.length]
    }
    function setNetMode(mode) {
        if (mode === "wifi") {
            Networking.wifiEnabled = true
            if (wiredUp) wired.disconnect()
        } else if (mode === "ethernet") {
            Networking.wifiEnabled = false
            wired.network?.connect()
        } else {
            Networking.wifiEnabled = false
            if (wiredUp) wired.disconnect()
        }
    }
    onOpenChanged: btOpen = false
    readonly property var adapter: Bluetooth.defaultAdapter
    readonly property var btDevices: Bluetooth.devices.values.filter(d => d.connected)
    // Connected, then paired, then by name; unnamed beacons dropped.
    readonly property var btList: !adapter ? [] : adapter.devices.values
        .filter(d => d.deviceName !== "" || d.paired)
        .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))
        .slice(0, 8)
    property bool btOpen: false
    property string btError: ""

    // after Pair() connect() refuses; BlueZ's Connect still brings up audio
    function btConnect(d) {
        if (d.connected) Quickshell.execDetached([Theme.bin.bluetoothctl, "connect", d.address])
        else d.connect()
    }

    // Discover only while the list is on screen.
    Binding {
        target: root.adapter
        property: "discovering"
        value: root.open && root.btOpen && (root.adapter?.enabled ?? false)
        when: root.adapter !== null
    }

    readonly property var profiles: [PowerProfile.PowerSaver, PowerProfile.Balanced, PowerProfile.Performance]

    // One label / value line of the VPN details.
    component Info: RowLayout {
        property string label
        property string value
        Layout.fillWidth: true

        Text {
            text: parent.label
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
        Text {
            Layout.fillWidth: true
            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: parent.value || "…"
            color: Theme.foreground
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
    }

    // --- quick toggles: the four used most, two by two, and game mode -------
    GridLayout {
        Layout.fillWidth: true
        columns: 2
        visible: true
        rowSpacing: Theme.gapSm
        columnSpacing: Theme.gapSm

        Tile {
            Layout.fillWidth: true
            visible: root.wifi !== null || root.wired !== null
            readonly property string mode: root.netMode
            icon: mode === "ethernet" ? Icons.ethernet
                : mode === "wifi" ? Icons.wifi
                : Icons.wifiOff
            title: mode === "ethernet" ? "Ethernet" : mode === "wifi" ? "Wi-Fi" : "Offline"
            subtitle: mode === "ethernet" ? (root.wired.linkSpeed > 0 ? root.wired.linkSpeed + " Mb/s" : "Connected")
                : mode === "wifi" ? (root.wifiNetwork?.name ?? "Not connected")
                : "Wi-Fi and cable off"
            active: mode !== "offline"
            onClicked: root.setNetMode(root.nextNetMode())
        }
        Tile {
            Layout.fillWidth: true
            visible: root.adapter !== null
            readonly property bool powered: root.adapter?.enabled ?? false
            icon: powered ? Icons.bluetooth : Icons.bluetoothOff
            title: "Bluetooth"
            subtitle: !powered ? "Off"
                : root.btDevices.length === 0 ? "On"
                : root.btDevices[0].name + (root.btDevices.length > 1 ? " +" + (root.btDevices.length - 1) : "")
            active: powered
            onClicked: BluetoothPower.set(!powered)
        }
        Tile {
            Layout.fillWidth: true
            icon: NightLight.enabled ? Icons.nightLight : Icons.daylight
            title: "Night light"
            subtitle: !NightLight.enabled ? "Off"
                : NightLight.temperature < NightLight.neutral ? NightLight.temperature + " K"
                : "Sunset " + NightLight.sunsetText
            active: NightLight.enabled && NightLight.temperature < NightLight.neutral
            onClicked: NightLight.toggle()
            onScrolled: d => NightLight.nudge(d)
        }
        Tile {
            Layout.fillWidth: true
            icon: Awake.active ? Icons.awake : Icons.idle
            title: "Stay awake"
            subtitle: Awake.active ? "On" : "Off"
            active: Awake.active
            onClicked: Awake.toggle()
        }
        Tile {
            Layout.fillWidth: true
            icon: Icons.performance
            title: "Game mode"
            subtitle: GameMode.active ? "On · no effects, quiet" : "Off"
            active: GameMode.active
            onClicked: GameMode.toggle()
        }
        Tile {
            Layout.fillWidth: true
            icon: Icons.speaker
            title: "Sounds"
            subtitle: !Sounds.enabled ? "Off" : Sounds.quiet ? "On · muted for now" : "On"
            active: Sounds.enabled
            onClicked: Sounds.toggle()
        }
        Tile {
            Layout.fillWidth: true
            Layout.columnSpan: 2
            icon: Icons.replay
            title: "Instant replay"
            subtitle: !Replay.enabled ? "Off"
                : Replay.running ? "Keeping the last minute of " + Replay.monitor + " · Super+Alt+R saves it"
                : "On · starts with a game"
            active: Replay.enabled
            onClicked: Replay.toggle()
        }
    }

    // --- vpn: its switch, and details while wg0 is up -------------------------
    IconButton {
        Layout.fillWidth: true
        visible: true && VPN.available
        icon: Icons.vpn
        label: VPN.active ? "VPN on" : "VPN off"
        filled: VPN.active
        onClicked: VPN.toggle()
    }
    Surface {
        Layout.fillWidth: true
        visible: true && VPN.active
        spacing: Theme.gapXs

        Heading { text: "VPN" }
        Info { label: "Tunnel"; value: VPN.address }
        Info { label: "Public IP"; value: VPN.exit?.ip ?? "" }
        Info {
            label: "Location"
            value: VPN.exit ? [VPN.exit.city, VPN.exit.region, VPN.exit.country].filter(s => s).join(", ") : ""
        }
        Info { label: "Provider"; value: VPN.exit?.org ?? "" }
    }

    // --- wi-fi networks ------------------------------------------------------
    WifiList {
        Layout.fillWidth: true
        open: root.open
    }

    // --- bluetooth devices --------------------------------------------------
    Surface {
        Layout.fillWidth: true
        visible: true && (root.adapter?.enabled ?? false)
        spacing: Theme.gapXs

        Item {
            Layout.fillWidth: true
            implicitHeight: btHeader.implicitHeight

            RowLayout {
                id: btHeader
                anchors.fill: parent

                Heading {
                    Layout.fillWidth: true
                    text: "Bluetooth devices"
                }
                Text {
                    text: root.btOpen ? Icons.chevronUp : Icons.chevronDown
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize
                }
            }

            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    root.btOpen = !root.btOpen
                    root.btError = ""
                }
            }
        }

        Text {
            visible: root.btOpen && root.btList.length === 0
            Layout.topMargin: Theme.gapXs
            text: "Searching…"
            color: Theme.subtext
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }

        Repeater {
            model: ScriptModel {
                values: root.btOpen ? root.btList : []
            }

            Rectangle {
                id: btEntry
                required property var modelData
                readonly property bool busy: modelData.pairing
                    || modelData.state === BluetoothDeviceState.Connecting
                    || modelData.state === BluetoothDeviceState.Disconnecting
                // Set when we paired it, so it connects once pairing lands.
                property bool connectAfterPair: false

                Layout.fillWidth: true
                implicitHeight: 34
                radius: Theme.innerRadius - 2
                color: btRow.containsMouse ? Theme.hover : "transparent"

                Behavior on color {
                    ColorAnimation { duration: Theme.fast }
                }

                Connections {
                    target: btEntry.modelData
                    function onPairedChanged() {
                        if (!btEntry.connectAfterPair || !btEntry.modelData.paired) return
                        btEntry.connectAfterPair = false
                        btEntry.modelData.trusted = true
                        root.btConnect(btEntry.modelData)
                    }
                    function onPairingChanged() {
                        if (!btEntry.modelData.pairing && btEntry.connectAfterPair && !btEntry.modelData.paired) {
                            btEntry.connectAfterPair = false
                            root.btError = btEntry.modelData.name + ": pairing failed"
                        }
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Theme.gapSm
                    anchors.rightMargin: Theme.gapSm
                    spacing: Theme.padSm

                    Text {
                        text: Icons.btDevice(btEntry.modelData.icon)
                        horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            Layout.preferredWidth: Theme.iconBox
                        color: btEntry.modelData.connected ? Theme.activeColor : Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.iconSm
                    }
                    Text {
                        Layout.fillWidth: true
                        text: btEntry.modelData.name
                        elide: Text.ElideRight
                        color: btEntry.modelData.connected ? Theme.activeColor : Theme.foreground
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize
                        font.bold: btEntry.modelData.connected
                    }
                    Text {
                        text: btEntry.busy ? "…"
                            : btEntry.modelData.connected
                                ? (btEntry.modelData.batteryAvailable ? Math.round(btEntry.modelData.battery * 100) + "%  " : "") + Icons.check
                            : btEntry.modelData.paired ? "Paired"
                            : ""
                        color: Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 1
                    }
                }

                // Left: connect / disconnect (pairing new devices first). Right: forget.
                MouseArea {
                    id: btRow
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    cursorShape: Qt.PointingHandCursor
                    onClicked: m => {
                        const d = btEntry.modelData
                        root.btError = ""
                        if (m?.button === Qt.RightButton) {
                            if (d.paired) d.forget()
                            return
                        }
                        if (d.pairing) d.cancelPair()
                        else if (btEntry.busy) return
                        else if (d.connected && !d.paired) {
                            // linked without a bond: no audio, so pair it now
                            btEntry.connectAfterPair = true
                            d.pair()
                        }
                        else if (d.connected) d.disconnect()
                        else if (d.paired) d.connect()
                        else {
                            btEntry.connectAfterPair = true
                            d.pair()
                        }
                    }
                }
            }
        }

        Text {
            visible: root.btError !== ""
            Layout.fillWidth: true
            Layout.topMargin: Theme.gapXs
            text: root.btError
            wrapMode: Text.Wrap
            color: Theme.red
            font.family: Theme.font
            font.pointSize: Theme.popupFontSize - 1
        }
    }

    // --- power profile, on laptops ---------------------------------------------
    IconButton {
        Layout.fillWidth: true
        visible: true && Theme.laptop
        readonly property var profile: PowerProfiles.profile
        icon: profile === PowerProfile.Performance ? Icons.performance
            : profile === PowerProfile.PowerSaver ? Icons.powerSaver
            : Icons.balanced
        label: "Power: " + PowerProfile.toString(profile)
        filled: profile !== PowerProfile.Balanced
        onClicked: PowerProfiles.profile = root.profiles[(root.profiles.indexOf(profile) + 1) % root.profiles.length]
    }

    // --- sliders -------------------------------------------------------------
    Surface {
        Layout.fillWidth: true
        visible: true
        spacing: Theme.padXs

        Heading { text: "Sound" }

        // where the sound goes: one chip per output, the current one lit
        Flow {
            Layout.fillWidth: true
            visible: Audio.outputs.length > 1
            spacing: Theme.gapXs
            Repeater {
                model: Audio.outputs
                Rectangle {
                    id: out
                    required property var modelData
                    readonly property bool on: Audio.sink === modelData
                    width: Math.min(outText.implicitWidth + Theme.padMd * 2, 220)
                    height: 28
                    radius: height / 2
                    color: on ? Theme.alpha(Theme.accent, 0.22) : outArea.containsMouse ? Theme.hover : Theme.track
                    border.width: on ? Theme.borderWidth : 0
                    border.color: Theme.accent
                    Text {
                        id: outText
                        anchors.centerIn: parent
                        width: Math.min(implicitWidth, 220 - Theme.padMd * 2)
                        elide: Text.ElideRight
                        text: Audio.outputName(out.modelData)
                        color: out.on ? Theme.foreground : Theme.subtext
                        font.family: Theme.font
                        font.pointSize: Theme.popupFontSize - 2
                    }
                    MouseArea {
                        id: outArea
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Audio.setOutput(out.modelData)
                    }
                }
            }
        }

        Slider {
            Layout.fillWidth: true
            icon: Audio.muted ? Icons.muted : Icons.level(Icons.volume, Audio.percent)
            value: Audio.volume
            dimmed: Audio.muted
            onMoved: v => Audio.setVolume(v)
            onIconClicked: Audio.toggleMute()
        }
        Slider {
            Layout.fillWidth: true
            visible: Audio.source !== null
            icon: Audio.micMuted ? Icons.micOff : Icons.mic
            value: Audio.micVolume
            dimmed: Audio.micMuted
            onMoved: v => Audio.setMicVolume(v)
            onIconClicked: Audio.toggleMicMute()
        }

        // --- per app ------------------------------------------------------------
        Heading {
            visible: Audio.streams.length > 0
            Layout.topMargin: Theme.gapXs
            text: "Apps"
        }
        Repeater {
            model: Audio.streams
            RowLayout {
                id: app
                required property var modelData
                readonly property bool muted: modelData.audio?.muted ?? false
                Layout.fillWidth: true
                spacing: Theme.gapSm
                IconImage {
                    implicitSize: 20
                    source: Audio.appIcon(app.modelData)
                    opacity: app.muted ? 0.4 : 1
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 0
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Theme.gapXs
                        Text {
                            Layout.fillWidth: true
                            text: Audio.appName(app.modelData) + (Audio.appDetail(app.modelData) ? "  ·  " + Audio.appDetail(app.modelData) : "")
                            elide: Text.ElideRight
                            color: Theme.subtext
                            font.family: Theme.font
                            font.pointSize: Theme.popupFontSize - 2
                        }
                        // where this app plays; a click sends it to the next output
                        Rectangle {
                            id: route
                            visible: Audio.outputs.length > 1
                            readonly property var out: Audio.streamOutput(app.modelData)
                            readonly property bool own: out !== null && out !== Audio.sink
                            implicitWidth: Math.min(routeText.implicitWidth + Theme.padSm * 2, 150)
                            implicitHeight: 18
                            radius: height / 2
                            color: routeArea.containsMouse ? Theme.hover : own ? Theme.alpha(Theme.accent, 0.18) : Theme.track
                            Text {
                                id: routeText
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, 150 - Theme.padSm * 2)
                                elide: Text.ElideRight
                                text: Icons.speaker + " " + Audio.outputName(route.out ?? Audio.sink)
                                color: route.own ? Theme.foreground : Theme.subtext
                                font.family: Theme.font
                                font.pointSize: Theme.popupFontSize - 3
                            }
                            MouseArea {
                                id: routeArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: Audio.cycleStream(app.modelData)
                            }
                        }
                    }
                    Slider {
                        Layout.fillWidth: true
                        icon: app.muted ? Icons.muted : Icons.level(Icons.volume, Math.round((app.modelData.audio?.volume ?? 0) * 100))
                        value: app.modelData.audio?.volume ?? 0
                        dimmed: app.muted
                        onMoved: v => {
                            app.modelData.audio.muted = false
                            app.modelData.audio.volume = Math.max(0, Math.min(1, v))
                        }
                        onIconClicked: app.modelData.audio.muted = !app.muted
                    }
                }
            }
        }

        Heading {
            visible: Brightness.available
            Layout.topMargin: Theme.gapXs
            text: "Display"
        }

        Slider {
            Layout.fillWidth: true
            visible: Brightness.available
            icon: Icons.level(Icons.backlight, Brightness.percent)
            value: Brightness.percent / 100
            onMoved: v => Brightness.set(v * 100)
        }
    }

    // --- shortcuts -----------------------------------------------------------
    RowLayout {
        Layout.fillWidth: true
        visible: true
        spacing: Theme.gapSm

        IconButton {
            icon: Icons.record
            tint: Theme.red
            filled: Recorder.recording
            onClicked: {
                Panels.close()
                Recorder.toggle()
            }
        }
        IconButton {
            Layout.fillWidth: true
            icon: Icons.mixer
            label: "Mixer"
            onClicked: {
                Panels.close()
                Session.mixer()
            }
        }
    }
}
