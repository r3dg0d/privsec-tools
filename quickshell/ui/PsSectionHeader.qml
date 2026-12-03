import QtQuick
import QtQuick.Layouts

// Section title with optional trailing content (counts, actions).
RowLayout {
    property alias text: title.text
    property string iconName: ""
    default property alias trailing: tail.data
    spacing: 8
    PsIcon { visible: parent.iconName.length > 0; icon: parent.iconName; size: 18; color: Ps.subtext }
    PsText {
        id: title
        font.pixelSize: Ps.textSmall
        font.weight: Font.DemiBold
        font.capitalization: Font.AllUppercase
        font.letterSpacing: 0.8
        color: Ps.subtext
        Layout.fillWidth: true
        Accessible.role: Accessible.Heading
    }
    RowLayout { id: tail; spacing: 6 }
}
