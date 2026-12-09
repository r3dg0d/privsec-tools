pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Secure-delete panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    property alias confirm: confirmBox
    readonly property var doc: ShredState.doc

    function fmtBytes(n) {
        if (n === undefined || n === null) return "?"
        const u = ["B", "KB", "MB", "GB", "TB"]
        let i = 0, v = n
        while (v >= 1024 && i < u.length - 1) { v /= 1024; i++ }
        return (i ? v.toFixed(1) : v) + " " + u[i]
    }
    function planText(f) {
        if (f.blocked) return "blocked: " + f.blocked.code.replace(/_/g, " ")
        return ({ overwrite_then_unlink: "overwrite + unlink", unlink: "unlink only", none: "no action" })[f.plan] ?? f.plan
    }
    function fileStatus(f) {
        const o = f.outcome
        if (o === "planned" || o === "dry_run") return f.blocked ? "attention" : f.plan === "unlink" ? "info" : "ok"
        if (o === "overwritten_and_unlinked" || o === "unlinked") return "ok"
        if (o === "refused" || o === "not_started" || o === "not_found") return "attention"
        return "error"
    }
    function fileLabel(f) {
        return f.outcome === "planned" ? planText(f) : f.outcome.replace(/_/g, " ")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "delete_forever"
            title: "Secure delete"
            subtitle: "Best effort · nothing is deleted until you confirm"
            onCloseRequested: view.closeRequested()
        }

        PsText {
            Layout.fillWidth: true
            wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
            text: "No software overwrite guarantees physical erasure. On SSDs, copy-on-write filesystems and snapshots, data can remain; full-disk encryption is the reliable protection."
        }

        PsDropArea {
            Layout.fillWidth: true
            implicitHeight: ShredState.files.length ? 72 : 120
            enabled: !ShredState.deleting
            title: "Drop files to stage them"
            onFilesDropped: paths => ShredState.addFiles(paths)
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PsSearchField {
                id: pathField
                Layout.fillWidth: true
                placeholderText: "Or type a full file path"
                enabled: !ShredState.deleting
                onAccepted: { ShredState.addFiles([text.trim()]); text = "" }
            }
            PsButton { text: "Add"; enabled: pathField.text.trim().startsWith("/") && !ShredState.deleting; onClicked: { ShredState.addFiles([pathField.text.trim()]); pathField.text = "" } }
        }

        PsDropdown {
            Layout.fillWidth: true
            label: "Mode"
            enabled: !ShredState.deleting && !ShredState.result
            model: ["Recommended — overwrite only where it is meaningful", "Acknowledge limits — unlink on SSD / CoW (--i-understand)", "Unlink only — never overwrite"]
            currentIndex: ["auto", "acknowledge", "unlink"].indexOf(ShredState.mode)
            onActivated: idx => ShredState.setMode(["auto", "acknowledge", "unlink"][idx])
        }

        PsMessage { Layout.fillWidth: true; visible: ShredState.error.length > 0; kind: "error"; title: "fileshred"; text: ShredState.error }
        PsMessage { Layout.fillWidth: true; visible: ShredState.notice.length > 0; kind: ShredState.result?.cancelled ? "warning" : "info"; title: ShredState.result ? "Result" : "Note"; text: ShredState.notice }
        PsActivity { Layout.fillWidth: true; visible: ShredState.previewing }

        ListView {
            id: list
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 6
            model: view.doc?.files ?? []
            ScrollBar.vertical: ScrollBar {}
            delegate: PsExpandable {
                id: row
                required property var modelData
                width: ListView.view.width
                title: modelData.path.split("/").pop()
                subtitle: view.fmtBytes(modelData.size_bytes) + " · " + (modelData.filesystem_type ?? "?") + " · " + (modelData.storage_class ?? "unknown")
                status: view.fileStatus(modelData)
                statusLabel: view.fileLabel(modelData)
                PsText { Layout.fillWidth: true; text: row.modelData.path; mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.WrapAnywhere }
                PsText { Layout.fillWidth: true; visible: !!row.modelData.blocked; text: row.modelData.blocked?.message ?? ""; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; color: Ps.warning }
                PsText { Layout.fillWidth: true; visible: !!row.modelData.message; text: row.modelData.message ?? ""; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall }
                PsText {
                    Layout.fillWidth: true; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
                    readonly property var st: row.modelData.inspection?.storage
                    visible: !!st
                    text: st ? "Medium: " + st.medium + " · encryption below fs: " + (st.encryption?.block_layer ?? "unknown").replace(/_/g, " ") + (st.copy_on_write ? " · copy-on-write" : "") + (row.modelData.inspection?.storage?.snapshots?.possible ? " · snapshots possible" : "") : ""
                }
                Repeater {
                    model: row.modelData.limitations ?? []
                    delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "• " + modelData; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                }
                PsButton { visible: !ShredState.result && !ShredState.deleting; text: "Remove from list"; iconName: "remove"; onClicked: ShredState.removeFile(row.modelData.path) }
            }
            PsEmptyState {
                anchors.centerIn: parent
                visible: list.count === 0 && !ShredState.previewing
                iconName: "delete_sweep"
                title: ShredState.files.length ? "Preparing preview…" : "No files staged"
                text: ShredState.files.length ? "" : "Directories are never deleted; add individual files."
            }
        }

        PsText {
            Layout.fillWidth: true
            visible: (view.doc?.guidance ?? []).length > 0 && !ShredState.result
            text: (view.doc?.guidance ?? []).slice(0, 2).join("\n")
            muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
        }

        PsConfirm {
            id: confirmBox
            Layout.fillWidth: true
            title: "Delete " + ShredState.actionable + " file(s)? This cannot be undone."
            requireTyping: true
            typedWord: "delete"
            confirmText: "Delete"
            details: {
                const fs = (ShredState.preview?.files ?? []).filter(f => !f.blocked)
                const lines = fs.slice(0, 8).map(f => f.path + " — " + view.planText(f))
                if (fs.length > 8) lines.push("… and " + (fs.length - 8) + " more")
                if (ShredState.blocked) lines.push(ShredState.blocked + " blocked file(s) will be left untouched")
                lines.push("Physical erasure is not guaranteed.")
                return lines
            }
            onConfirmed: ShredState.confirmDelete()
        }

        ColumnLayout {
            Layout.fillWidth: true
            visible: ShredState.deleting
            spacing: 6
            PsProgressBar { Layout.fillWidth: true; value: ShredState.progressValue; label: "Deleting" }
            PsText {
                font.pixelSize: Ps.textSmall; muted: true
                text: ShredState.progress.finished + " of " + ShredState.actionable + " done" + (ShredState.progress.passes ? " · pass " + ShredState.progress.pass + "/" + ShredState.progress.passes : "")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PsText {
                Layout.fillWidth: true
                font.pixelSize: Ps.textSmall; muted: true; elide: Text.ElideRight
                text: !view.doc ? "" : view.doc.summary.files_total + " file(s) · " + view.fmtBytes(view.doc.summary.bytes_total) + (ShredState.result ? "" : " · " + ShredState.actionable + " actionable · " + ShredState.blocked + " blocked")
            }
            PsButton { visible: ShredState.deleting; text: "Cancel"; iconName: "stop"; onClicked: ShredState.cancel() }
            PsButton { visible: !!ShredState.result; text: "Done"; kind: "primary"; onClicked: ShredState.done() }
            PsButton { visible: !ShredState.deleting && !ShredState.result && ShredState.files.length > 0; text: "Clear"; onClicked: ShredState.clear() }
            PsButton {
                visible: !ShredState.deleting && !ShredState.result
                text: ShredState.actionable ? "Delete " + ShredState.actionable : "Delete"
                iconName: "delete_forever"
                kind: "danger"
                enabled: ShredState.canDelete && !confirmBox.visible
                onClicked: confirmBox.open()
            }
        }
    }
}
