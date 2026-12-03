import QtQuick
import QtQuick.Layouts

// One measured value. When `available` is false the value is shown as "—"
// with the reason — a missing measurement is never displayed as 0.
ColumnLayout {
    id: m
    property string label: ""
    property string value: ""
    property string unit: ""
    property string caption: ""
    property bool available: true
    property string unavailableReason: "not measured"
    property string status: ""
    spacing: 2
    Accessible.role: Accessible.StaticText
    Accessible.name: label + ": " + (available ? value + " " + unit : "unavailable, " + unavailableReason)
    PsText { text: m.label; muted: true; font.pixelSize: Ps.textSmall }
    RowLayout {
        spacing: 4
        PsText {
            text: m.available ? m.value : "—"
            font.pixelSize: Ps.textNumeral
            font.weight: Font.Bold
            color: m.status ? Ps.statusColor(m.status) : m.available ? Ps.ink : Ps.subtext
        }
        PsText { visible: m.available && m.unit.length > 0; text: m.unit; muted: true; Layout.alignment: Qt.AlignBaseline }
    }
    PsText { visible: !m.available || m.caption.length > 0; text: m.available ? m.caption : m.unavailableReason; muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; wrapMode: Text.Wrap }
}
