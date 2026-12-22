pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "ui"

// Backend state for the Control Center. Everything goes through the
// `privsec` command:
//   privsec --json list      which tools/widgets are installed, versions
//   privsec --json status    what each running widget last saw (IPC only)
//   privsec --json refresh   asks the passive widgets to re-read their tool
//   privsec open <tool>      opens that tool's panel
// Nothing here runs an audit, deletes, changes settings or contacts the
// network; a tool's own panel does that, after its own confirmations.
Scope {
    id: root
    readonly property string bin: "@privsec@".startsWith("@") ? "privsec" : "@privsec@"

    readonly property var catalog: [
        { short: "vpn", icon: "vpn_lock", title: "Mullvad VPN" },
        { short: "dns", icon: "dns", title: "DNS" },
        { short: "net", icon: "lan", title: "Network identity" },
        { short: "mac", icon: "fingerprint", title: "MAC addresses" },
        { short: "browser", icon: "travel_explore", title: "Browser privacy" },
        { short: "opsec", icon: "security", title: "OPSEC audit" },
        { short: "shred", icon: "delete_forever", title: "Secure delete" },
        { short: "meta", icon: "image_search", title: "Metadata studio" },
        { short: "character", icon: "face", title: "Character Studio" },
        { short: "voice", icon: "graphic_eq", title: "AI Voice Studio" }
    ]

    property bool shown: false
    property var tools: ({})        // short -> `list` row
    property var widgets: ({})      // short -> `status` row
    property bool listed: false
    property bool statused: false
    property string error: ""
    property string notice: ""
    property var checkedAt: null
    readonly property bool loading: (listJob.running || statusJob.running) && !listed
    readonly property bool checking: refreshJob.running || settle.running

    readonly property var rows: catalog.map(c => {
        const t = tools[c.short] ?? null
        const w = widgets[c.short] ?? null
        return {
            short: c.short, icon: c.icon, title: c.title,
            exe: t?.name ?? "", version: t?.version ?? "",
            toolInstalled: !!t?.path,
            widgetInstalled: !!t?.widget_installed,
            summary: w?.summary ?? "unknown",
            text: w?.text ?? ""
        }
    })
    // Tools whose widget is installed and reported something.
    readonly property var tracked: rows.filter(r => r.toolInstalled && r.widgetInstalled)
    readonly property int nInstalled: rows.filter(r => r.toolInstalled).length
    readonly property int nIssue: tracked.filter(r => r.summary === "issue").length
    readonly property int nAttention: tracked.filter(r => r.summary === "attention").length
    readonly property int nUnknown: tracked.filter(r => !["ok", "issue", "attention", "running"].includes(r.summary)).length

    // "ok" only when every tracked tool positively said so; anything not yet
    // known keeps the overall state unknown.
    readonly property string summary: !statused ? (statusJob.status === "failed" ? "unavailable" : "unknown")
        : nIssue > 0 ? "issue" : nAttention > 0 ? "attention"
        : tracked.some(r => r.summary === "running") ? "running"
        : tracked.length > 0 && nUnknown === 0 ? "ok" : "unknown"
    readonly property string cardText: summary === "issue" || summary === "attention"
        ? "PrivSec: " + (nIssue + nAttention) + " to review"
        : summary === "ok" ? "PrivSec ok" : "PrivSec"

    function open() { shown = true; refresh() }
    function refresh() {
        if (!listJob.running) listJob.run([bin, "--json", "list"])
        loadStatus()
    }
    function loadStatus() { if (!statusJob.running) statusJob.run([bin, "--json", "status"]) }
    // Ask the passive widgets to re-read their tools, then collect results.
    function checkAll() {
        if (checking) return
        notice = ""
        refreshJob.run([bin, "--json", "refresh"])
    }
    function openTool(short) {
        const r = rows.find(x => x.short === short)
        if (!r || !r.widgetInstalled || openJob.running) return
        error = ""
        openJob.run([bin, "open", short])
    }
    function label(r) {
        if (!r.toolInstalled) return "Not installed"
        if (!r.widgetInstalled) return "No widget"
        switch (r.summary) {
        case "ok": return "OK"
        case "attention": return "Review"
        case "issue": return "Issue"
        case "running": return "Running"
        case "unavailable": return "Unavailable"
        default: return "Not checked"
        }
    }
    function subtitle(r) {
        if (!r.toolInstalled) return "Install " + (r.exe || r.short)
        if (!r.widgetInstalled) return r.exe + (r.version ? " " + r.version : "") + " · CLI only"
        return r.text || (r.exe + (r.version ? " " + r.version : ""))
    }

    PsJob {
        id: listJob
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "privsec.tools") {
                const m = {}
                for (const t of result.tools ?? []) m[t.short] = t
                root.tools = m
                root.listed = true
            } else if (s !== "cancelled") {
                root.error = "privsec list failed: " + errorText
            }
        }
    }
    PsJob {
        id: statusJob
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "privsec.status") {
                const m = {}
                for (const w of result.widgets ?? []) m[w.short] = w
                root.widgets = m
                root.statused = true
                root.checkedAt = new Date()
            } else if (s !== "cancelled") {
                root.error = "privsec status failed: " + errorText
            }
        }
    }
    PsJob {
        id: refreshJob
        timeoutMs: 60000
        onFinished: s => {
            const failed = (result?.widgets ?? []).filter(w => !w.requested)
            if (s !== "succeeded") root.error = "privsec refresh failed: " + errorText
            else if (failed.length > 0) root.notice = "Could not reach: " + failed.map(w => w.short).join(", ")
            settle.restart()
        }
    }
    // Widgets refresh asynchronously; give them a moment before collecting.
    Timer { id: settle; interval: 3000; onTriggered: root.loadStatus() }
    // Keep the overview current while it is visible (IPC only, cheap).
    Timer { interval: 15000; repeat: true; running: root.shown; onTriggered: root.loadStatus() }
    PsJob {
        id: openJob
        expectJson: false
        timeoutMs: 15000
        onFinished: s => {
            if (s === "succeeded") root.shown = false   // the tool's panel takes over
            else root.error = "Could not open: " + errorText
        }
    }
}
