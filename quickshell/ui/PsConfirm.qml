import QtQuick
import QtQuick.Layouts

// Inline confirmation step for destructive or disruptive actions. Shows
// exactly what will happen; nothing runs until the user presses confirm.
// With `requireTyping`, the user must type `typedWord` first.
Rectangle {
    id: c
    property string title: "Confirm"
    property var details: []          // string lines describing the effect
    property string confirmText: "Confirm"
    property string cancelText: "Cancel"
    property bool destructive: true
    property bool requireTyping: false
    property string typedWord: "delete"
    readonly property bool armed: !requireTyping || typed.text.trim() === typedWord
    signal confirmed()
    signal cancelled()
    visible: false
    function open() { typed.text = ""; visible = true; (requireTyping ? typed : cancelBtn).forceActiveFocus() }
    function close() { visible = false }
    implicitHeight: col.implicitHeight + 24
    radius: Ps.radiusCard
    color: Qt.alpha(destructive ? Ps.error : Ps.primary, 0.12)
    border.width: 1
    border.color: Qt.alpha(destructive ? Ps.error : Ps.primary, 0.4)
    Accessible.role: Accessible.Dialog
    Accessible.name: title
    Keys.onEscapePressed: { c.close(); c.cancelled() }
    ColumnLayout {
        id: col
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: 12
        spacing: 8
        RowLayout {
            spacing: 8
            PsIcon { icon: c.destructive ? "warning" : "help"; size: 20; color: c.destructive ? Ps.error : Ps.primary }
            PsText { text: c.title; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
        }
        Repeater {
            model: c.details
            delegate: PsText { required property var modelData; text: "• " + modelData; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        PsSearchField {
            id: typed
            visible: c.requireTyping
            Layout.fillWidth: true
            leftPadding: 12
            placeholderText: "Type \"" + c.typedWord + "\" to confirm"
            background: Rectangle { radius: Ps.radiusControl; color: Ps.idleFill; border.color: typed.activeFocus ? Ps.focusBorder : Ps.accentBorder }
            onAccepted: if (c.armed) { c.close(); c.confirmed() }
        }
        RowLayout {
            Layout.fillWidth: true
            Item { Layout.fillWidth: true }
            PsButton { id: cancelBtn; text: c.cancelText; onClicked: { c.close(); c.cancelled() } }
            PsButton {
                text: c.confirmText
                kind: c.destructive ? "danger" : "primary"
                enabled: c.armed
                onClicked: { c.close(); c.confirmed() }
            }
        }
    }
}
