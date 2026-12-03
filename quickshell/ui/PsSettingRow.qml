import QtQuick
import QtQuick.Layouts

// Label + description on the left, a control on the right.
RowLayout {
    property alias title: t.text
    property alias description: d.text
    default property alias control: slot.data
    spacing: Ps.gap
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 2
        PsText { id: t; font.weight: Font.Medium; Layout.fillWidth: true }
        PsText { id: d; visible: text.length > 0; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap; Layout.fillWidth: true }
    }
    Item {
        id: slot
        Layout.preferredWidth: childrenRect.width
        Layout.preferredHeight: childrenRect.height
    }
}
