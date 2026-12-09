import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Clickable tile summarising one tool: icon, name, one-line status, chip.
AbstractButton {
    id: card
    property string iconName: "shield"
    property string title: ""
    property string subtitle: ""
    property string status: "unknown"
    property string statusLabel: status
    property bool installed: true
    // Narrow tiles put the status chip under the title so the title is not cut.
    readonly property bool stacked: width > 0 && width < 300
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    implicitWidth: 220
    implicitHeight: stacked && installed ? 96 : 76
    Accessible.role: Accessible.Button
    Accessible.name: title + ", " + statusLabel + (subtitle ? ", " + subtitle : "")
    opacity: installed ? 1 : 0.55
    background: Rectangle {
        radius: Ps.radiusCard
        color: card.down ? Ps.pressFill : card.hovered ? Qt.alpha(Ps.ink, 0.08) : Ps.rowFill
        border.width: 1
        border.color: card.visualFocus ? Ps.focusBorder : Ps.rowBorder
        Behavior on color { ColorAnimation { duration: Ps.durFast } }
    }
    contentItem: RowLayout {
        spacing: 12
        Rectangle {
            Layout.preferredWidth: 40
            Layout.preferredHeight: 40
            radius: 12
            color: Qt.alpha(Ps.statusColor(card.status), 0.14)
            border.color: Qt.alpha(Ps.statusColor(card.status), 0.3)
            PsIcon { anchors.centerIn: parent; icon: card.iconName; size: 22; color: Qt.colorEqual(Ps.statusColor(card.status), Ps.subtext) ? Ps.primary : Ps.statusColor(card.status) }
        }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            PsText { text: card.title; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
            PsText { text: card.installed ? card.subtitle : "Not installed"; muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; elide: Text.ElideRight }
            PsStatusChip { status: card.status; label: card.statusLabel; compact: true; visible: card.installed && card.stacked; Layout.topMargin: 2 }
        }
        PsStatusChip { status: card.status; label: card.statusLabel; compact: true; visible: card.installed && !card.stacked }
    }
}
