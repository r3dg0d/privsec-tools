pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "ui"

// Backend state for the DNS widget. Passive data comes from
// `dnscheck --json status` (no DNS queries). Active checks (latency, leak
// test, DNSSEC verification) send queries and run only when the user
// explicitly confirms them in the panel.
Scope {
    id: root
    readonly property string bin: "@dnscheck@".startsWith("@") ? "dnscheck" : "@dnscheck@"

    property bool shown: false
    property string tab: "overview"
    property var status: null               // `status` document
    property var route: null                // last `route` result
    property var active: ({})               // kind -> last envelope from this session
    property string error: ""
    property string running: ""             // active check currently running
    readonly property bool loading: statusJob.running && !status
    readonly property var dns: status?.dns ?? null
    readonly property var findings: status?.findings ?? []
    readonly property bool attention: !!status?.attention
    readonly property var counts: status?.counts ?? ({})
    readonly property string cardText: !status ? "DNS" : summary === "ok" ? "DNS ok"
        : (counts.configuration_issue ?? 0) > 0 ? "DNS issue" : "DNS: review"
    readonly property string summary: !status ? (statusJob.status === "failed" ? "unavailable" : "unknown")
        : (counts.configuration_issue ?? 0) > 0 ? "issue" : attention ? "attention" : "ok"

    function open() { shown = true; refresh() }
    function refresh() { if (!statusJob.running) statusJob.run([bin, "--json", "status"]) }
    function lookup(domain) {
        const d = String(domain).trim()
        if (!d || routeJob.running) return
        routeJob.run([bin, "--json", "route", d])
    }
    // kind: "latency" | "leaktest" | "dnssec-verify"
    function runActive(kind) {
        if (activeJob.running) return
        running = kind
        activeJob.run([bin, "--json", kind])
    }
    function cancelActive() { activeJob.cancel() }

    PsJob {
        id: statusJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && result?.schema_version === 1 && result?.dns) {
                root.status = result
                root.error = ""
            } else if (s !== "cancelled") {
                root.error = result?.error ? "dnscheck: " + result.error : "DNS status unavailable: " + errorText
            }
        }
    }
    PsJob {
        id: routeJob
        timeoutMs: 15000
        onFinished: s => {
            if (s === "succeeded") root.route = result
            else root.error = "Route lookup failed: " + errorText
        }
    }
    PsJob {
        id: activeJob
        timeoutMs: 90000
        onFinished: s => {
            const k = root.running
            root.running = ""
            if (s === "succeeded" && result?.schema === "privsec.report/v1") {
                const a = Object.assign({}, root.active)
                a[k] = result
                root.active = a
                root.refresh()          // status.verification picks up the stored result
            } else if (s === "cancelled") {
                root.error = k + " cancelled"
            } else {
                root.error = k + " failed: " + errorText
            }
        }
    }
}
