import QtQuick

// Body text in the suite's type and colour. Plain text by default so
// untrusted strings (file names, tool output) are never rendered as markup.
Text {
    property bool muted: false
    property bool mono: false
    color: muted ? Ps.subtext : Ps.ink
    font.family: mono ? Ps.fontMono : Ps.fontMain
    font.pixelSize: Ps.textBody
    textFormat: Text.PlainText
    wrapMode: Text.NoWrap
    elide: wrapMode === Text.NoWrap ? Text.ElideRight : Text.ElideNone
    renderType: Text.NativeRendering
}
