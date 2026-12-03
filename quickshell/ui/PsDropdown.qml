import QtQuick
import QtQuick.Controls

// Styled ComboBox. Works with string arrays or `textRole` models.
ComboBox {
    id: box
    property string label: ""
    implicitHeight: Ps.controlHeight
    font.family: Ps.fontMain
    font.pixelSize: Ps.textBody
    hoverEnabled: true
    Accessible.name: label
    contentItem: PsText {
        leftPadding: 12
        rightPadding: 30
        text: box.displayText
        verticalAlignment: Text.AlignVCenter
    }
    indicator: PsIcon {
        icon: "expand_more"; size: 20; color: Ps.subtext
        x: box.width - width - 8; y: (box.height - height) / 2
        rotation: box.popup.visible ? 180 : 0
        Behavior on rotation { NumberAnimation { duration: Ps.durNormal; easing.type: Easing.OutCubic } }
    }
    background: Rectangle {
        radius: Ps.radiusControl
        color: box.pressed ? Ps.pressFill : box.hovered ? Ps.hoverFill : Ps.idleFill
        border.width: 1
        border.color: box.visualFocus || box.popup.visible ? Ps.focusBorder : Ps.accentBorder
    }
    delegate: ItemDelegate {
        id: opt
        required property int index
        required property var modelData
        width: ListView.view ? ListView.view.width : box.width
        height: 34
        highlighted: box.highlightedIndex === index
        contentItem: PsText {
            text: box.textRole ? (Array.isArray(box.model) ? opt.modelData[box.textRole] : opt.modelData) : opt.modelData
            color: box.currentIndex === opt.index ? Ps.primary : Ps.ink
            verticalAlignment: Text.AlignVCenter
        }
        background: Rectangle { radius: 8; color: opt.highlighted ? Ps.hoverFill : "transparent" }
    }
    popup: Popup {
        y: box.height + 4
        width: box.width
        implicitHeight: Math.min(contentItem.implicitHeight + 8, 300)
        padding: 4
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: box.popup.visible ? box.delegateModel : null
            currentIndex: box.highlightedIndex
            ScrollIndicator.vertical: ScrollIndicator {}
        }
        background: Rectangle { radius: Ps.radiusCard; color: Ps.layer2; border.color: Qt.alpha(Ps.primary, 0.3) }
    }
}
