pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the metadata studio widget (metaclean >= 0.2).
//
// Dropping files only stages them and runs a read-only `inspect`. Cleaning
// writes `<name>.cleaned.<ext>` beside each original by default (never
// overwrites); replacing originals is an explicit, confirmed choice that
// always keeps a backup (`--no-backup` and `--force` are never passed).
// Backups can be restored after a dry-run and confirmation. Paths follow `--`.
Scope {
    id: root
    readonly property string bin: "@metaclean@".startsWith("@") ? "metaclean" : "@metaclean@"
    readonly property int maxFiles: 256

    property bool shown: false
    property string tab: "files"
    property var files: []
    property var policies: null
    property string policy: ""
    property bool inPlace: false
    property var inspection: null
    property string inspectionFor: ""
    property var scrub: null
    property var progress: ({ index: 0, total: 0 })
    property var backups: null
    property var restorePlan: null
    property var restoreResult: null
    property string error: ""
    property string notice: ""
    readonly property bool cleaning: scrubProc.running
    readonly property bool inspecting: inspectJob.running
    readonly property string key: policy + "\n" + files.join("\n")
    readonly property bool inspectionCurrent: !!inspection && inspectionFor === key && !inspecting
    readonly property int removable: inspectionCurrent ? (inspection.summary?.with_removable_metadata ?? 0) : 0
    readonly property bool canClean: inspectionCurrent && files.length > 0 && !cleaning && !scrub
    readonly property string summary: cleaning ? "running" : scrub ? ((scrub.summary?.failed ?? 0) + (scrub.summary?.partially_cleaned ?? 0) > 0 ? "attention" : "ok") : "ok"
    readonly property string cardText: cleaning ? "Cleaning…" : files.length ? files.length + " file(s) staged" : "Metadata"

    function open() { shown = true; if (!policies && !policiesJob.running) policiesJob.run([bin, "--json", "policies"]) }
    function refresh() { open(); schedule(); if (tab === "backups") loadBackups() }
    function policyArgs() { return policy ? ["-p", policy] : [] }
    function addFiles(paths) {
        if (cleaning) return
        const next = files.slice()
        for (const p of paths) {
            const s = String(p)
            if (s.startsWith("/") && next.indexOf(s) < 0) next.push(s)
        }
        if (next.length > maxFiles) notice = "Only the first " + maxFiles + " files were added."
        files = next.slice(0, maxFiles)
        scrub = null
        schedule()
    }
    function removeFile(path) { if (!cleaning) { files = files.filter(f => f !== path); scrub = null; schedule() } }
    function clear() { if (!cleaning) { files = []; inspection = null; scrub = null; error = ""; notice = "" } }
    function setPolicy(name) { if (!cleaning && name !== policy) { policy = name; scrub = null; schedule() } }
    function schedule() { error = ""; if (files.length) debounce.restart(); else inspection = null }
    function runInspect() {
        if (!files.length) return
        if (inspectJob.running) { debounce.restart(); return }
        inspectJob.forKey = key
        inspectJob.run([bin, "--json", "inspect"].concat(policyArgs(), ["--"], files))
    }
    // Copy mode writes new files only; in-place mode is called from the
    // panel's confirmation step.
    function clean() {
        if (!canClean) return
        error = ""; notice = ""
        progress = { index: 0, total: files.length }
        scrubProc.command = [bin, "--json", "--progress", "scrub"].concat(policyArgs(), inPlace ? ["--in-place"] : [], ["--"], files)
        scrubProc.running = true
    }
    function cancel() { if (scrubProc.running) scrubProc.signal(2) }
    function done() { scrub = null; files = []; inspection = null; notice = "" }

    function loadBackups() { if (!backupsJob.running) backupsJob.run([bin, "--json", "backups", "list", "--verify"]) }
    function planRestore(id) {
        if (restoreJob.running) return
        restorePlan = null; restoreResult = null
        restoreJob.dry = true
        restoreJob.run([bin, "--json", "--dry-run", "backups", "restore", id])
    }
    function confirmRestore() {
        if (!restorePlan || restorePlan.outcome !== "planned" || restoreJob.running) return
        restoreJob.dry = false
        restoreJob.run([bin, "--json", "backups", "restore", restorePlan.id])
    }
    function cancelRestore() { restorePlan = null }

    Timer { id: debounce; interval: 250; onTriggered: root.runInspect() }

    PsJob {
        id: policiesJob
        timeoutMs: 15000
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result?.policies)) {
                root.policies = result
                if (!root.policy) root.policy = result.default ?? ""
            } else if (s !== "cancelled") root.error = "Policies unavailable: " + (result?.error?.message ?? errorText)
        }
    }
    PsJob {
        id: inspectJob
        property string forKey: ""
        timeoutMs: 120000
        onFinished: s => {
            if (s === "succeeded" && result?.schema_version === 2 && Array.isArray(result?.files)) {
                root.inspection = result
                root.inspectionFor = forKey
                if (forKey !== root.key) debounce.restart()
            } else if (s !== "cancelled") root.error = "Inspect failed: " + (result?.error?.message ?? errorText)
        }
    }
    PsJob {
        id: backupsJob
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result?.backups)) root.backups = result
            else if (s !== "cancelled") root.error = "Backups unavailable: " + (result?.error?.message ?? errorText)
        }
    }
    PsJob {
        id: restoreJob
        property bool dry: true
        timeoutMs: 60000
        onFinished: s => {
            if (s !== "succeeded" || !result?.outcome) {
                if (s !== "cancelled") root.error = "Restore failed: " + (result?.error?.message ?? errorText)
                return
            }
            if (dry) { if (result.outcome === "planned") root.restorePlan = result; else root.restoreResult = result }
            else { root.restorePlan = null; root.restoreResult = result; root.loadBackups() }
        }
    }

    Process {
        id: scrubProc
        stdout: StdioCollector { id: scrubOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.event === "progress") root.progress = { index: ev.index, total: ev.total }
            }
        }
        onExited: (code, status) => {
            let doc = null
            try { doc = JSON.parse(scrubOut.text) } catch (e) { }
            if (!Array.isArray(doc?.results)) {
                root.error = doc?.error?.message ?? ("metaclean did not return a result (exit " + code + ")")
                return
            }
            root.scrub = doc
            const s = doc.summary ?? {}
            root.notice = (s.cleaned ?? 0) + " cleaned · " + (s.partially_cleaned ?? 0) + " partial · " + (s.unchanged ?? 0) + " unchanged · " + (s.unsupported ?? 0) + " unsupported · " + (s.failed ?? 0) + " failed" + ((s.cancelled ?? 0) ? " · " + s.cancelled + " cancelled" : "")
            if (doc.results.some(r => r.backup_id)) root.loadBackups()
        }
    }
}
