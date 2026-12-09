import QtQuick
import QtQuick.Controls

// Single-line text input in the PrivSec style. Set `label` for accessibility.
TextField {
    id: field
    property string label: placeholderText
    placeholderTextColor: Ps.subtext
    color: Ps.ink
    selectionColor: Qt.alpha(Ps.primary, 0.4)
    font.family: Ps.fontMain
    font.pixelSize: Ps.textBody
    implicitHeight: Ps.controlHeight
    leftPadding: 12
    rightPadding: 12
    Accessible.role: Accessible.EditableText
    Accessible.name: label
    background: Rectangle {
        radius: Ps.radiusControl
        color: Ps.idleFill
        border.width: 1
        border.color: field.activeFocus ? Ps.focusBorder : Ps.accentBorder
    }
}
