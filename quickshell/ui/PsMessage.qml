import QtQuick
import QtQuick.Layouts

// Inline banner for errors, warnings, unavailable states and info, with an
// optional action (e.g. Retry). `kind`: "info" | "warning" | "error" | "success" | "unavailable".
Rectangle {
    id: msg
    property string kind: "info"
    property string title: ""
    property string text: ""
    property string actionText: ""
    signal action()
    readonly property color tone: kind === "error" ? Ps.error : kind === "warning" ? Ps.warning
        : kind === "success" ? Ps.success : kind === "unavailable" ? Ps.subtext : Ps.primary
    readonly property string glyph: kind === "error" ? "error" : kind === "warning" ? "warning"
        : kind === "success" ? "check_circle" : kind === "unavailable" ? "help" : "info"
    implicitHeight: body.implicitHeight + 20
    radius: Ps.radiusCard
    color: Qt.alpha(tone, 0.12)
    border.width: 1
    border.color: Qt.alpha(tone, 0.32)
    Accessible.role: Accessible.AlertMessage
    Accessible.name: title + " " + text
    RowLayout {
        id: body
        anchors.fill: parent
        anchors.margins: 10
        spacing: 10
        PsIcon { icon: msg.glyph; size: 20; color: msg.tone; Layout.alignment: Qt.AlignTop }
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2
            PsText { visible: msg.title.length > 0; text: msg.title; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
            PsText { visible: msg.text.length > 0; text: msg.text; muted: true; wrapMode: Text.Wrap; Layout.fillWidth: true }
        }
        PsButton { visible: msg.actionText.length > 0; text: msg.actionText; onClicked: msg.action(); Layout.alignment: Qt.AlignVCenter }
    }
}
