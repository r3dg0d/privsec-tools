import QtQuick
import QtQuick.Layouts

// Centered placeholder for "nothing here yet" with an optional action.
ColumnLayout {
    id: empty
    property string iconName: "inbox"
    property string title: "Nothing here yet"
    property string text: ""
    property string actionText: ""
    signal action()
    spacing: 8
    PsIcon { icon: empty.iconName; size: 40; color: Qt.alpha(Ps.ink, 0.35); Layout.alignment: Qt.AlignHCenter }
    PsText { text: empty.title; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
    PsText { visible: empty.text.length > 0; text: empty.text; muted: true; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true; Layout.maximumWidth: 340; Layout.alignment: Qt.AlignHCenter }
    PsButton { visible: empty.actionText.length > 0; text: empty.actionText; onClicked: empty.action(); Layout.alignment: Qt.AlignHCenter; Layout.topMargin: 4 }
}
