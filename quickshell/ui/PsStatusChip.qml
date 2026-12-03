import QtQuick
import QtQuick.Layouts

// Small status indicator: coloured dot + label. `status` uses the suite's
// status keywords (see Ps.statusColor). A running state pulses gently.
Rectangle {
    id: chip
    property string status: "unknown"
    property string label: status
    property bool compact: false
    readonly property color tone: Ps.statusColor(status)
    readonly property bool running: ["running", "checking", "busy", "connecting"].indexOf(status) >= 0
    implicitHeight: compact ? 20 : 24
    implicitWidth: row.implicitWidth + (compact ? 12 : 16)
    radius: height / 2
    color: Qt.alpha(tone, 0.14)
    border.width: 1
    border.color: Qt.alpha(tone, 0.35)
    Accessible.role: Accessible.StaticText
    Accessible.name: "Status: " + label
    RowLayout {
        id: row
        anchors.centerIn: parent
        spacing: 6
        Rectangle {
            id: dot
            Layout.preferredWidth: 7
            Layout.preferredHeight: 7
            radius: 3.5
            color: chip.tone
            SequentialAnimation on opacity {
                running: chip.running && chip.visible
                loops: Animation.Infinite
                NumberAnimation { to: 0.35; duration: 700; easing.type: Easing.InOutSine }
                NumberAnimation { to: 1; duration: 700; easing.type: Easing.InOutSine }
                onRunningChanged: if (!running) dot.opacity = 1
            }
        }
        PsText {
            text: chip.label
            font.pixelSize: Ps.textSmall
            font.weight: Font.Medium
            color: chip.tone
        }
    }
}
