pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the Mullvad VPN widget. Everything shown comes from
// `mullvadctl --json …` or the official `mullvad` CLI; nothing is invented.
// Live updates are event-driven: `mullvadctl --json watch` prints a line on
// every tunnel state change, which triggers a status refresh.
//
// No external network requests are made except "Verify exit", which the
// user triggers explicitly and which is only offered while connected.
Scope {
    id: root

    // Replaced with an absolute store path by the Nix/Home Manager packaging
    // (substituteInPlace @mullvadctl@); falls back to PATH lookup otherwise.
    readonly property string ctl: "@mullvadctl@".startsWith("@") ? "mullvadctl" : "@mullvadctl@"

    property bool shown: false
    property string tab: "relays"          // relays | history | settings

    // ---- data from mullvadctl ----
    property var report: null              // privsec.report/v1 from `status`
    readonly property var tunnel: report?.details?.tunnel ?? null
    readonly property var features: report?.details?.features ?? null
    readonly property bool recoveryPending: !!report?.details?.recovery_pending
    readonly property var findings: (report?.findings ?? []).filter(f => f.severity !== "informational" || f.status !== "observed")
    property string liveState: ""          // from watch events, newest
    readonly property string state: liveState || (tunnel?.state ?? (statusJob.status === "failed" ? "unavailable" : "unknown"))
    readonly property bool connected: state === "connected"
    property var exitCheck: null           // last explicit verification
    property string exitCheckedAt: ""

    property var relays: []
    property var countries: []
    property var history: []
    property var favorites: []

    property string error: ""
    property string notice: ""
    readonly property bool busy: actionJob.running || statusJob.running && !report
    readonly property bool available: !(statusJob.status === "failed" && statusJob.errorText.indexOf("could not start") >= 0)

    // ---- settings (session-local; persisted settings come later) ----
    property bool notifyOnChange: false

    function open() {
        shown = true
        refresh()
        if (!relays.length) loadRelays()
        loadHistory()
    }

    function refresh() { if (!statusJob.running) statusJob.run([root.ctl, "--json", "status"]) }
    function loadRelays() { if (!relayJob.running) relayJob.run([root.ctl, "--json", "relay"]) }
    function loadHistory() { if (!historyJob.running) historyJob.run([root.ctl, "--json", "history", "--limit", "40"]) }
    function loadFavorites() { if (!favJob.running) favJob.run([root.ctl, "--json", "relay", "favorites"]) }

    function _action(argv, label) {
        if (actionJob.running) return
        error = ""
        notice = label
        actionJob.label = label
        actionJob.run(argv)
    }
    function connect() { _action(["mullvad", "connect"], "Connecting…") }
    function disconnect() { _action(["mullvad", "disconnect"], "Disconnecting…") }
    function reconnect() { _action(["mullvad", "reconnect"], "Reconnecting…") }
    // spec: "se", "se got" or a hostname. Tokens become separate argv items.
    function setLocation(spec) {
        const argv = ["mullvad", "relay", "set", "location"].concat(String(spec).trim().split(/\s+/))
        _action(argv, "Switching to " + spec + "…")
    }
    function restoreSession() { _action([root.ctl, "--json", "restore"], "Restoring saved session…") }
    function toggleFavorite(spec) {
        const isFav = favorites.indexOf(spec) >= 0
        favJob.run([root.ctl, "--json", "relay", "favorites", isFav ? "--remove" : "--add", spec])
    }
    function verifyExit() {
        if (!connected || checkJob.running) return
        checkJob.run([root.ctl, "--json", "check"])
    }
    function isFavorite(r) {
        return favorites.indexOf(r.hostname) >= 0 || favorites.indexOf(r.country_code) >= 0
            || favorites.indexOf(r.country_code + " " + r.city_code) >= 0
    }

    PsJob {
        id: statusJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && result?.schema === "privsec.report/v1") {
                root.report = result
                root.liveState = ""
                root.error = ""
            } else if (s !== "cancelled") {
                root.error = result?.schema ? "" : ("Status unavailable: " + errorText)
            }
        }
    }
    PsJob {
        id: relayJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result?.relays)) {
                root.relays = result.relays
                root.countries = result.countries ?? []
                root.loadFavorites()
            } else if (s !== "cancelled") {
                root.error = "Relay list unavailable: " + errorText
            }
        }
    }
    PsJob {
        id: historyJob
        onFinished: s => { if (s === "succeeded") root.history = result?.entries ?? [] }
    }
    PsJob {
        id: favJob
        onFinished: s => {
            if (s === "succeeded" && Array.isArray(result?.locations)) root.favorites = result.locations
            else if (s === "failed") root.error = "Favorites: " + errorText
        }
    }
    PsJob {
        id: checkJob
        timeoutMs: 30000
        onFinished: s => {
            if (s === "succeeded" && result?.schema === "privsec.report/v1") {
                root.report = result
                root.exitCheck = result.details?.exit_check ?? null
                root.exitCheckedAt = new Date().toISOString()
            } else if (s !== "cancelled") {
                root.error = "Exit check failed: " + errorText
            }
        }
    }
    PsJob {
        id: actionJob
        property string label: ""
        expectJson: false
        timeoutMs: 60000
        onFinished: s => {
            root.notice = ""
            if (s !== "succeeded" && s !== "cancelled")
                root.error = label.replace("…", "") + " failed: " + errorText
            root.refresh()
            root.loadHistory()
        }
    }

    // Event-driven updates. Restarts with a back-off if it stops (daemon
    // restart); never polls.
    Process {
        id: watcher
        running: true
        command: [root.ctl, "--json", "watch"].concat(root.notifyOnChange ? ["--notify"] : [])
        stdout: SplitParser {
            onRead: line => {
                try {
                    const ev = JSON.parse(line)
                    if (ev?.status?.state) {
                        root.liveState = ev.status.state
                        refreshDebounce.restart()
                    }
                } catch (e) { /* ignore non-JSON lines */ }
            }
        }
        onExited: (code, status) => { if (!restartTimer.running) restartTimer.start() }
    }
    Timer { id: refreshDebounce; interval: 400; onTriggered: { root.refresh(); root.loadHistory() } }
    Timer {
        id: restartTimer
        property int attempt: 0
        interval: Math.min(60000, 2000 * Math.pow(2, attempt))
        onTriggered: { attempt = Math.min(attempt + 1, 5); watcher.running = true }
    }
    Component.onCompleted: refresh()
}
