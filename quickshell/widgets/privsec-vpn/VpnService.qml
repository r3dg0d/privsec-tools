import QtQuick
import Quickshell
import Quickshell.Io
import qs.modules.common
import qs.services
import "ui"

// Lives while the widget is installed: binds the theme, exposes IPC, and
// loads the panel only while it is shown.
Scope {
    id: svc
    readonly property string folder: String(Qt.resolvedUrl("."))
    readonly property bool installed: CustomWidgets.widgets.some(w => w.id === "privsec-vpn" && String(w.qmlPath).startsWith(svc.folder))
    onInstalledChanged: if (!installed) VpnState.shown = false
    Component.onCompleted: Ps.bindAppearance(Appearance)

    LazyLoader {
        active: VpnState.shown
        component: VpnPanel {}
    }

    IpcHandler {
        target: "privsecVpn"
        enabled: svc.installed
        function open(): void { VpnState.open() }
        function close(): void { VpnState.shown = false }
        function toggle(): void { if (VpnState.shown) VpnState.shown = false; else VpnState.open() }
        function refresh(): void { VpnState.refresh() }
        function status(): string { return JSON.stringify({ state: VpnState.state, tunnel: VpnState.tunnel, recoveryPending: VpnState.recoveryPending }) }
    }
}
