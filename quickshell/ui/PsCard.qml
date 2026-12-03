import QtQuick

// Row/card surface used for list items and grouped content.
Rectangle {
    property bool highlighted: false
    property bool interactive: false
    property bool hovered: hover.hovered
    default property alias content: inner.data
    property int padding: 9
    implicitHeight: inner.childrenRect.height + padding * 2
    radius: Ps.radiusRow
    color: highlighted ? Qt.alpha(Ps.primary, 0.12) : interactive && hover.hovered ? Qt.alpha(Ps.ink, 0.08) : Ps.rowFill
    border.width: 1
    border.color: highlighted ? Qt.alpha(Ps.primary, 0.4) : Ps.rowBorder
    Behavior on color { ColorAnimation { duration: Ps.durFast } }
    HoverHandler { id: hover; enabled: parent.interactive }
    Item {
        id: inner
        anchors.fill: parent
        anchors.margins: parent.padding
    }
}
