import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.modules.common
import "ui"

// Layer-shell host for VpnView, placed like the NixOS updater panel.
PanelWindow {
    anchors { top: true; right: true }
    margins { top: 47; right: 18 }
    implicitWidth: Math.min(512, (screen?.width ?? 560) - 34)
    implicitHeight: Math.min(720, (screen?.height ?? 820) - 100)
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "quickshell:privsec-vpn"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    BackgroundEffect.blurRegion: Appearance.compositorBlurActive ? glassRegion : null

    Region { id: glassRegion; item: plate }
    Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; onActivated: VpnState.shown = false }

    PsPlate {
        id: plate
        anchors.fill: parent
        VpnView { anchors.fill: parent; onCloseRequested: VpnState.shown = false }
    }
}
