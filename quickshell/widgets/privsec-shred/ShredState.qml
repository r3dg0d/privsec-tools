pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the secure-delete widget (fileshred >= 0.2).
//
// Dropping or adding files only stages them; a read-only preview
// (`delete --preview-json`) is run for the staged list. Deletion happens only
// after the user confirms in the panel, with the preview's confirm token so
// fileshred refuses if any file or setting changed since the preview. Cancel
// sends SIGINT, exactly like Ctrl+C. Paths are always passed after `--`.
// fileshred never claims guaranteed physical erasure and neither does this.
Scope {
    id: root
    readonly property string bin: "@fileshred@".startsWith("@") ? "fileshred" : "@fileshred@"
    readonly property int maxFiles: 256

    property bool shown: false
    property var files: []                 // staged absolute paths
    property string mode: "auto"           // auto | acknowledge | unlink
    property var preview: null
    property string previewFor: ""         // files+mode the preview describes
    property var result: null
    property var progress: ({ index: -1, pass: 0, passes: 0, finished: 0 })
    property string error: ""
    property string notice: ""
    readonly property bool deleting: delProc.running
    readonly property bool previewing: previewJob.running
    readonly property string key: mode + "\n" + files.join("\n")
    readonly property bool previewCurrent: !!preview && previewFor === key && !previewing
    readonly property var doc: result ?? (previewCurrent ? preview : null)
    readonly property int actionable: previewCurrent ? (preview.summary?.actionable ?? 0) : 0
    readonly property int blocked: previewCurrent ? (preview.summary?.blocked ?? 0) : 0
    readonly property bool canDelete: previewCurrent && actionable > 0 && !deleting && !result
    readonly property real progressValue: {
        const n = Math.max(1, actionable)
        const p = progress.passes > 0 ? progress.pass / progress.passes : 0
        return Math.min(1, (progress.finished + (progress.index >= 0 ? p : 0)) / n)
    }
    readonly property string summary: deleting ? "running"
        : result ? ((result.exit_code ?? 0) === 0 ? "ok" : "attention") : "ok"
    readonly property string cardText: deleting ? "Deleting…" : files.length ? files.length + " file(s) staged" : "Secure delete"

    function open() { shown = true }
    function refresh() { schedulePreview() }
    function modeFlags() {
        return mode === "acknowledge" ? ["--i-understand"] : mode === "unlink" ? ["--unlink-only"] : []
    }
    function addFiles(paths) {
        if (deleting) return
        const next = files.slice()
        for (const p of paths) {
            const s = String(p)
            if (s.startsWith("/") && next.indexOf(s) < 0) next.push(s)
        }
        if (next.length > maxFiles) notice = "Only the first " + maxFiles + " files were added."
        files = next.slice(0, maxFiles)
        result = null
        schedulePreview()
    }
    function removeFile(path) {
        if (deleting) return
        files = files.filter(f => f !== path)
        result = null
        schedulePreview()
    }
    function clear() {
        if (deleting) return
        files = []; preview = null; result = null; error = ""; notice = ""
    }
    function setMode(m) {
        if (deleting || mode === m) return
        mode = m; result = null; schedulePreview()
    }
    function schedulePreview() {
        error = ""
        if (files.length === 0) { preview = null; return }
        debounce.restart()
    }
    function runPreview() {
        if (files.length === 0) return
        if (previewJob.running) { debounce.restart(); return }
        previewJob.forKey = key
        previewJob.run([bin, "delete", "--preview-json"].concat(modeFlags(), ["--"], files))
    }
    // Called only from the panel's confirmation step.
    function confirmDelete() {
        if (!canDelete) return
        result = null; error = ""; notice = ""
        progress = { index: -1, pass: 0, passes: 0, finished: 0 }
        delProc.command = [bin, "--json", "delete", "--yes", "--confirm-token", String(preview.confirm_token), "--progress-jsonl"]
            .concat(modeFlags(), ["--"], files)
        delProc.running = true
    }
    function cancel() {
        if (delProc.running) { delProc.cancelRequested = true; delProc.signal(2) }   // SIGINT, like Ctrl+C
    }
    // After a result: drop files that are gone and preview what is left.
    function done() {
        if (!result) return
        const gone = (result.files ?? []).filter(f => f.result?.unlinked === true).map(f => f.path)
        files = files.filter(f => gone.indexOf(f) < 0)
        result = null
        schedulePreview()
    }

    Timer { id: debounce; interval: 250; onTriggered: root.runPreview() }

    PsJob {
        id: previewJob
        property string forKey: ""
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "fileshred.delete" && result?.phase === "preview") {
                root.preview = result
                root.previewFor = forKey
                if (forKey !== root.key) debounce.restart()
            } else if (s !== "cancelled") root.error = "Preview unavailable: " + (errorText || "unexpected output")
        }
    }

    Process {
        id: delProc
        property bool cancelRequested: false
        onStarted: cancelRequested = false
        stdout: StdioCollector { id: delOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }   // warnings are plain text
                const p = Object.assign({}, root.progress)
                if (ev.event === "file_started") { p.index = ev.index; p.pass = 0; p.passes = 0 }
                else if (ev.event === "pass_completed") { p.pass = ev.pass; p.passes = ev.passes }
                else if (ev.event === "file_finished") { p.finished += 1; p.index = -1 }
                root.progress = p
            }
        }
        onExited: (code, status) => {
            let doc = null
            try { doc = JSON.parse(delOut.text) } catch (e) { }
            if (doc?.kind !== "fileshred.delete" || doc?.phase !== "result") {
                root.error = "fileshred did not return a result (exit " + code + "). Re-check the files before trying again."
                root.schedulePreview()
                return
            }
            const s = doc.summary ?? {}
            const notStarted = s.outcomes?.not_started ?? 0
            if (!doc.cancelled && s.files_total > 0 && notStarted === s.files_total) {
                root.notice = "Files or settings changed since the preview, so nothing was deleted. Review the new preview."
                root.preview = null
                root.schedulePreview()
                return
            }
            root.result = doc
            root.notice = doc.cancelled ? "Cancelled. Files not yet finished were left in place." : (doc.message ?? "")
        }
    }
}
