import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Card with a header that expands to reveal details. Keyboard: Space/Enter.
PsCard {
    id: ex
    property string title: ""
    property string subtitle: ""
    property string status: ""
    property string statusLabel: status
    property bool expanded: false
    default property alias details: body.data
    interactive: true
    implicitHeight: col.implicitHeight + padding * 2
    ColumnLayout {
        id: col
        width: parent.width
        spacing: 6
        AbstractButton {
            id: head
            Layout.fillWidth: true
            implicitHeight: headRow.implicitHeight
            focusPolicy: Qt.StrongFocus
            Accessible.role: Accessible.Button
            Accessible.name: ex.title + (ex.expanded ? ", expanded" : ", collapsed")
            onClicked: ex.expanded = !ex.expanded
            contentItem: RowLayout {
                id: headRow
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    PsText { text: ex.title; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    PsText { visible: ex.subtitle.length > 0; text: ex.subtitle; muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; wrapMode: Text.Wrap }
                }
                PsStatusChip { visible: ex.status.length > 0; status: ex.status; label: ex.statusLabel; compact: true }
                PsIcon {
                    icon: "expand_more"; size: 20; color: Ps.subtext
                    rotation: ex.expanded ? 180 : 0
                    Behavior on rotation { NumberAnimation { duration: Ps.durNormal; easing.type: Easing.OutCubic } }
                }
            }
            background: Rectangle { radius: 6; color: "transparent"; border.width: head.visualFocus ? 1 : 0; border.color: Ps.focusBorder }
        }
        ColumnLayout {
            id: body
            Layout.fillWidth: true
            visible: ex.expanded
            spacing: 4
        }
    }
}
