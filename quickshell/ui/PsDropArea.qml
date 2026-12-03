import QtQuick
import QtQuick.Layouts

// File drop target. Dropping only *adds files to a list* via `filesDropped`
// (local paths). It never starts an operation by itself.
Rectangle {
    id: zone
    property string title: "Drop files here"
    property string hint: "Files are only added to the list. Nothing happens until you confirm."
    property string iconName: "upload_file"
    signal filesDropped(var paths)
    implicitHeight: 120
    radius: Ps.radiusCard
    color: drop.containsDrag ? Qt.alpha(Ps.primary, 0.12) : Ps.rowFill
    border.width: 1
    border.color: drop.containsDrag ? Ps.primary : Qt.alpha(Ps.ink, 0.18)
    Accessible.role: Accessible.Grouping
    Accessible.name: title
    Behavior on color { ColorAnimation { duration: Ps.durFast } }
    function toPaths(urls) {
        const out = []
        for (let i = 0; i < urls.length; i++) {
            const u = String(urls[i])
            if (u.startsWith("file://"))
                out.push(decodeURIComponent(u.slice(7)))
        }
        return out
    }
    DropArea {
        id: drop
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: drag => {
            const paths = zone.toPaths(drag.urls)
            if (paths.length) zone.filesDropped(paths)
            drag.acceptProposedAction()
        }
    }
    ColumnLayout {
        anchors.centerIn: parent
        width: parent.width - 32
        spacing: 4
        PsIcon { icon: zone.iconName; size: 30; color: drop.containsDrag ? Ps.primary : Ps.subtext; Layout.alignment: Qt.AlignHCenter }
        PsText { text: zone.title; font.weight: Font.DemiBold; Layout.alignment: Qt.AlignHCenter }
        PsText { text: zone.hint; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap; horizontalAlignment: Text.AlignHCenter; Layout.fillWidth: true }
    }
}
