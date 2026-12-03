import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Compact pill: tunnel state at a glance; opens the panel.
Button {
    id: root
    property string iiSlot: ""
    property string irisSlot: ""
    property var targetScreen
    implicitWidth: Math.max(150, row.implicitWidth + 28)
    implicitHeight: 38
    hoverEnabled: true
    Accessible.name: "Mullvad VPN: " + VpnState.state
    onClicked: VpnState.open()
    background: Rectangle {
        radius: height / 2
        color: Qt.alpha(Ps.ink, root.hovered ? 0.12 : 0.06)
        border.width: 1
        border.color: Qt.alpha(Ps.primary, root.visualFocus ? 0.8 : 0.25)
    }
    contentItem: RowLayout {
        id: row
        spacing: 8
        PsIcon { icon: VpnState.connected ? "vpn_lock" : "vpn_key_off"; size: 18; color: Ps.statusColor(VpnState.connected ? "ok" : VpnState.state === "disconnected" ? "attention" : VpnState.state) }
        PsText {
            text: VpnState.connected ? (VpnState.tunnel?.city ?? "Connected") : VpnState.state === "disconnected" ? "VPN off" : "VPN " + VpnState.state
            font.weight: Font.Medium
        }
    }
}
