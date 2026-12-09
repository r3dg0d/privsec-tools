pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import "ui"

// Backend state for the browser privacy widget (browserprivacy >= 0.2,
// read-only). Site names and extension host patterns are never requested
// (no --show-sites). Suggestions are generated for review; saving writes a
// new file in Downloads and nothing is ever applied to a browser.
Scope {
    id: root
    readonly property string bin: "@browserprivacy@".startsWith("@") ? "browserprivacy" : "@browserprivacy@"

    property bool shown: false
    property string tab: "checks"
    property var browsers: []
    property var report: null
    property var audit: null               // ProfileAudit for the selected profile
    property var suggestion: null
    property string browserId: ""
    property string profileId: ""
    property string error: ""
    property string notice: ""
    readonly property bool loading: (browsersJob.running || reportJob.running) && !report
    readonly property var browser: browsers.find(b => b.id === browserId) ?? browsers.find(b => b.profile_count > 0) ?? null
    readonly property var profiles: browser?.profiles ?? []
    readonly property var profileSummary: (report?.profiles ?? []).find(p => p.profile?.id === profileId) ?? null
    readonly property var weakTotal: (report?.profiles ?? []).reduce((n, p) => n + (p.weak ?? 0), 0)
    readonly property string summary: !report ? (reportJob.status === "failed" ? "unavailable" : "unknown")
        : (report.findings ?? []).some(f => f.severity === "configuration_issue") ? "issue"
        : weakTotal > 0 || (report.findings ?? []).some(f => f.severity === "attention_recommended") ? "attention" : "ok"
    readonly property string cardText: !report ? "Browsers" : weakTotal > 0 ? weakTotal + " weak browser setting(s)" : "Browsers ok"

    function open() { shown = true; refresh() }
    function refresh() {
        if (!browsersJob.running) browsersJob.run([bin, "--json", "browsers"])
        if (!reportJob.running) reportJob.run([bin, "--json", "report"])
    }
    function selectBrowser(id) {
        browserId = id
        const b = browsers.find(x => x.id === id)
        selectProfile(b?.profiles?.[0]?.id ?? "")
    }
    function selectProfile(id) {
        profileId = id
        audit = null
        suggestion = null
        if (id && !auditJob.running) auditJob.run([bin, "--json", "--profile", id, "audit"])
    }
    function suggest(format) {
        if (!profileId || suggestJob.running) return
        suggestion = null
        suggestJob.run([bin, "--json", "--profile", profileId, "suggest", "--format", format])
    }
    function saveSuggestion() {
        if (!suggestion || saveJob.running) return
        const home = Quickshell.env("HOME") ?? ""
        const ext = suggestion.format === "user-js" ? "user.js" : "policies.json"
        const stamp = new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19)
        const path = home + "/Downloads/browserprivacy-" + profileId.replace(/[^A-Za-z0-9_.-]/g, "_") + "-" + stamp + "-" + ext
        saveJob.target = path
        saveJob.run([bin, "--json", "--profile", profileId, "suggest", "--format", suggestion.format, "-o", path])
    }

    PsJob {
        id: browsersJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result?.browsers)) {
                root.browsers = result.browsers
                if (!root.profileId) {
                    const b = root.browsers.find(x => x.profile_count > 0)
                    if (b) { root.browserId = b.id; root.selectProfile(b.profiles[0].id) }
                }
            } else if (s !== "cancelled") root.error = "Browser list unavailable: " + errorText
        }
    }
    PsJob {
        id: reportJob
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && result?.schema === "privsec.report/v1") root.report = result
            else if (s !== "cancelled") root.error = "Report unavailable: " + errorText
        }
    }
    PsJob {
        id: auditJob
        timeoutMs: 60000
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result)) root.audit = result[0] ?? null
            else if (s !== "cancelled") root.error = "Profile audit unavailable: " + errorText
        }
    }
    PsJob {
        id: suggestJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && result?.schema_version === 1) root.suggestion = result
            else if (s !== "cancelled") root.error = "Suggestions unavailable: " + errorText
        }
    }
    PsJob {
        id: saveJob
        property string target: ""
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && result?.written_to) root.notice = "Saved to " + result.written_to
            else if (s !== "cancelled") root.error = "Could not save: " + (result?.error ?? errorText)
        }
    }
}
