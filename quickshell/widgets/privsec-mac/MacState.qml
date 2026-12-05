pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "ui"

// Backend state for the MAC address widget (macrandom >= 0.2).
// Read-only data from `list`, `policy show` and `history`. Every change is
// two-step: `--dry-run` preview (exact commands, connections that drop,
// which steps need CAP_NET_ADMIN or polkit) → user confirms → the same
// command with `--yes`. Results are what macrandom read back, never assumed.
Scope {
    id: root
    readonly property string bin: "@macrandom@".startsWith("@") ? "macrandom" : "@macrandom@"

    property bool shown: false
    property string tab: "interfaces"
    property var list: null
    property var policies: null
    property var history: []
    property string selected: ""
    property var plan: null                // last preview
    property var pendingTail: []           // argv tail awaiting confirmation
    property string pendingLabel: ""
    property var result: null              // last result document
    property string error: ""
    readonly property bool busy: actionJob.running || previewJob.running
    readonly property var interfaces: (list?.interfaces ?? [])
    readonly property var visibleInterfaces: interfaces.filter(i => !i.skipped_by_default)
    readonly property var current: interfaces.find(i => i.name === selected) ?? visibleInterfaces[0] ?? null
    readonly property bool needsAttention: interfaces.some(i => i.recovery?.needs_attention)
    readonly property string summary: !list ? (listJob.status === "failed" ? "unavailable" : "unknown")
        : needsAttention ? "issue" : "ok"
    readonly property string cardText: needsAttention ? "MAC: recovery needed"
        : current ? "MAC " + (current.differs_from_permanent ? "randomized" : "original") : "MAC"

    function open() { shown = true; refresh() }
    function refresh() {
        if (!listJob.running) listJob.run([bin, "--json", "list"])
        if (!policyJob.running) policyJob.run([bin, "--json", "policy", "show"])
        if (!historyJob.running) historyJob.run([bin, "--json", "history", "--limit", "30"])
    }
    function preview(tail, label) {
        if (busy) return
        error = ""; result = null; plan = null
        pendingTail = tail; pendingLabel = label
        previewJob.run([bin, "--json", "--dry-run"].concat(tail))
    }
    function confirmPending() {
        if (!pendingTail.length || busy) return
        actionJob.run([bin, "--json", "--yes"].concat(pendingTail))
    }
    function cancelPending() { plan = null; pendingTail = []; pendingLabel = "" }
    function randomize(n) { preview(["randomize", n], "Randomize " + n) }
    function restore(n) { preview(["restore", n], "Restore original MAC on " + n) }
    function restorePermanent(n) { preview(["restore", n, "--permanent"], "Restore hardware MAC on " + n) }
    function setPolicy(policy, device) { preview(["policy", "set", policy, "--device", device], "Set NetworkManager MAC policy '" + policy + "' for " + device) }
    function restorePolicy(device) { preview(["policy", "restore", "--device", device], "Restore NetworkManager MAC policy for " + device) }

    PsJob {
        id: listJob
        timeoutMs: 20000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "interfaces") { root.list = result; root.error = "" }
            else if (s !== "cancelled") root.error = result?.error?.message ?? ("Interface list unavailable: " + errorText)
        }
    }
    PsJob { id: policyJob; timeoutMs: 20000; onFinished: s => { if (s === "succeeded" && result?.kind === "policies") root.policies = result } }
    PsJob { id: historyJob; onFinished: s => { if (s === "succeeded") root.history = result?.entries ?? [] } }
    PsJob {
        id: previewJob
        timeoutMs: 20000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "plan") root.plan = result
            else {
                root.error = result?.error?.message ?? ("Preview failed: " + errorText)
                root.pendingTail = []
            }
        }
    }
    PsJob {
        id: actionJob
        timeoutMs: 120000
        onFinished: s => {
            root.plan = null
            root.pendingTail = []
            if (result?.kind === "result") root.result = result
            else root.error = result?.error ? result.error.message + (result.error.code === "permission_denied"
                ? " — changing a MAC needs CAP_NET_ADMIN; configure macrandom's privilege_helper (see its README)" : "")
                : ("Operation failed: " + errorText)
            root.refresh()
        }
    }
}
