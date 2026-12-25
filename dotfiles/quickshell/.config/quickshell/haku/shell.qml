//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import qs.ai
import qs.bar
import qs.clipboard
import qs.dashboard
import qs.devices
import qs.hotkeys
import qs.launcher
import qs.lock
import qs.notifications
import qs.polkit
import qs.closer
import qs.layouts
import qs.overview
import qs.power
import qs.recorder
import qs.services
import qs.sharepicker
import qs.shot
import qs.tray
import qs.screensaver
import qs.wallpapers

// haku: the bar with its island, drawers hanging from it, and the lock screen. Drawers
// open from a bar module, a bind, the launcher or an event.
ShellRoot {
    // singletons load on first use; these only answer IPC (binds), so touch them here
    // or their targets don't exist
    readonly property var ipcOnly: [Tools, WallSwitch, Restore, Games, Replay, BluetoothPower]

    // `theme` renders through stow links, which the file watcher doesn't follow
    IpcHandler {
        target: "shell"
        function reload(): void { Quickshell.reload(false) }
    }

    Bar {}
    Lock {}
    ShotOverlay {}
    PolkitDialog {}
    Askpass {}
    CloseConfirm {}
    LayoutSwitcher {}
    TrayMenu {}
    DevicesMenu {}
    AiPanel {}
    Dashboard {}
    Center {}
    RecordMenu {}
    PowerMenu {}
    Hotkeys {}
    ClipboardMenu {}
    LauncherMenu {}
    SharePickerMenu {}
    Overview {}
    WallpaperMenu {}
    WallParallax {}
    WallTransition {}
    Screensaver {}
}
