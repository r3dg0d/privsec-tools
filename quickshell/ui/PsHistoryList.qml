import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

// Time-ordered list of past operations: [{ time, title, detail, status }].
// `time` is an ISO-8601 string or a Date.
ListView {
    id: list
    property string emptyTitle: "No history yet"
    property string emptyText: ""
    spacing: Ps.gapSmall
    clip: true
    implicitHeight: Math.min(contentHeight, 320)
    boundsBehavior: Flickable.StopAtBounds
    activeFocusOnTab: true
    keyNavigationEnabled: true
    Accessible.role: Accessible.List
    ScrollBar.vertical: ScrollBar { policy: list.contentHeight > list.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff }
    function when(t) {
        const d = t instanceof Date ? t : new Date(t)
        if (isNaN(d.getTime())) return ""
        const sameDay = d.toDateString() === new Date().toDateString()
        return sameDay ? d.toLocaleTimeString(Qt.locale(), "HH:mm") : d.toLocaleDateString(Qt.locale(), "d MMM")
    }
    delegate: PsCard {
        id: row
        required property var modelData
        required property int index
        width: ListView.view.width
        highlighted: ListView.isCurrentItem && list.activeFocus
        Accessible.role: Accessible.ListItem
        Accessible.name: (modelData.title ?? "") + " " + (modelData.status ?? "")
        RowLayout {
            width: parent.width
            spacing: 10
            Rectangle { Layout.preferredWidth: 8; Layout.preferredHeight: 8; radius: 4; color: Ps.statusColor(row.modelData.status ?? "unknown"); Layout.alignment: Qt.AlignTop; Layout.topMargin: 6 }
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 1
                PsText { text: row.modelData.title ?? ""; font.weight: Font.Medium; Layout.fillWidth: true }
                PsText { visible: !!row.modelData.detail; text: row.modelData.detail ?? ""; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap; Layout.fillWidth: true }
            }
            PsText { text: list.when(row.modelData.time); muted: true; font.pixelSize: Ps.textSmall; mono: true; Layout.alignment: Qt.AlignTop }
        }
    }
    PsEmptyState {
        anchors.centerIn: parent
        visible: list.count === 0
        iconName: "history"
        title: list.emptyTitle
        text: list.emptyText
    }
}
