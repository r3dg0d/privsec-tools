import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Floating panel window: always on top (overlay layer, also over fullscreen
// windows), dragged by its header, and back where it was left next time.
//
// The window covers the screen but only the plate takes input, so clicks
// anywhere else reach the windows below. Moving the plate inside a fixed
// window follows the pointer exactly; moving the window itself would lag.
PanelWindow {
    id: win
    required property string widgetId
    property int panelWidth: 512
    property int panelHeight: 720
    default property alias content: plate.data
    signal dismissed()

    readonly property int edge: 8
    readonly property point home: Qt.point(width - plate.width - 18, 47)
    property var saved: null          // { x, y } or null for the default place

    anchors { top: true; bottom: true; left: true; right: true }
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:" + widgetId
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    BackgroundEffect.blurRegion: Ps.blur ? plateRegion : null
    mask: Region { item: plate }
    Region { id: plateRegion; item: plate; radius: Ps.radiusPlate }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; onActivated: win.dismissed() }

    function place() {
        if (width < 100 || height < 100 || drag.active) return
        const p = saved ?? home
        // always fully on screen, also after a resolution change
        plate.x = Math.max(edge, Math.min(p.x, width - plate.width - edge))
        plate.y = Math.max(edge, Math.min(p.y, height - plate.height - edge))
    }
    function store(p) {
        saved = p
        file.setText(p ? JSON.stringify(p) + "\n" : "{}\n")
    }
    onWidthChanged: place()
    onHeightChanged: place()

    FileView {
        id: file
        readonly property string state: Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"
        path: state + "/privsec/panels/" + win.widgetId + ".json"
        blockLoading: true
        printErrors: false            // no file until the panel was moved once
        onLoaded: {
            try {
                const p = JSON.parse(text())
                if (Number.isFinite(p.x) && Number.isFinite(p.y)) win.saved = { x: p.x, y: p.y }
            } catch (e) { }
            win.place()
        }
    }
    Component.onCompleted: place()

    PsPlate {
        id: plate
        width: Math.min(win.panelWidth, win.width - 34)
        height: Math.min(win.panelHeight, win.height - 100)

        // Behind the content: header buttons keep working, the rest of the
        // header drags the panel. Double-click puts it back.
        Item {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 72
            HoverHandler { cursorShape: drag.active ? Qt.ClosedHandCursor : Qt.OpenHandCursor }
            DragHandler {
                id: drag
                target: plate
                grabPermissions: PointerHandler.TakeOverForbidden
                xAxis.minimum: win.edge
                xAxis.maximum: win.width - plate.width - win.edge
                yAxis.minimum: win.edge
                yAxis.maximum: win.height - plate.height - win.edge
                onActiveChanged: if (!active) win.store({ x: Math.round(plate.x), y: Math.round(plate.y) })
            }
            TapHandler { onDoubleTapped: { win.store(null); win.place() } }
        }
    }
}
