pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Metadata studio panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    property alias confirm: confirmBox
    property alias restoreConfirm: restoreConfirm

    function fmtBytes(n) {
        if (n === undefined || n === null) return "?"
        const u = ["B", "KB", "MB", "GB"]
        let i = 0, v = n
        while (v >= 1024 && i < u.length - 1) { v /= 1024; i++ }
        return (i ? v.toFixed(1) : v) + " " + u[i]
    }
    function base(p) { return String(p ?? "").split("/").pop() }
    function outcomeStatus(o) {
        return ({ cleaned: "ok", unchanged: "ok", partially_cleaned: "attention", unsupported: "unknown", cancelled: "attention", failed: "error" })[o] ?? "unknown"
    }
    function catLine(c) {
        const d = c.disposition === "remove" ? "removed" : c.disposition === "keep" ? "kept by policy" : "content (never removed)"
        return c.category.replace(/_/g, " ") + ": " + (c.before ?? c.count) + (c.after !== undefined ? " → " + (c.after ?? "–") : "") + " · " + d
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "image_search"
            title: "Metadata studio"
            subtitle: "Inspect and remove metadata · originals kept"
            onCloseRequested: view.closeRequested()
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["files", "Files"], ["backups", "Backups"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: MetaState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: { MetaState.tab = modelData[0]; if (modelData[0] === "backups") MetaState.loadBackups() }
                }
            }
        }

        PsMessage { Layout.fillWidth: true; visible: MetaState.error.length > 0; kind: "error"; title: "metaclean"; text: MetaState.error }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: MetaState.tab === "backups" ? 1 : 0

            // ---- Files ----
            ColumnLayout {
                spacing: Ps.gap
                PsDropArea {
                    Layout.fillWidth: true
                    implicitHeight: MetaState.files.length ? 92 : 110
                    enabled: !MetaState.cleaning
                    title: "Drop images, PDFs, documents or MP3s"
                    hint: "Files are only inspected. Nothing is written until you press Clean."
                    onFilesDropped: paths => MetaState.addFiles(paths)
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PsDropdown {
                        Layout.fillWidth: true
                        label: "Policy"
                        enabled: !MetaState.cleaning
                        model: (MetaState.policies?.policies ?? []).map(p => p.name)
                        currentIndex: Math.max(0, (MetaState.policies?.policies ?? []).findIndex(p => p.name === MetaState.policy))
                        onActivated: idx => MetaState.setPolicy(MetaState.policies.policies[idx].name)
                    }
                    PsDropdown {
                        Layout.preferredWidth: 210
                        label: "Output"
                        enabled: !MetaState.cleaning && !MetaState.scrub
                        model: ["Copy beside original", "Replace (keep backup)"]
                        currentIndex: MetaState.inPlace ? 1 : 0
                        onActivated: idx => MetaState.inPlace = idx === 1
                    }
                }
                PsText {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
                    text: (MetaState.policies?.policies ?? []).find(p => p.name === MetaState.policy)?.description ?? ""
                    visible: text.length > 0
                }
                PsMessage { Layout.fillWidth: true; visible: MetaState.notice.length > 0; kind: "info"; title: MetaState.scrub ? "Result" : "Note"; text: MetaState.notice }
                PsActivity { Layout.fillWidth: true; visible: MetaState.inspecting }

                ListView {
                    id: list
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: MetaState.scrub ? MetaState.scrub.results : (MetaState.inspectionCurrent ? MetaState.inspection.files : [])
                    ScrollBar.vertical: ScrollBar {}
                    delegate: PsExpandable {
                        id: row
                        required property var modelData
                        readonly property bool isResult: !!MetaState.scrub
                        readonly property var m: modelData
                        width: ListView.view.width
                        title: view.base(isResult ? m.source : m.path)
                        subtitle: isResult
                            ? (m.output ? "→ " + view.base(m.output) : m.in_place ? "replaced in place" : "nothing written") + " · " + (m.outcome === "unsupported" || m.outcome === "failed" ? "metadata state unknown" : (m.remaining ?? []).length + " removable left")
                            : (m.kind ?? "?") + " · " + view.fmtBytes(m.size) + (m.media?.width ? " · " + m.media.width + "×" + m.media.height : "") + (m.tool && m.tool !== "builtin" ? " · via " + m.tool : "")
                        status: isResult ? view.outcomeStatus(m.outcome)
                            : m.status !== "inspected" ? (m.status === "unsupported" ? "unknown" : "error")
                            : (m.plan?.would_remove ?? 0) > 0 || (m.thumbnails ?? []).length ? "attention" : "ok"
                        statusLabel: isResult ? String(m.outcome).replace(/_/g, " ")
                            : m.status !== "inspected" ? m.status
                            : (m.plan?.would_remove ?? 0) ? m.plan.would_remove + " to remove" : "clean"
                        PsText { Layout.fillWidth: true; visible: !!row.m.error; text: row.m.error ?? ""; color: Ps.warning; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall }
                        PsText { Layout.fillWidth: true; visible: row.isResult && !!row.m.output; text: row.m.output ?? ""; mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.WrapAnywhere }
                        PsText {
                            Layout.fillWidth: true; visible: row.isResult && !!row.m.verification; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall
                            readonly property var vf: row.m.verification
                            text: vf ? "Verified: " + (vf.method === "none" ? "not verified" : vf.method.replace(/_/g, " ")) + (vf.integrity ? " · " + vf.integrity.check.replace(/_/g, " ") + (vf.integrity.passed ? " ok" : " FAILED") : "") + (vf.content ? " · content " + vf.content.result.replace(/_/g, " ") : "") : ""
                        }
                        PsText { Layout.fillWidth: true; visible: row.isResult && !!row.m.backup_id; text: "Backup: " + (row.m.backup_id ?? ""); muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.WrapAnywhere }
                        Repeater {
                            model: row.m.categories ?? []
                            delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "• " + view.catLine(modelData); font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap; color: modelData.disposition === "remove" ? Ps.ink : Ps.subtext }
                        }
                        PsText {
                            Layout.fillWidth: true; visible: (row.m.thumbnails ?? []).length > 0; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
                            text: "Embedded previews: " + (row.m.thumbnails ?? []).map(t => t.location + (t.width ? " " + t.width + "×" + t.height : "") + (t.removed_by_scrub ? " (removed)" : " (kept)")).join("; ")
                        }
                        Repeater {
                            model: row.isResult ? [] : (row.m.fields ?? []).slice(0, 40)
                            delegate: PsText {
                                required property var modelData
                                Layout.fillWidth: true; mono: true; font.pixelSize: Ps.textSmall; elide: Text.ElideRight
                                text: modelData.key + ": " + String(modelData.value).slice(0, 120)
                            }
                        }
                        PsButton { visible: !row.isResult && !MetaState.cleaning; text: "Remove from list"; iconName: "remove"; onClicked: MetaState.removeFile(row.m.path) }
                    }
                    PsEmptyState {
                        anchors.centerIn: parent
                        visible: list.count === 0 && !MetaState.inspecting
                        iconName: "photo_library"
                        title: MetaState.files.length ? "Inspecting…" : "No files staged"
                        text: MetaState.files.length ? "" : "JPEG, PNG, WebP, GIF, PDF, Office documents and MP3 are supported."
                    }
                }

                PsConfirm {
                    id: confirmBox
                    Layout.fillWidth: true
                    destructive: true
                    title: "Replace " + MetaState.files.length + " original file(s)?"
                    confirmText: "Replace"
                    details: [
                        "Each original is replaced atomically after the cleaned version is verified.",
                        "A backup of every original is kept; restore it from the Backups tab.",
                        "Policy: " + MetaState.policy
                    ]
                    onConfirmed: MetaState.clean()
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    visible: MetaState.cleaning
                    PsProgressBar { Layout.fillWidth: true; value: MetaState.progress.total ? MetaState.progress.index / MetaState.progress.total : -1; label: "Cleaning" }
                }

                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PsText {
                        Layout.fillWidth: true; font.pixelSize: Ps.textSmall; muted: true; elide: Text.ElideRight
                        text: MetaState.inspectionCurrent && !MetaState.scrub ? MetaState.files.length + " file(s) · " + MetaState.removable + " with removable metadata" : ""
                    }
                    PsButton { visible: MetaState.cleaning; text: "Cancel"; iconName: "stop"; onClicked: MetaState.cancel() }
                    PsButton { visible: !!MetaState.scrub; text: "Done"; kind: "primary"; onClicked: MetaState.done() }
                    PsButton { visible: !MetaState.cleaning && !MetaState.scrub && MetaState.files.length > 0; text: "Clear"; onClicked: MetaState.clear() }
                    PsButton {
                        visible: !MetaState.cleaning && !MetaState.scrub
                        text: MetaState.inPlace ? "Clean in place" : "Clean"
                        iconName: "cleaning_services"
                        kind: MetaState.inPlace ? "danger" : "primary"
                        enabled: MetaState.canClean && !confirmBox.visible
                        onClicked: MetaState.inPlace ? confirmBox.open() : MetaState.clean()
                    }
                }
            }

            // ---- Backups ----
            ColumnLayout {
                spacing: Ps.gap
                PsText {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
                    text: MetaState.backups ? MetaState.backups.backups.length + " backup(s) · keeps " + MetaState.backups.retention.keep_count + ", up to " + MetaState.backups.retention.max_age_days + " days" : "Backups of originals replaced in place."
                }
                PsConfirm {
                    id: restoreConfirm
                    Layout.fillWidth: true
                    destructive: !!MetaState.restorePlan?.replaced_cleaned_output
                    title: "Restore " + view.base(MetaState.restorePlan?.target) + "?"
                    confirmText: "Restore"
                    details: [MetaState.restorePlan?.target ?? "", MetaState.restorePlan?.detail ?? ""].filter(x => x)
                    onConfirmed: MetaState.confirmRestore()
                    onCancelled: MetaState.cancelRestore()
                }
                Connections {
                    target: MetaState
                    function onRestorePlanChanged() { if (MetaState.restorePlan) restoreConfirm.open(); else restoreConfirm.close() }
                }
                PsMessage {
                    Layout.fillWidth: true
                    visible: !!MetaState.restoreResult
                    kind: MetaState.restoreResult?.outcome === "restored" ? "info" : "warning"
                    title: "Restore " + (MetaState.restoreResult?.outcome ?? "").replace(/_/g, " ")
                    text: (MetaState.restoreResult?.target ?? "") + (MetaState.restoreResult?.verified ? " · verified" : "")
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 6
                    model: MetaState.backups?.backups ?? []
                    ScrollBar.vertical: ScrollBar {}
                    delegate: PsSettingRow {
                        required property var modelData
                        width: ListView.view.width
                        title: view.base(modelData.original_path ?? modelData.id)
                        description: (modelData.created_at ?? "").replace("T", " ").replace("Z", " UTC") + " · " + view.fmtBytes(modelData.size)
                            + (modelData.integrity && modelData.integrity !== "ok" ? " · integrity " + modelData.integrity : "")
                            + (modelData.original_state ? " · " + modelData.original_state.replace(/_/g, " ") : "")
                        PsButton {
                            text: "Restore…"
                            enabled: !modelData.legacy && modelData.integrity !== "mismatch"
                            onClicked: MetaState.planRestore(modelData.id)
                        }
                    }
                }
            }
        }
    }
}
