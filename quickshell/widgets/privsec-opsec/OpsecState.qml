pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the OPSEC audit dashboard (opsec-check >= 0.3).
//
// Opening the panel only reads saved state (`history list`, `history show
// latest`); an audit runs only when the user presses Run. Saving to the
// local history is a visible switch. Acknowledgements apply to observed
// findings only (opsec-check refuses the rest) and take effect from the next
// audit. Unknown evidence is never shown as passing.
Scope {
    id: root
    readonly property string bin: "@opsec-check@".startsWith("@") ? "opsec-check" : "@opsec-check@"

    property bool shown: false
    property string tab: "findings"
    property string filter: "review"      // review | all | acknowledged | unknown
    property bool keepHistory: true
    property bool skipSiblings: false
    property var history: null
    property var report: null             // report on screen
    property string latestId: ""
    property var acks: []
    property bool unsaved: false          // report on screen was not stored
    property string error: ""
    property string notice: ""
    readonly property bool auditing: auditProc.running
    readonly property bool viewingLatest: !!report && (report.operation?.id === latestId || latestId === "")
    readonly property var findings: report?.findings ?? []

    function ackFor(id) { return acks.find(a => a.finding_id === id) ?? null }
    // Active in the report, or added since and not yet applied by an audit.
    function ackState(f) {
        if (f.acknowledgement?.active) return "active"
        if (f.acknowledgement && f.acknowledgement.inactive_reason) return "inactive"
        if (ackFor(f.id) && f.status === "observed") return "pending"
        return ""
    }
    function isAcked(f) { const s = ackState(f); return s === "active" || s === "pending" }
    function sevRank(s) { return ({ informational: 0, attention_recommended: 1, configuration_issue: 2 })[s] ?? 1 }
    readonly property var open_: findings.filter(f => !isAcked(f))
    readonly property int nIssue: open_.filter(f => f.severity === "configuration_issue").length
    readonly property int nAttention: open_.filter(f => f.severity === "attention_recommended").length
    readonly property int nInfo: open_.filter(f => f.severity === "informational").length
    readonly property int nUnknown: findings.filter(f => f.status !== "observed").length
    readonly property int nAcked: findings.length - open_.length
    readonly property var incompleteChecks: (report?.checks ?? []).filter(c => c.state !== "completed" && c.state !== "skipped")
    readonly property var visibleFindings: {
        const fs = findings.filter(f => filter === "all" ? true
            : filter === "acknowledged" ? isAcked(f)
            : filter === "unknown" ? f.status !== "observed"
            : !isAcked(f) && f.severity !== "informational")
        return fs.slice().sort((a, b) => sevRank(b.severity) - sevRank(a.severity))
    }
    readonly property string summary: auditing ? "running" : !report ? "unknown"
        : nIssue ? "issue" : nAttention ? "attention" : "ok"
    readonly property string cardText: auditing ? "Auditing…" : !report ? "No audit yet"
        : nIssue + nAttention ? (nIssue + nAttention) + " to review" : "Nothing to review"

    function open() { shown = true; refresh() }
    function refresh() {
        error = ""
        if (!historyJob.running) historyJob.run([bin, "--json", "history", "list"])
        if (!acksJob.running) acksJob.run([bin, "--json", "ack", "list"])
        if (!showJob.running) { showJob.wantLatest = true; showJob.run([bin, "--json", "history", "show", "latest"]) }
    }
    function view(id) {
        if (showJob.running) return
        showJob.wantLatest = false
        showJob.run([bin, "--json", "history", "show", id])
        tab = "findings"
    }
    function runAudit() {
        if (auditing) return
        error = ""; notice = ""
        auditProc.cancelRequested = false
        auditProc.command = [bin, "--json"].concat(skipSiblings ? ["--dry-run"] : [], ["audit"], keepHistory ? ["--save"] : [])
        auditProc.running = true
    }
    function cancel() { if (auditProc.running) { auditProc.cancelRequested = true; auditProc.signal(2) } }
    function acknowledge(id, note, days) {
        if (mutateJob.running) return
        const argv = [bin, "--json", "ack", "add", id]
        if (note && note.trim()) argv.push("--note=" + note.trim())
        if (days > 0) argv.push("--days=" + days)
        mutateJob.what = "ack"
        mutateJob.run(argv)
    }
    function unacknowledge(id) { if (!mutateJob.running) { mutateJob.what = "unack"; mutateJob.run([bin, "--json", "ack", "remove", id]) } }
    function setBaseline(id) { if (!mutateJob.running) { mutateJob.what = "baseline"; mutateJob.run([bin, "--json", "baseline", "set", id]) } }
    function clearBaseline() { if (!mutateJob.running) { mutateJob.what = "baseline"; mutateJob.run([bin, "--json", "baseline", "clear"]) } }

    PsJob {
        id: historyJob
        timeoutMs: 20000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "opsec-check.history") {
                root.history = result
                root.latestId = result.entries?.[0]?.id ?? ""
            } else if (s !== "cancelled") root.error = "History unavailable: " + errorText
        }
    }
    PsJob {
        id: acksJob
        timeoutMs: 20000
        onFinished: s => { if (s === "succeeded" && Array.isArray(result?.acknowledgements)) root.acks = result.acknowledgements }
    }
    PsJob {
        id: showJob
        property bool wantLatest: true
        timeoutMs: 20000
        onFinished: s => {
            if (s === "succeeded" && result?.schema === "privsec.report/v1") { root.report = result; root.unsaved = false }
            // No saved report yet is normal: the empty state offers Run.
            else if (s === "succeeded" && wantLatest) root.report = null
            else if (s !== "cancelled" && !wantLatest) root.error = "Report unavailable: " + errorText
        }
    }
    PsJob {
        id: mutateJob
        property string what: ""
        timeoutMs: 20000
        onFinished: s => {
            if (s !== "succeeded" || result?.error) {
                root.error = "opsec-check refused: " + (errorText || "see terminal")
                return
            }
            if (what === "ack") root.notice = "Acknowledged. It applies from the next audit."
            root.refresh()
        }
    }

    Process {
        id: auditProc
        property bool cancelRequested: false
        stdout: StdioCollector { id: auditOut; waitForEnd: true }
        stderr: StdioCollector { id: auditErr; waitForEnd: true }
        onExited: (code, status) => {
            let doc = null
            try { doc = JSON.parse(auditOut.text) } catch (e) { }
            if (doc?.schema !== "privsec.report/v1") {
                root.error = cancelRequested ? "Audit cancelled before a report was produced."
                    : "Audit failed (exit " + code + "): " + auditErr.text.trim().split("\n").slice(-2).join(" ")
                return
            }
            root.report = doc
            root.unsaved = !root.keepHistory || code === 1
            root.notice = doc.state === "cancelled" ? "Audit cancelled; results are incomplete."
                : root.keepHistory ? (code === 1 ? "" : "Audit saved to local history.") : "Audit not saved (history switch is off)."
            if (code === 1) root.error = "The report could not be saved: " + auditErr.text.trim().split("\n").slice(-1)[0]
            if (root.keepHistory) { historyJob.run([root.bin, "--json", "history", "list"]) }
        }
    }
}
