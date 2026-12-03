import QtQuick
import QtQuick.Layouts

// Panel header: icon tile, title, subtitle, trailing actions, close button.
RowLayout {
    id: h
    property string iconName: "shield"
    property string title: ""
    property string subtitle: ""
    property bool closable: true
    default property alias actions: tail.data
    signal closeRequested()
    spacing: Ps.gap
    Rectangle {
        Layout.preferredWidth: 42
        Layout.preferredHeight: 42
        radius: 13
        color: Qt.alpha(Ps.primary, 0.15)
        border.color: Qt.alpha(Ps.primary, 0.31)
        PsIcon { anchors.centerIn: parent; icon: h.iconName; size: 23; color: Ps.primary }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        PsText { text: h.title; font.weight: Font.DemiBold; font.pixelSize: Ps.textTitle; Layout.fillWidth: true; Accessible.role: Accessible.Heading }
        PsText { visible: h.subtitle.length > 0; text: h.subtitle; muted: true; Layout.fillWidth: true }
    }
    RowLayout { id: tail; spacing: 6 }
    PsIconButton { visible: h.closable; iconName: "close"; label: "Close " + h.title; onClicked: h.closeRequested() }
}
