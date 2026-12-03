import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Search box with icon and clear button. Emits `queryChanged` debounced.
TextField {
    id: field
    property int debounceMs: 150
    property string query: ""
    placeholderText: "Search"
    placeholderTextColor: Ps.subtext
    color: Ps.ink
    selectionColor: Qt.alpha(Ps.primary, 0.4)
    font.family: Ps.fontMain
    font.pixelSize: Ps.textBody
    implicitHeight: Ps.controlHeight
    leftPadding: 36
    rightPadding: text.length ? 34 : 12
    Accessible.role: Accessible.EditableText
    Accessible.name: placeholderText
    onTextChanged: debounce.restart()
    Keys.onEscapePressed: event => {
        if (text.length) { text = ""; event.accepted = true } else event.accepted = false
    }
    Timer { id: debounce; interval: field.debounceMs; onTriggered: field.query = field.text.trim() }
    background: Rectangle {
        radius: Ps.radiusControl
        color: Ps.idleFill
        border.width: 1
        border.color: field.activeFocus ? Ps.focusBorder : Ps.accentBorder
        PsIcon { icon: "search"; size: 18; color: Ps.subtext; anchors.left: parent.left; anchors.leftMargin: 11; anchors.verticalCenter: parent.verticalCenter }
        PsIconButton {
            visible: field.text.length > 0
            iconName: "close"; label: "Clear search"
            width: 26; height: 26
            anchors.right: parent.right; anchors.rightMargin: 5; anchors.verticalCenter: parent.verticalCenter
            onClicked: { field.text = ""; field.forceActiveFocus() }
        }
    }
}
