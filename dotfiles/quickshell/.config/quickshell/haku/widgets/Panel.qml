import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.services

// A drawer: drops out of the bar under the module that opened it (or at `align`),
// in the bar's colour with concave corners so both read as one surface. Outside
// clicks or Esc close it; F puts Vimium-style hints on its clickables (Hints).
PanelWindow {
    id: root

    // key in Panels.current
    required property string name
    // where it hangs when a bind opens it: Qt.AlignLeft, AlignHCenter or AlignRight
    property int align: Qt.AlignRight
    property int cardWidth: 400
    // take every key while open (bind-opened menus, no click first)
    property bool exclusiveKeys: false
    // keys the card gets that nothing inside took
    signal keyPressed(var event)
    // F hints and j/k/d/u/gg/G scroll unless keyPressed took the key; false disables
    property bool hintable: true
    property alias spacing: body.spacing
    default property alias content: body.data

    readonly property bool open: Panels.current === name
    // 0 closed, 1 open
    property real progress: 0

    // fixed height (dashboard): the body fills it
    property int fixedHeight: 0
    readonly property int cardHeight: Math.min(fixedHeight > 0 ? fixedHeight : body.implicitHeight + Theme.pad * 2,
        root.height - Theme.gap * 2 - Theme.barHeight)

    // one animation both ways; target and easing set here, not bound, or the restart
    // would still see the old target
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

    // a finished morph lands on its end state, never half open
    Timer {
        id: settle
        interval: Theme.slow + 80
        onTriggered: root.progress = root.open ? 1 : 0
    }

    screen: Panels.screen
    // mapped while open or settling, so closed panels take no clicks
    visible: root.open || root.progress > 0.02
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    // from the screen top, not below the bar's reserved space
    exclusionMode: ExclusionMode.Ignore
    exclusiveZone: 0
    color: "transparent"

    WlrLayershell.namespace: "haku-" + name
    // over the bar, so the card can grow across it
    WlrLayershell.layer: WlrLayer.Overlay
    // not exclusive, or the bar goes dead while open
    // on demand: a click gives keys; exclusive (bind-opened): keys at once
    // peeks never take keys
    readonly property bool peek: open && Panels.peeking
    WlrLayershell.keyboardFocus: open && !peek
        ? (root.exclusiveKeys ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.OnDemand)
        : WlrKeyboardFocus.None

    // open: the screen below takes clicks to close (the bar keeps its own); closed: none
    // a peek takes only its card's clicks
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

    // drawer centre under the module or the align spot, clear of the edges
    readonly property real centreX: {
        const w = root.cardWidth
        const edge = Theme.radius + Theme.gap
        let c = Panels.anchorX >= 0 ? Panels.anchorX
            : root.align === Qt.AlignLeft ? edge + w / 2
            : root.align === Qt.AlignRight ? root.width - edge - w / 2
            : root.width / 2
        return Math.max(edge + w / 2, Math.min(root.width - edge - w / 2, c))
    }

    // concave joins, as big as the drawer is tall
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

        // grows out of the bar: narrower and zero height when closed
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

        // solid while moving, fading only at the end
        opacity: root.open ? 1 : Math.min(1, root.progress / 0.25)

        focus: root.open
        // hints take every key. Else the panel may accept first; then F hints, j/k/d/u/gg/G
        // scroll, Esc closes. (Not Keys.onEscapePressed: it runs before onPressed.)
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

        // keeps card clicks from the catcher; tells a peek it's still hovered
        MouseArea {
            anchors.fill: parent
            hoverEnabled: root.peek
            onContainsMouseChanged: if (root.peek) Panels.setPeekOnDrawer(containsMouse)
        }

        ColumnLayout {
            id: body
            // its own height: the card sizes from this
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Theme.pad
            height: root.fixedHeight > 0 ? root.cardHeight - Theme.pad * 2 : implicitHeight
            spacing: Theme.gapMd
            // contents arrive once mostly open, leave first
            opacity: Math.max(0, Math.min(1, (root.progress - 0.6) / 0.4))
        }

        Hints {
            id: hints
            anchors.fill: parent
            scope: body
        }
    }
}
