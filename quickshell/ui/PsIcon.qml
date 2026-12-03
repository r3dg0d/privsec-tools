import QtQuick

// Material Symbols glyph by name, e.g. "shield", "vpn_lock".
Text {
    property string icon: ""
    property real size: 20
    property bool filled: false
    text: icon
    color: Ps.ink
    font.family: Ps.fontIcon
    font.pixelSize: size
    font.variableAxes: { "FILL": filled ? 1 : 0, "opsz": Math.max(20, Math.min(48, size)) }
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    textFormat: Text.PlainText
    Accessible.ignored: true
}
