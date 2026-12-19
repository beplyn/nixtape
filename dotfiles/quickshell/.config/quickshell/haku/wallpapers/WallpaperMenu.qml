import QtQuick
import Qt.labs.folderlistmodel
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.services

// Mod+W: wallpaper carousel of slanted strips, the picked one wide. h/l, arrows, Tab or wheel cycle, Enter or
// click sets, R random, Esc closes. / searches Wallhaven (SFW, 16:9, at least
// 1920×1080): its results take over the carousel, and Enter downloads one into
// the repo's wallpapers/, recolours it like the rest (theme) and sets it; Esc
// goes back to your own. S keeps the picked one's original, uncoloured, in
// ~/Pictures/wallpapers.
PanelWindow {
    id: root

    readonly property bool open: Panels.current === "wallpapers"
    readonly property string thumbs: Theme.wallpaperThumbs

    // the one showing, so the carousel opens on it
    property string current: ""

    // Wallhaven results instead of the folder: [{ id, full, thumb, res }]
    property bool web: false
    property var results: []
    property string query: ""
    property int page: 1
    property int lastPage: 1
    property string status: ""
    readonly property int count: web ? results.length : folder.count

    function fileAt(i) {
        return i >= 0 && i < folder.count ? folder.get(i, "fileName") : ""
    }
    function thumbAt(i) {
        if (web) return results[i]?.thumb ?? ""
        const f = fileAt(i)
        return f === "" ? "" : "file://" + root.thumbs + "/" + f
    }
    function fullAt(i) {
        if (web) return results[i]?.full ?? ""
        const f = fileAt(i)
        return f === "" ? "" : "file://" + Theme.wallpapers + "/" + f
    }

    function search(q) {
        root.query = q.trim()
        searchField.text = root.query
        root.page = 1
        root.results = []
        root.web = true
        view.currentIndex = 0
        root.fetch()
    }
    function fetch() {
        if (fetcher.running) return
        root.status = "searching…"
        const p = "categories=110&purity=100&atleast=1920x1080&ratios=16x9&page=" + root.page
            + (root.query === "" ? "&sorting=toplist&topRange=1M" : "&sorting=relevance&q=" + encodeURIComponent(root.query))
        fetcher.command = ["curl", "-fsS", "--max-time", "15", "https://wallhaven.cc/api/v1/search?" + p]
        fetcher.running = true
    }
    function leaveWeb() {
        root.web = false
        root.status = ""
        root.land()
    }

    function label(file) {
        const stem = file.replace(/\.[^.]*$/, "")
        return stem === "stylix" ? "palette" : stem.replace(/^wallhaven-/, "")
    }

    function step(by) {
        if (root.count === 0) return
        view.currentIndex = (view.currentIndex + by + root.count) % root.count
        if (!fetcher.running && !download.running && !keeper.running) root.status = ""
        // near the end of the results: the next page
        if (web && view.currentIndex >= root.count - 4 && root.page < root.lastPage && !fetcher.running) {
            root.page++
            root.fetch()
        }
    }

    function apply() {
        if (web) {
            const r = results[view.currentIndex]
            if (!r || download.running) return
            root.status = "downloading " + r.res + "…"
            download.command = ["sh", "-c", `
                set -e
                f="/etc/nixos/wallpapers/wallhaven-$1.jpg"
                if [ ! -e "$f" ]; then
                    curl -fsSL --max-time 120 "$2" -o "$f.part"
                    case "$2" in *.jpg|*.jpeg) mv "$f.part" "$f" ;; *) magick "$f.part" "$f" && rm "$f.part" ;; esac
                fi
                theme --no-reload >/dev/null 2>&1 || true
                [ -e "$HOME/.cache/wallpapers/wallhaven-$1.jpg" ]`, "sh", r.id, r.full]
            download.running = true
            return
        }
        const file = fileAt(view.currentIndex)
        if (file === "") return
        WallSwitch.change(Theme.wallpapers + "/" + file)
        current = file
        Panels.close()
    }

    // the original, as Wallhaven or the repo has it, into ~/Pictures/wallpapers
    function keep() {
        if (keeper.running) return
        if (web) {
            const r = results[view.currentIndex]
            if (!r) return
            keeper.command = ["sh", "-c", `
                set -e
                d="$HOME/Pictures/wallpapers"; mkdir -p "$d"
                f="$d/wallhaven-$1.\${2##*.}"
                if [ ! -e "$f" ]; then
                    curl -fsSL --max-time 120 "$2" -o "$f.part"
                    mv "$f.part" "$f"
                fi`, "sh", r.id, r.full]
        } else {
            const file = fileAt(view.currentIndex)
            if (file === "") return
            keeper.command = ["sh", "-c", `
                set -e
                d="$HOME/Pictures/wallpapers"; mkdir -p "$d"
                [ -e "$d/$1" ] || cp "/etc/nixos/wallpapers/$1" "$d/"`, "sh", file]
        }
        root.status = "saving…"
        keeper.running = true
    }

    function land() {
        const i = Array.from({ length: folder.count }, (_, i) => i).find(i => fileAt(i) === current)
        view.currentIndex = i ?? 0
        preview.show(fullAt(view.currentIndex))
    }

    onOpenChanged: {
        if (!open) {
            web = false
            status = ""
            return
        }
        // seen before the answer comes back; land() moves on from there
        land()
        which.running = true
    }

    FolderListModel {
        id: folder
        folder: "file://" + root.thumbs
        nameFilters: ["*.jpg"]
        showDirs: false
        sortField: FolderListModel.Name
        onCountChanged: if (root.open && !root.web) root.land()
    }

    // qs -c haku ipc call wallpapers search "misty forest": the picker, on Wallhaven
    IpcHandler {
        target: "wallpapers"
        function search(words: string): void {
            Panels.open("wallpapers")
            root.search(words)
        }
    }

    Process {
        id: fetcher
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const j = JSON.parse(text)
                    root.lastPage = j.meta?.last_page ?? 1
                    root.results = root.results.concat((j.data ?? []).map(d => ({
                        id: d.id, full: d.path, thumb: d.thumbs?.large ?? d.thumbs?.original, res: d.resolution })))
                    root.status = root.results.length === 0 ? "nothing found" : ""
                    if (root.page === 1) settle.restart()
                } catch (e) {
                    root.status = "Wallhaven didn't answer"
                }
            }
        }
        onExited: code => { if (code !== 0) root.status = "Wallhaven didn't answer" }
    }

    Process {
        id: download
        onExited: code => {
            if (code === 0) {
                root.current = "wallhaven-" + root.results[view.currentIndex]?.id + ".jpg"
                WallSwitch.change(Theme.wallpapers + "/" + root.current)
                root.status = ""
                Panels.close()
            } else {
                root.status = "download failed"
            }
        }
    }

    Process {
        id: keeper
        onExited: code => root.status = code === 0 ? "saved to ~/Pictures/wallpapers" : "couldn't save it"
    }

    Process {
        id: which
        command: [Theme.bin.wallpaper, "current"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.current = text.trim().split("/").pop()
                if (root.open && !root.web) root.land()
            }
        }
    }

    screen: Panels.screen
    visible: open || backdrop.opacity > 0
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusiveZone: -1
    color: "transparent"

    WlrLayershell.namespace: "haku-wallpapers"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    mask: Region {
        item: root.open ? backdrop : null
    }

    Item {
        id: backdrop
        anchors.fill: parent
        opacity: root.open ? 1 : 0

        Behavior on opacity {
            NumberAnimation { duration: Theme.fast; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
        }

        focus: root.open
        Keys.onPressed: e => {
            const k = e.key
            if (k === Qt.Key_Slash) {
                searchField.text = root.query
                searchField.forceActiveFocus()
            }
            else if (k === Qt.Key_Escape) {
                if (root.web) root.leaveWeb()
                else Panels.close()
            }
            else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.apply()
            else if (k === Qt.Key_H || k === Qt.Key_Left || k === Qt.Key_K || k === Qt.Key_Up || k === Qt.Key_Backtab) root.step(-1)
            else if (k === Qt.Key_L || k === Qt.Key_Right || k === Qt.Key_J || k === Qt.Key_Down || k === Qt.Key_Tab) root.step(1)
            else if (k === Qt.Key_S) root.keep()
            else if (k === Qt.Key_R && !root.web && folder.count > 1)
                root.step(1 + Math.floor(Math.random() * (folder.count - 1)))
            else return
            e.accepted = true
        }

        // the picked one in full
        Item {
            id: preview
            anchors.fill: parent

            property Image shown: null
            property Image pending: null

            function show(src) {
                if (src === "") return
                const next = shown === a ? b : a
                if (shown && shown.source.toString() === src) return
                pending = next
                if (next.source.toString() === src && next.status === Image.Ready) shown = next
                else next.source = src
            }

            // the thumbnail, at once, under the full picture while it decodes
            Image {
                id: base
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                sourceSize: Qt.size(640, 360)
                source: root.count > 0 ? root.thumbAt(view.currentIndex) : ""
            }

            // a burst of steps loads only where it stops
            Timer {
                id: settle
                interval: 90
                onTriggered: preview.show(root.fullAt(view.currentIndex))
            }

            Image {
                id: a
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(root.width, root.height)
                opacity: preview.shown === a ? 1 : 0
                scale: preview.shown === a ? 1 : 1.03
                onStatusChanged: if (status === Image.Ready && preview.pending === a) preview.shown = a
                Behavior on opacity {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
                Behavior on scale {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
            }

            Image {
                id: b
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
                sourceSize: Qt.size(root.width, root.height)
                opacity: preview.shown === b ? 1 : 0
                scale: preview.shown === b ? 1 : 1.03
                onStatusChanged: if (status === Image.Ready && preview.pending === b) preview.shown = b
                Behavior on opacity {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
                Behavior on scale {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
            }
        }

        // darker towards the carousel, so it reads over any picture
        Rectangle {
            anchors.fill: parent
            gradient: Gradient {
                GradientStop { position: 0.0; color: Theme.alpha(Theme.background, 0.15) }
                GradientStop { position: 0.55; color: Theme.alpha(Theme.background, 0.35) }
                GradientStop { position: 1.0; color: Theme.alpha(Theme.background, 0.85) }
            }
        }

        MouseArea {
            anchors.fill: parent
            onClicked: Panels.close()
        }

        // the Wallhaven search, on / (Enter searches, empty for the month's top list)
        Rectangle {
            id: searchBox
            readonly property bool shown: searchField.activeFocus || root.web
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.top: parent.top
            anchors.topMargin: root.height * 0.08
            width: 520
            height: 46
            radius: height / 2
            color: Theme.alpha(Theme.barColor, 0.9)
            border.width: Theme.borderWidth
            border.color: searchField.activeFocus ? Theme.accent : Theme.cardBorder
            opacity: shown ? 1 : 0
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation { duration: Theme.fast }
            }

            Text {
                id: searchIcon
                anchors.left: parent.left
                anchors.leftMargin: Theme.padMd
                anchors.verticalCenter: parent.verticalCenter
                text: "wallhaven"
                color: Theme.accent
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize - 1
                font.bold: true
            }
            TextInput {
                id: searchField
                anchors.left: searchIcon.right
                anchors.right: parent.right
                anchors.leftMargin: Theme.gapMd
                anchors.rightMargin: Theme.padMd
                anchors.verticalCenter: parent.verticalCenter
                color: Theme.foreground
                selectionColor: Theme.alpha(Theme.accent, 0.4)
                font.family: Theme.font
                font.pointSize: Theme.popupFontSize
                clip: true
                onAccepted: {
                    root.search(text)
                    backdrop.forceActiveFocus()
                }
                Keys.onEscapePressed: backdrop.forceActiveFocus()

                Text {
                    anchors.fill: parent
                    verticalAlignment: Text.AlignVCenter
                    visible: searchField.text === ""
                    text: "search, or Enter for this month's top"
                    color: Theme.muted
                    font: searchField.font
                }
            }
        }

        WheelHandler {
            target: null
            onWheel: e => root.step(e.angleDelta.y < 0 || e.angleDelta.x < 0 ? 1 : -1)
        }

        Item {
            id: strip

            // slanted strips, packed side by side: the picked one opens into a wide
            // card, the rest stay thin slices of their pictures, fading to the edges
            readonly property real cardHeight: Math.min(root.height * 0.36, 520)
            readonly property real wideWidth: Math.min(cardHeight * 16 / 9, root.width * 0.38)
            readonly property real sliceWidth: Math.max(wideWidth * 0.15, 90)
            readonly property real gap: Theme.gapSm * 2
            // how far the top leans right of the bottom, per pixel of height
            readonly property real lean: 0.2
            readonly property real slant: lean * cardHeight
            // slices that fit on each side
            readonly property int side: Math.ceil((root.width / 2 - wideWidth / 2) / (sliceWidth + gap)) + 1

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.height * 0.08
            height: cardHeight + info.height + Theme.gap * 4

            // rises in after the backdrop
            opacity: root.open ? 1 : 0
            transform: Translate {
                y: root.open ? 0 : Theme.gapXxl
                Behavior on y {
                    NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                }
            }
            Behavior on opacity {
                NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
            }

            // each strip sits in its slot round the current index and animates
            // there, widening or narrowing on the way, so moving never snaps
            Item {
                id: view

                property int currentIndex: 0

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.top: parent.top
                height: strip.cardHeight + Theme.gap * 2

                onCurrentIndexChanged: if (root.open) settle.restart()

                // signed distance from the current index, wrapped round the list
                function rel(i) {
                    const n = root.count
                    if (n === 0) return 0
                    let d = ((i - currentIndex) % n + n) % n
                    if (d > n / 2) d -= n
                    return d
                }

                Repeater {
                    model: root.count

                    delegate: Item {
                        id: card

                        required property int index
                        readonly property string fileName: root.web ? "wallhaven-" + (root.results[index]?.id ?? "") + ".jpg" : root.fileAt(index)
                        readonly property int rel: view.rel(index)
                        readonly property int absRel: Math.abs(rel)
                        readonly property bool middle: rel === 0
                        readonly property bool showing: fileName === root.current
                        readonly property real centre: view.width / 2

                        width: middle ? strip.wideWidth : strip.sliceWidth
                        height: strip.cardHeight
                        y: (view.height - height) / 2 - (hover.hovered && !middle ? Theme.gapSm : 0)
                        x: rel === 0 ? centre - strip.wideWidth / 2
                         : rel > 0 ? centre + strip.wideWidth / 2 + strip.gap + (rel - 1) * (strip.sliceWidth + strip.gap)
                         : centre - strip.wideWidth / 2 - absRel * (strip.sliceWidth + strip.gap)
                        opacity: absRel === 0 ? 1 : Math.max(0, 1 - absRel / (strip.side + 1))
                        z: 100 - absRel
                        // past the edges: out of sight, so a wrap round the list never shows
                        visible: absRel <= strip.side

                        Behavior on x {
                            NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                        }
                        Behavior on width {
                            NumberAnimation { duration: Theme.slow; easing.type: Easing.BezierSpline; easing.bezierCurve: Theme.easing }
                        }
                        Behavior on y {
                            NumberAnimation { duration: Theme.fast; easing.type: Easing.OutCubic }
                        }
                        Behavior on opacity {
                            NumberAnimation { duration: Theme.slow }
                        }

                        // the lean: x moves with height, the middle line stays put
                        transform: Matrix4x4 {
                            matrix: Qt.matrix4x4(1, -strip.lean, 0, strip.lean * card.height / 2,
                                                 0, 1, 0, 0,
                                                 0, 0, 1, 0,
                                                 0, 0, 0, 1)
                        }

                        // a parallelogram window onto an upright picture
                        Item {
                            anchors.fill: parent
                            clip: true

                            Rectangle {
                                anchors.fill: parent
                                color: Theme.well
                            }

                            Image {
                                // leaned back the other way, and wide enough to fill the corners
                                x: -strip.slant / 2
                                width: parent.width + strip.slant
                                height: parent.height
                                source: root.thumbAt(card.index)
                                fillMode: Image.PreserveAspectCrop
                                asynchronous: true
                                sourceSize: Qt.size(640, 360)
                                transform: Matrix4x4 {
                                    matrix: Qt.matrix4x4(1, strip.lean, 0, -strip.lean * card.height / 2,
                                                         0, 1, 0, 0,
                                                         0, 0, 1, 0,
                                                         0, 0, 0, 1)
                                }
                            }

                            // the others a shade darker, less on hover
                            Rectangle {
                                anchors.fill: parent
                                color: Theme.background
                                opacity: card.middle ? 0 : hover.hovered ? 0.1 : 0.35
                                Behavior on opacity {
                                    NumberAnimation { duration: Theme.fast }
                                }
                            }
                        }

                        Rectangle {
                            anchors.fill: parent
                            color: "transparent"
                            border.width: card.middle ? Theme.borderWidthStrong : Theme.borderWidth
                            border.color: card.middle ? Theme.activeColor : Theme.alpha(Theme.foreground, 0.12)
                            Behavior on border.color {
                                ColorAnimation { duration: Theme.fast }
                            }
                        }

                        // the one on screen now: a bar along the top edge
                        Rectangle {
                            visible: card.showing
                            anchors.top: parent.top
                            anchors.left: parent.left
                            anchors.right: parent.right
                            height: Theme.borderWidthStrong * 2
                            color: Theme.accent
                        }

                        HoverHandler {
                            id: hover
                        }

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (card.middle) root.apply()
                                else view.currentIndex = card.index
                            }
                        }
                    }
                }
            }

            Column {
                id: info
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.top: view.bottom
                anchors.topMargin: Theme.gap
                spacing: Theme.gapXs

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: root.status !== "" ? root.status
                        : root.web ? "wallhaven · " + (root.results[view.currentIndex]?.res ?? "")
                        : folder.count === 0 ? "no wallpapers in " + Theme.wallpapers
                        : root.label(root.fileAt(view.currentIndex))
                    color: Theme.foreground
                    font.family: Theme.font
                    font.pointSize: Theme.popupFontSize + 2
                    font.bold: true
                    style: Text.Outline
                    styleColor: Theme.alpha(Theme.background, 0.5)
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    visible: root.count > 0
                    text: root.web
                        ? (view.currentIndex + 1) + " / " + root.count + "    ←→ pick · enter download and set (recoloured) · s save original · / search · esc back"
                        : (view.currentIndex + 1) + " / " + folder.count + "    ←→ pick · enter set · s save original · r random · / wallhaven · esc"
                    color: Theme.subtext
                    font.family: Theme.font
                    font.pointSize: Theme.fontSize
                }
            }
        }
    }
}
