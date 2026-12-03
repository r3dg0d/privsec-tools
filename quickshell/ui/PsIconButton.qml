import QtQuick
import QtQuick.Controls

// Square icon-only button. Always set `label` for screen readers.
Button {
    id: control
    property string iconName: "close"
    property string label: ""
    implicitWidth: Ps.controlHeight
    implicitHeight: Ps.controlHeight
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: label
    ToolTip.visible: hovered && label.length > 0
    ToolTip.text: label
    ToolTip.delay: 600
    contentItem: PsIcon { icon: control.iconName; size: 20; opacity: control.enabled ? 1 : 0.5 }
    background: Rectangle {
        radius: Ps.radiusControl
        color: control.down ? Ps.pressFill : control.hovered ? Ps.hoverFill : Ps.idleFill
        border.width: 1
        border.color: control.visualFocus ? Ps.focusBorder : Ps.accentBorder
        Behavior on color { ColorAnimation { duration: Ps.durFast } }
    }
}
