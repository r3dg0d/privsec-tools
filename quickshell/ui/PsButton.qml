import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Glass button. `kind`: "normal" | "primary" | "danger".
Button {
    id: control
    property string kind: "normal"
    property string iconName: ""
    property bool busy: false
    readonly property color _accent: kind === "danger" ? Ps.error : Ps.primary
    readonly property bool _solid: kind !== "normal" && enabled
    implicitHeight: Ps.controlHeight
    leftPadding: 12
    rightPadding: 12
    hoverEnabled: true
    focusPolicy: Qt.StrongFocus
    Accessible.role: Accessible.Button
    Accessible.name: text
    contentItem: RowLayout {
        spacing: 6
        PsIcon {
            visible: control.iconName.length > 0 && !control.busy
            icon: control.iconName
            size: 18
            color: label.color
        }
        PsActivity {
            visible: control.busy
            Layout.preferredWidth: 18
            implicitHeight: 3
        }
        PsText {
            id: label
            text: control.text
            font.weight: Font.DemiBold
            horizontalAlignment: Text.AlignHCenter
            color: control._solid ? (control.kind === "danger" ? Ps.inkOnError : Ps.inkOnPrimary) : Ps.ink
            opacity: control.enabled ? 1 : 0.5
            Layout.fillWidth: true
        }
    }
    background: Rectangle {
        radius: Ps.radiusControl
        color: control._solid ? (control.down ? Qt.darker(control._accent, 1.15) : control.hovered ? Qt.lighter(control._accent, 1.08) : control._accent)
            : control.down ? Ps.pressFill : control.hovered ? Ps.hoverFill : Ps.idleFill
        border.width: 1
        border.color: control.visualFocus ? Ps.focusBorder : Qt.alpha(control._accent, 0.23)
        Behavior on color { ColorAnimation { duration: Ps.durFast } }
    }
}
