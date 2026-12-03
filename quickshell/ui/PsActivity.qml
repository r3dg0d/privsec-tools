import QtQuick

// Indeterminate progress sweep (from nixos-update-glass GlassActivity).
Item {
    id: activity
    implicitHeight: 6
    implicitWidth: 120
    Accessible.role: Accessible.ProgressBar
    Accessible.name: "Operation in progress"
    Rectangle {
        id: track
        anchors.fill: parent
        radius: height / 2
        clip: true
        color: Qt.alpha(Ps.primary, 0.14)
        Item {
            id: sweep
            width: Math.max(24, track.width * 0.34)
            height: track.height
            x: -width
            Rectangle {
                anchors.fill: parent
                radius: height / 2
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0; color: Qt.alpha(Ps.primary, 0) }
                    GradientStop { position: 0.38; color: Qt.alpha(Ps.primary, 0.44) }
                    GradientStop { position: 0.65; color: Ps.primary }
                    GradientStop { position: 1; color: Qt.alpha(Ps.primary, 0) }
                }
            }
        }
        SequentialAnimation {
            running: activity.visible && track.width > 0
            loops: Animation.Infinite
            PropertyAction { target: sweep; property: "x"; value: -sweep.width }
            NumberAnimation { target: sweep; property: "x"; to: track.width; duration: Ps.durSweep; easing.type: Easing.InOutSine }
            PauseAnimation { duration: 130 }
        }
    }
}
