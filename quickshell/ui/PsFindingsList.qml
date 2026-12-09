pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts

// Renders privsec.report/v1 findings: most severe first; each expands to
// evidence, limitation, confidence and remediation hints. "unavailable" and
// "unverified" findings are shown as such — never in the success colour.
ColumnLayout {
    id: list
    property var findings: []
    property bool showInformational: true
    property string emptyTitle: "Nothing needs attention"
    property string emptyText: "Based on what could be checked; this is not a guarantee."
    spacing: Ps.gapSmall

    function rank(f) {
        if (f.status === "unavailable" || f.status === "unverified") return 1
        return f.severity === "configuration_issue" ? 0 : f.severity === "attention_recommended" ? 2 : 3
    }
    function chip(f) {
        if (f.status === "unavailable") return ["unknown", "Not checked"]
        if (f.status === "unverified") return ["unverified", "Unverified"]
        if (f.severity === "configuration_issue") return ["issue", "Issue"]
        if (f.severity === "attention_recommended") return ["attention", "Review"]
        return ["info", "Info"]
    }
    readonly property var shown: (findings ?? [])
        .filter(f => showInformational || f.severity !== "informational" || f.status !== "observed")
        .slice().sort((a, b) => rank(a) - rank(b))

    Repeater {
        model: list.shown
        delegate: PsExpandable {
            id: item
            required property var modelData
            Layout.fillWidth: true
            title: modelData.title ?? modelData.id
            subtitle: (modelData.check ? modelData.check + " · " : "") + "confidence " + (modelData.confidence ?? "?")
            status: list.chip(modelData)[0]
            statusLabel: list.chip(modelData)[1]
            Repeater {
                model: item.modelData.evidence ?? []
                delegate: PsText {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData.source + " — " + modelData.observation
                    mono: true
                    muted: true
                    font.pixelSize: Ps.textSmall
                    wrapMode: Text.Wrap
                }
            }
            PsText {
                visible: !!item.modelData.limitation
                Layout.fillWidth: true
                text: "Limitation: " + (item.modelData.limitation ?? "")
                muted: true
                font.pixelSize: Ps.textSmall
                font.italic: true
                wrapMode: Text.Wrap
            }
            Repeater {
                model: item.modelData.remediation_hints ?? []
                delegate: PsText {
                    required property var modelData
                    Layout.fillWidth: true
                    text: "→ " + modelData
                    font.pixelSize: Ps.textSmall
                    wrapMode: Text.Wrap
                }
            }
        }
    }
    PsEmptyState {
        Layout.fillWidth: true
        visible: list.shown.length === 0
        iconName: "verified"
        title: list.emptyTitle
        text: list.emptyText
    }
}
