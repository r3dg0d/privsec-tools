pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the network identity widget. Always `--offline`: the
// widget never makes netidentity contact public-IP services. Live updates
// are event-driven via `netidentity --json watch --record`.
Scope {
    id: root
    readonly property string bin: "@netidentity@".startsWith("@") ? "netidentity" : "@netidentity@"

    property bool shown: false
    property string tab: "overview"
    property var status: null
    property var report: null
    property var history: null
    property var compare: null
    property var liveChanges: []           // from the watch stream this session
    property string error: ""
    property string notice: ""
    property bool notifyOnChange: false
    readonly property bool loading: statusJob.running && !status
    readonly property var findings: report?.findings ?? []
    readonly property bool vpnActive: !!status?.vpn?.active
    readonly property string summary: !status ? (statusJob.status === "failed" ? "unavailable" : "unknown")
        : findings.some(f => f.severity === "configuration_issue") ? "issue"
        : findings.some(f => f.severity === "attention_recommended" || f.status !== "observed") ? "attention" : "ok"
    readonly property string cardText: !status ? "Network" : (status.gateway?.egress?.ipv4?.dev ? "via " + status.gateway.egress.ipv4.dev : "Network")

    function open() { shown = true; refresh(); loadHistory() }
    function refresh() {
        if (!statusJob.running) statusJob.run([bin, "--json", "--offline", "status"])
        if (!reportJob.running) reportJob.run([bin, "--json", "--offline", "report"])
    }
    function loadHistory() { if (!historyJob.running) historyJob.run([bin, "--json", "history", "--limit", "30"]) }
    function snapshot(label) {
        if (snapJob.running) return
        notice = "Taking snapshot…"
        const argv = [bin, "--json", "--offline", "snapshot"]
        if (label && String(label).trim()) argv.push("--label", String(label).trim())
        snapJob.run(argv)
    }
    function compareIds(a, b) { if (!compareJob.running) compareJob.run([bin, "--json", "compare", a, b]) }
    function compareLatest() {
        const s = history?.snapshots ?? []
        if (s.length >= 2) compareIds(s[1].id, s[0].id)
    }

    PsJob {
        id: statusJob
        timeoutMs: 45000
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "netidentity.status") { root.status = result; root.error = "" }
            else if (s !== "cancelled") root.error = result?.error?.message ?? ("Status unavailable: " + errorText)
        }
    }
    PsJob {
        id: reportJob
        timeoutMs: 45000
        onFinished: s => { if (s === "succeeded" && result?.schema === "privsec.report/v1") root.report = result }
    }
    PsJob {
        id: historyJob
        onFinished: s => { if (s === "succeeded" && result?.kind === "netidentity.history") root.history = result }
    }
    PsJob {
        id: snapJob
        timeoutMs: 45000
        onFinished: s => {
            root.notice = ""
            if (s === "succeeded") root.loadHistory()
            else if (s !== "cancelled") root.error = result?.error?.message ?? ("Snapshot failed: " + errorText)
        }
    }
    PsJob {
        id: compareJob
        onFinished: s => {
            if (s === "succeeded" && result?.kind === "netidentity.compare") root.compare = result
            else if (s !== "cancelled") root.error = result?.error?.message ?? ("Compare failed: " + errorText)
        }
    }

    // Event-driven monitoring (`ip monitor` inside netidentity); --record
    // keeps the change log that `status`/`history` return.
    Process {
        id: watcher
        running: true
        command: [root.bin, "--json", "watch", "--record"]
        stdout: SplitParser {
            onRead: line => {
                try {
                    const ev = JSON.parse(line)
                    if (ev?.type === "change") {
                        root.liveChanges = [ev].concat(root.liveChanges).slice(0, 50)
                        if (root.notifyOnChange) notifier.send(ev.change)
                        debounce.restart()
                    }
                } catch (e) { }
            }
        }
        onExited: if (!restart.running) restart.start()
    }
    Timer { id: debounce; interval: 1500; onTriggered: root.refresh() }
    Timer {
        id: restart
        property int attempt: 0
        interval: Math.min(60000, 3000 * Math.pow(2, attempt))
        onTriggered: { attempt = Math.min(attempt + 1, 5); watcher.running = true }
    }
    Process {
        id: notifier
        function send(c) {
            if (running) return
            command = ["notify-send", "--app-name=netidentity", "--icon=network-wired",
                       "Network " + (c?.kind ?? "change"), (c?.category ?? "") + ": " + (c?.subject ?? "")]
            running = true
        }
    }
}
