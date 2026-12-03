import QtQuick

// Determinate progress (0..1). Falls back to the indeterminate sweep when
// `value` is negative (unknown total).
Item {
    id: bar
    property real value: 0
    property string label: ""
    property color tone: Ps.primary
    implicitHeight: 6
    implicitWidth: 120
    Accessible.role: Accessible.ProgressBar
    Accessible.name: label || "Progress"
    Accessible.description: value >= 0 ? Math.round(value * 100) + "%" : "unknown"
    Rectangle {
        visible: bar.value >= 0
        anchors.fill: parent
        radius: height / 2
        color: Qt.alpha(bar.tone, 0.14)
        Rectangle {
            height: parent.height
            radius: height / 2
            width: Math.max(height, parent.width * Math.min(1, bar.value))
            color: bar.tone
            Behavior on width { NumberAnimation { duration: Ps.durNormal; easing.type: Easing.OutCubic } }
        }
    }
    PsActivity { visible: bar.value < 0; anchors.fill: parent }
}
