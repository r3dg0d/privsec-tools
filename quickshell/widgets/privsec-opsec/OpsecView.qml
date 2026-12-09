pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// OPSEC audit dashboard content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    readonly property var r: OpsecState.report
    readonly property var cmp: r?.comparison ?? null

    function when(id) {
        const m = String(id ?? "").match(/^(\d{4})(\d{2})(\d{2})T(\d{2})(\d{2})/)
        return m ? m[1] + "-" + m[2] + "-" + m[3] + " " + m[4] + ":" + m[5] + " UTC" : String(id ?? "")
    }
    function sevStatus(f) {
        if (OpsecState.isAcked(f)) return "info"
        if (f.status !== "observed") return "unknown"
        return ({ configuration_issue: "issue", attention_recommended: "attention", informational: "info" })[f.severity] ?? "unknown"
    }
    function sevLabel(f) {
        const a = OpsecState.ackState(f)
        if (a === "active") return "acknowledged"
        if (a === "pending") return "ack pending"
        if (f.status !== "observed") return f.status
        return ({ configuration_issue: "config issue", attention_recommended: "attention", informational: "info" })[f.severity] ?? f.severity
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "security"
            title: "OPSEC audit"
            subtitle: OpsecState.auditing ? "Auditing… (read-only checks)"
                : !view.r ? "No saved audit yet"
                : view.when(view.r.operation?.id) + (OpsecState.unsaved ? " · not saved" : OpsecState.viewingLatest ? "" : " · older report") + (view.r.state !== "succeeded" ? " · " + view.r.state : "")
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Reload saved state"; enabled: !OpsecState.auditing; onClicked: OpsecState.refresh() }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !!view.r
            spacing: 14
            PsMetric { label: "Config"; value: String(OpsecState.nIssue); status: OpsecState.nIssue ? "issue" : "" }
            PsMetric { label: "Attention"; value: String(OpsecState.nAttention); status: OpsecState.nAttention ? "attention" : "" }
            PsMetric { label: "Info"; value: String(OpsecState.nInfo) }
            PsMetric { label: "Unknown"; value: String(OpsecState.nUnknown); status: OpsecState.nUnknown ? "unknown" : "" }
            PsMetric { label: "Acked"; value: String(OpsecState.nAcked) }
        }

        PsText {
            Layout.fillWidth: true
            visible: !!view.cmp
            wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall
            text: view.cmp ? "Since " + view.cmp.against + " (" + view.when(view.cmp.reference_id) + "): "
                + view.cmp.new.length + " new · " + view.cmp.resolved.length + " gone · " + view.cmp.changed.length + " changed"
                + (view.cmp.checks_not_completed?.length ? " — " + view.cmp.checks_not_completed.join(", ") + " did not complete, so “gone” there may only be missing evidence" : "") : ""
        }
        PsMessage {
            Layout.fillWidth: true
            visible: OpsecState.incompleteChecks.length > 0 && !OpsecState.auditing
            kind: "warning"; title: "Incomplete audit"
            text: OpsecState.incompleteChecks.map(c => c.name + " " + c.state.replace("_", " ")).join(", ") + ". Their results are unknown, not passed."
        }
        PsMessage { Layout.fillWidth: true; visible: OpsecState.error.length > 0; kind: "error"; title: "opsec-check"; text: OpsecState.error }
        PsMessage { Layout.fillWidth: true; visible: OpsecState.notice.length > 0 && !OpsecState.error; kind: "info"; title: "Note"; text: OpsecState.notice }

        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            PsToggle { text: "Keep in history"; label: "Save the report to local history"; checked: OpsecState.keepHistory; enabled: !OpsecState.auditing; onToggled: OpsecState.keepHistory = checked }
            PsToggle { text: "Skip sibling tools"; label: "Do not run sibling tools"; checked: OpsecState.skipSiblings; enabled: !OpsecState.auditing; onToggled: OpsecState.skipSiblings = checked }
            Item { Layout.fillWidth: true }
            PsButton { visible: OpsecState.auditing; text: "Cancel"; iconName: "stop"; onClicked: OpsecState.cancel() }
            PsButton { visible: !OpsecState.auditing; text: "Run audit"; iconName: "play_arrow"; kind: "primary"; onClicked: OpsecState.runAudit() }
        }
        PsActivity { Layout.fillWidth: true; visible: OpsecState.auditing }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["findings", "Findings"], ["history", "History"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: OpsecState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: OpsecState.tab = modelData[0]
                }
            }
            PsDropdown {
                Layout.preferredWidth: 150
                visible: OpsecState.tab === "findings"
                label: "Show"
                model: ["To review", "All", "Acknowledged", "Unknown"]
                currentIndex: ["review", "all", "acknowledged", "unknown"].indexOf(OpsecState.filter)
                onActivated: idx => OpsecState.filter = ["review", "all", "acknowledged", "unknown"][idx]
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: OpsecState.tab === "history" ? 1 : 0

            ListView {
                id: list
                clip: true
                spacing: 6
                model: OpsecState.visibleFindings
                ScrollBar.vertical: ScrollBar {}
                delegate: PsExpandable {
                    id: row
                    required property var modelData
                    readonly property var f: modelData
                    readonly property string ack: OpsecState.ackState(f)
                    property bool acking: false
                    width: ListView.view.width
                    title: f.title
                    subtitle: f.check + (view.cmp?.new?.indexOf(f.id) >= 0 ? " · new" : "") + (f.status !== "observed" ? " · evidence " + f.status : "")
                    status: view.sevStatus(f)
                    statusLabel: view.sevLabel(f)
                    PsText { Layout.fillWidth: true; text: row.f.why_it_matters ?? ""; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall }
                    PsText { Layout.fillWidth: true; visible: !!row.f.detail; text: row.f.detail ?? ""; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; muted: true }
                    Repeater {
                        model: row.f.evidence ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap; text: modelData.source + ": " + modelData.observation }
                    }
                    PsText { Layout.fillWidth: true; visible: !!row.f.limitation; text: "Limitation: " + (row.f.limitation ?? ""); wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; muted: true }
                    Repeater {
                        model: row.f.remediation_hints ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "→ " + modelData; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall }
                    }
                    PsText { Layout.fillWidth: true; visible: !!row.f.related_tool; text: "Related tool: " + (row.f.related_tool ?? ""); font.pixelSize: Ps.textSmall; muted: true }
                    PsText {
                        Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall
                        visible: row.ack !== ""
                        readonly property var a: row.f.acknowledgement ?? OpsecState.ackFor(row.f.id)
                        text: row.ack === "inactive" ? "Acknowledgement not applied: " + String(row.f.acknowledgement.inactive_reason).replace(/_/g, " ")
                            : "Acknowledged" + (a?.note ? ": " + a.note : "") + (a?.expires_at ? " (until " + String(a.expires_at).slice(0, 10) + ")" : "") + (row.ack === "pending" ? " — applies from the next audit" : "")
                    }
                    PsText {
                        Layout.fillWidth: true; visible: row.f.status !== "observed"; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; color: Ps.warning
                        text: "The evidence could not be collected, so this is unknown — not passed. It cannot be acknowledged."
                    }
                    // Acknowledge (observed findings on the newest report only)
                    ColumnLayout {
                        Layout.fillWidth: true
                        visible: row.acking
                        spacing: 6
                        PsSearchField { id: note; Layout.fillWidth: true; placeholderText: "Why is this acceptable? (optional)" }
                        RowLayout {
                            PsDropdown { id: days; Layout.fillWidth: true; label: "Expires"; model: ["in 30 days", "in 90 days", "in 1 year", "never"]; currentIndex: 1 }
                            PsButton { text: "Cancel"; onClicked: row.acking = false }
                            PsButton { text: "Acknowledge"; kind: "primary"; onClicked: { OpsecState.acknowledge(row.f.id, note.text, [30, 90, 365, 0][days.currentIndex]); row.acking = false } }
                        }
                    }
                    RowLayout {
                        visible: !row.acking
                        PsButton {
                            visible: row.ack === "" && row.f.status === "observed" && row.f.severity !== "informational" && OpsecState.viewingLatest
                            text: "Acknowledge…"; iconName: "done"
                            onClicked: row.acking = true
                        }
                        PsButton {
                            visible: row.ack !== "" && !!OpsecState.ackFor(row.f.id)
                            text: "Remove acknowledgement"; iconName: "undo"
                            onClicked: OpsecState.unacknowledge(row.f.id)
                        }
                    }
                }
                PsEmptyState {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    iconName: view.r ? "verified" : "policy"
                    title: !view.r ? "No saved audit" : OpsecState.filter === "review" ? "Nothing to review" : "No findings in this view"
                    text: !view.r ? "Run an audit. Checks are read-only." : OpsecState.filter === "review" ? "This is not proof of privacy — only that these checks found nothing to review." : ""
                }
            }

            ColumnLayout {
                spacing: 6
                RowLayout {
                    Layout.fillWidth: true
                    PsText {
                        Layout.fillWidth: true; font.pixelSize: Ps.textSmall; muted: true; wrapMode: Text.Wrap
                        text: (OpsecState.history?.entries?.length ?? 0) + " saved report(s), stored locally. " + (OpsecState.history?.baseline_id ? "Audits are compared with the baseline." : "Without a baseline, audits are compared with the previous report.")
                    }
                    PsButton { visible: !!OpsecState.history?.baseline_id; text: "Clear baseline"; onClicked: OpsecState.clearBaseline() }
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: OpsecState.history?.entries ?? []
                    ScrollBar.vertical: ScrollBar {}
                    delegate: PsSettingRow {
                        required property var modelData
                        width: ListView.view.width
                        title: view.when(modelData.id) + (modelData.baseline ? "  · baseline" : "") + (modelData.id === view.r?.operation?.id ? "  · shown" : "")
                        description: modelData.counts.configuration_issue + " config · " + modelData.counts.attention_recommended + " attention · " + modelData.counts.unavailable + " unknown · " + modelData.counts.acknowledged + " acked" + (modelData.state !== "succeeded" ? " · " + modelData.state : "")
                        RowLayout {
                            spacing: 4
                            PsButton { text: "View"; onClicked: OpsecState.view(modelData.id) }
                            PsButton { visible: !modelData.baseline; text: "Baseline"; onClicked: OpsecState.setBaseline(modelData.id) }
                        }
                    }
                }
            }
        }
    }
}
