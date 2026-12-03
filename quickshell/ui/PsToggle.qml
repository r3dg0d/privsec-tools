import QtQuick
import QtQuick.Controls

// On/off switch. Set `label` for accessibility when no visible text is used.
Switch {
    id: sw
    property string label: text
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.name: label
    indicator: Rectangle {
        implicitWidth: 40
        implicitHeight: 22
        x: sw.leftPadding
        y: (sw.height - height) / 2
        radius: height / 2
        color: sw.checked ? Ps.primary : Ps.idleFill
        border.width: 1
        border.color: sw.visualFocus ? Ps.focusBorder : sw.checked ? Ps.primary : Ps.outline
        opacity: sw.enabled ? 1 : 0.45
        Behavior on color { ColorAnimation { duration: Ps.durFast } }
        Rectangle {
            width: 16; height: 16; radius: 8
            y: 3
            x: sw.checked ? parent.width - width - 3 : 3
            color: sw.checked ? Ps.inkOnPrimary : Ps.ink
            Behavior on x { NumberAnimation { duration: Ps.durNormal; easing.type: Easing.OutCubic } }
        }
    }
    contentItem: PsText {
        text: sw.text
        leftPadding: sw.indicator.width + (sw.text ? 10 : 0)
        verticalAlignment: Text.AlignVCenter
    }
}
