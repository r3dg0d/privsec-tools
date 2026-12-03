import QtQuick
import QtQuick.Controls

// Horizontal slider with value readout. `format(v)` customises the label.
Slider {
    id: s
    property string label: ""
    property var format: v => Math.round(v * 100) / 100
    property bool showValue: true
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    implicitHeight: 28
    rightPadding: showValue ? 52 : 0
    background: Rectangle {
        x: s.leftPadding
        y: s.topPadding + s.availableHeight / 2 - height / 2
        width: s.availableWidth
        height: 4
        radius: 2
        color: Qt.alpha(Ps.primary, 0.16)
        Rectangle { width: s.visualPosition * parent.width; height: parent.height; radius: 2; color: Ps.primary; opacity: s.enabled ? 1 : 0.4 }
    }
    handle: Rectangle {
        x: s.leftPadding + s.visualPosition * (s.availableWidth - width)
        y: s.topPadding + s.availableHeight / 2 - height / 2
        width: 16; height: 16; radius: 8
        color: s.pressed ? Qt.lighter(Ps.primary, 1.2) : Ps.primary
        border.width: s.visualFocus ? 2 : 0
        border.color: Ps.ink
    }
    PsText {
        visible: s.showValue
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        text: String(s.format(s.value))
        mono: true
        font.pixelSize: Ps.textSmall
        muted: true
    }
}
