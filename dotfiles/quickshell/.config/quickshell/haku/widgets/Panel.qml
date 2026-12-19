import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// A drawer. Opened, it drops out of the bar's bottom edge, under the module that
// opened it (or where `align` says, from a bind), in the bar's own colour and with
// concave corners where it meets the bar, so the two read as one surface; closed,
// it draws back up into the bar. Outside clicks or Esc close it. F (with nothing
// typing) puts Vimium-style hints on everything clickable in it (Hints).
PanelWindow {
    id: root

    // Key in Panels.current.
    required property string name
    // Where the drawer hangs when a bind (not a bar module) opens it:
    // Qt.AlignLeft, AlignHCenter or AlignRight.
    property int align: Qt.AlignRight
    property int cardWidth: 400
    // take every key while open (menus opened from a bind, with no click first)
    property bool exclusiveKeys: false
    // keys the card gets while open and nothing inside took them
    signal keyPressed(var event)
    // F starts hints and j/k/d/u/gg/G scroll, unless the panel took the key in
    // keyPressed; false turns both off
    property bool hintable: true
    property alias spacing: body.spacing
    default property alias content: body.data

    readonly property bool open: Panels.current === name
    // 0 when closed (drawn up into the bar), 1 when open (the full card)
    property real progress: 0

    // a set height (the dashboard): the body fills it instead of sizing the card
    property int fixedHeight: 0
    readonly property int cardHeight: Math.min(fixedHeight > 0 ? fixedHeight : body.implicitHeight + Theme.pad * 2,
        root.height - Theme.gap * 2 - Theme.barHeight)

    // one animation for both directions: opening springs out, closing settles in
    // target and easing are set here, not bound: a binding would still hold the
    // old target when the restart runs, and the morph would go nowhere
    NumberAnimation {
        id: morph
        target: root
        property: "progress"
        duration: Theme.slow
        easing.overshoot: 0.6
    }
    onOpenChanged: {
        hints.stop()
        morph.to = root.open ? 1 : 0
        morph.easing.type = root.open ? Easing.OutBack : Easing.OutCubic
        morph.restart()
        settle.restart()
    }

    // a finished morph always lands on its end state, so a panel can't be left
    // half open
    Timer {
        id: settle
        interval: Theme.slow + 80
        onTriggered: root.progress = root.open ? 1 : 0
    }

    screen: Panels.screen
    // mapped while open or still settling, so closed panels take no clicks
    visible: root.open || root.progress > 0.02
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // measure from the screen's top edge, not below the bar's reserved space
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.namespace: "haku-" + name
    // over the bar, so the card can grow across it
    WlrLayershell.layer: WlrLayer.Overlay
    // not exclusive, or the bar goes dead while a panel is open
    // on demand: a click gives the card the keys. exclusive (keybind-opened menus):
    // the keys go to it as soon as it opens
    // a peek (hovered open) never takes the keys
    readonly property bool peek: open && Panels.peeking
    WlrLayershell.keyboardFocus: open && !peek
        ? (root.exclusiveKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None

    // open: the screen below the bar takes clicks, to close (the bar keeps its own,
    // so another module opens straight over); closed: none do
    // a peek takes only its own card's clicks
    mask: Region {
        item: root.peek ? card : root.open ? catcher : noClicks
        Region {
            intersection: Intersection.Subtract
            width: root.open && !root.peek ? root.width : 0
            height: Theme.barHeight
        }
    }
    Item {
        id: noClicks
        width: 0
        height: 0
    }
    BackgroundEffect.blurRegion: Region {
        item: root.progress > 0 ? card : null
    }

    MouseArea {
        id: catcher
        anchors.fill: parent
        onClicked: Panels.close()
    }

    // where the drawer's centre goes: under the module, or the align spot; kept
    // clear of the screen edges by the flares' room
    readonly property real centreX: {
        const w = root.cardWidth
        const edge = Theme.radius + Theme.gap
        let c = Panels.anchorX >= 0 ? Panels.anchorX
            : root.align === Qt.AlignLeft ? edge + w / 2
            : root.align === Qt.AlignRight ? root.width - edge - w / 2
            : root.width / 2
        return Math.max(edge + w / 2, Math.min(root.width - edge - w / 2, c))
    }

    // the concave joins to the bar, as big as the drawer is tall so far
    Flare {
        anchors.right: card.left
        anchors.top: card.top
        size: Math.min(Theme.radius, card.height)
        color: Theme.barColor
        mirror: true
        opacity: card.opacity
        visible: card.height > 0.5
    }
    Flare {
        anchors.left: card.right
        anchors.top: card.top
        size: Math.min(Theme.radius, card.height)
        color: Theme.barColor
        opacity: card.opacity
        visible: card.height > 0.5
    }

    Rectangle {
        id: card

        // grows down out of the bar: a little narrower and none tall when closed
        width: root.cardWidth * (0.82 + 0.18 * root.progress)
        height: root.cardHeight * root.progress
        x: Math.round(root.centreX - width / 2)
        y: Theme.barHeight

        topLeftRadius: 0
        topRightRadius: 0
        bottomLeftRadius: Math.min(Theme.radius, height / 2)
        bottomRightRadius: Math.min(Theme.radius, height / 2)
        color: Theme.barColor
        clip: true

        // solid while it moves, fading only the last bit of the way in
        opacity: root.open ? 1 : Math.min(1, root.progress / 0.25)

        focus: root.open
        // hints up: they take every key. Otherwise a panel may take keys first (set
        // event.accepted); if it didn't, F starts hints, j/k/d/u/gg/G scroll and Esc
        // closes. (No Keys.onEscapePressed: Qt runs that before onPressed, so it
        // would beat both the hints and the panel to Esc.)
        Keys.onPressed: event => {
            if (hints.active) {
                hints.key(event)
                return
            }
            root.keyPressed(event)
            if (event.accepted || !root.hintable) {
                if (!event.accepted && event.key === Qt.Key_Escape) {
                    Panels.close()
                    event.accepted = true
                }
                return
            }
            if (event.key === Qt.Key_F && event.modifiers === Qt.NoModifier) hints.start()
            else if (event.key === Qt.Key_Escape) Panels.close()
            else if (!hints.scrollKey(event)) return
            event.accepted = true
        }

        // Keeps clicks on the card from reaching the catcher; tells a peek the
        // pointer is still on it.
        MouseArea {
            anchors.fill: parent
            hoverEnabled: root.peek
            onContainsMouseChanged: if (root.peek) Panels.setPeekOnDrawer(containsMouse)
        }

        ColumnLayout {
            id: body
            // its own height, not the card's: the card takes its size from this
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.pad
            height: root.fixedHeight > 0 ? root.cardHeight - Theme.pad * 2 : implicitHeight
            spacing: Theme.gapMd
            // the contents arrive once the card is mostly open, and leave first
            opacity: Math.max(0, Math.min(1, (root.progress - 0.6) / 0.4))
        }

        Hints {
            id: hints
            anchors.fill: parent
            scope: body
        }
    }
}
