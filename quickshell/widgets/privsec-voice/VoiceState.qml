pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the AI Voice Studio. Everything goes through
// `aivoice --json`. The live session is one long-running `aivoice live`
// process: settings changes are JSON lines on its stdin, status arrives as
// JSON lines on its stdout. Its virtual microphone exists only while that
// process runs; PipeWire removes it when the process ends.
Scope {
    id: root
    readonly property string bin: "@aivoice@".startsWith("@") ? "aivoice" : "@aivoice@"

    property bool shown: false
    property string tab: "live"            // live | models | browse | convert | settings
    property var base: null                // `base status`
    property var models: []                // `list`
    property var devices: []               // `devices`
    property string model: ""              // selected installed model name
    property string inputName: ""
    property string monitorName: ""
    property var live: ({ pitch: 0, index_rate: 0.75, protect: 0.33, gate: -60, input_gain: 0, output_gain: 0, block: 0.25 })
    property var started: null             // "started" event
    property var status: null              // latest "status" event
    property var stopped: null             // "stopped" event
    property bool muted: false
    property bool ptt: false
    property bool talking: false
    property var latency: null             // `latency-test` result
    property var hits: []                  // search results
    property string nextCursor: ""
    property var details: null             // `info`
    property var download: null            // { file, bytes, total }
    property var convertFiles: []
    property var convertResult: null
    property var convertProgress: null
    property string error: ""
    property string notice: ""
    readonly property bool running: liveProc.running
    readonly property bool installing: installProc.running
    readonly property bool converting: convertProc.running
    readonly property bool testing: latencyJob.running
    readonly property var inputs: devices.filter(d => d.kind === "input" && !d.own)
    readonly property var outputs: devices.filter(d => d.kind === "output" && !d.own)
    readonly property var selected: models.find(m => m.name === model) ?? null
    readonly property bool baseReady: !!base?.installed
    readonly property string summary: running ? (muted ? "attention" : "ok") : !base ? (baseJob.status === "failed" ? "unavailable" : "unknown") : "idle"
    readonly property string cardText: running ? (muted ? "Voice: muted" : "Voice: live") : "AI Voice"

    function open() { shown = true; refresh() }
    function refresh() {
        error = ""
        if (!baseJob.running) baseJob.run([bin, "--json", "base", "status"])
        if (!listJob.running) listJob.run([bin, "--json", "list"])
        if (!devJob.running) devJob.run([bin, "--json", "devices"])
    }
    function setLive(key, value) {
        const l = Object.assign({}, live); l[key] = value; live = l
        if (running && key !== "block") send({ cmd: key, value: value })
    }

    // ---- live ----
    function start() {
        if (running || !model || !baseReady) return
        if (!inputName) { error = "Choose a microphone."; return }
        started = null; status = null; stopped = null; error = ""
        let cmd = [bin, "--json", "live", model, "--input", inputName,
                   "--pitch", String(live.pitch), "--index-rate", String(live.index_rate),
                   "--protect", String(live.protect), "--gate", String(live.gate),
                   "--input-gain", String(live.input_gain), "--output-gain", String(live.output_gain),
                   "--block", String(live.block)]
        if (monitorName) cmd.push("--monitor", monitorName)
        if (muted) cmd.push("--muted")
        if (ptt) cmd.push("--push-to-talk")
        liveProc.command = cmd
        liveProc.running = true
    }
    function stop() {
        if (!running) return
        send({ cmd: "stop" })
        stopTimer.restart()
    }
    function send(obj) { if (running) liveProc.write(JSON.stringify(obj) + "\n") }
    function setMuted(on) { muted = on; send({ cmd: "mute", on: on }) }
    function setPtt(on) { ptt = on; send({ cmd: "ptt", on: on }) }
    function setTalking(on) { talking = on; send({ cmd: "talk", on: on }) }
    function measureLatency() {
        if (running || testing || !model) return
        latency = null
        latencyJob.run([bin, "--json", "latency-test", model, "--block", String(live.block)])
    }

    // ---- models ----
    function favorite(m) { mutate(["favorite", m.name, m.favorite ? "off" : "on"]) }
    function remove(m) { mutate(["delete", m.name, "--yes"], () => { if (model === m.name) model = "" }) }   // confirmation in the panel
    function mutate(args, after) { mutateJob.after = after ?? null; mutateJob.run([bin, "--json"].concat(args)) }

    // ---- browse ----
    function search(q, licensedOnly) {
        details = null
        let cmd = [bin, "--json", "search", "--limit", "25"]
        if (licensedOnly) cmd.push("--licensed-only")
        if (q) cmd.push(q)
        searchJob.run(cmd)
    }
    function more() { if (nextCursor) searchJob.run([bin, "--json", "search", "--cursor", nextCursor]) }
    function inspect(id) { details = null; infoJob.run([bin, "--json", "info", id]) }
    // Called only after the panel shows size and licence and the user confirms.
    function install(id, file, index) {
        if (installing) return
        download = null
        let cmd = [bin, "--json", "install", id, "--yes", "--progress"]
        if (file) cmd.push("--file", file)
        if (index) cmd.push("--index", index)
        installProc.command = cmd
        installProc.running = true
    }
    function cancelInstall() { if (installing) installProc.signal(2) }
    function installBase() {
        if (installing) return
        download = null
        installProc.command = [bin, "--json", "base", "install", "--yes", "--progress"]
        installProc.running = true
    }

    // ---- convert ----
    function addFiles(paths) {
        const next = convertFiles.slice()
        for (const p of paths) {
            const s = String(p).replace(/^file:\/\//, "")
            if (s.startsWith("/") && next.indexOf(s) < 0 && next.length < 64) next.push(decodeURIComponent(s))
        }
        convertFiles = next
    }
    function clearFiles() { convertFiles = []; convertResult = null }
    function convert(format) {
        if (converting || !model || !convertFiles.length) return
        convertResult = null; convertProgress = null
        const out = Quickshell.env("HOME") + "/Music/aivoice"
        convertProc.command = [bin, "--json", "convert", model].concat(convertFiles,
            ["--out-dir", out, "--format", format, "--pitch", String(live.pitch),
             "--index-rate", String(live.index_rate), "--protect", String(live.protect), "--progress"])
        convertProc.running = true
    }
    function cancelConvert() { if (converting) convertProc.signal(2) }

    function _err(job, what) {
        const r = job.result
        if (r?.kind === "aivoice.error") return r.message
        return what + ": " + (job.errorText || "unexpected output")
    }

    Timer { id: stopTimer; interval: 4000; onTriggered: if (liveProc.running) liveProc.signal(2) }

    PsJob { id: baseJob; timeoutMs: 15000; onFinished: s => { if (result?.kind === "aivoice.base") root.base = result; else if (s !== "cancelled") root.error = root._err(baseJob, "aivoice unavailable") } }
    PsJob {
        id: listJob
        timeoutMs: 15000
        onFinished: s => {
            if (result?.kind !== "aivoice.models") { if (s !== "cancelled") root.error = root._err(listJob, "Model list unavailable"); return }
            root.models = result.models
            if (!root.model && root.models.length) root.model = (root.models.find(m => m.favorite) ?? root.models[0]).name
        }
    }
    PsJob {
        id: devJob
        timeoutMs: 15000
        onFinished: s => {
            if (result?.kind !== "aivoice.devices") return
            root.devices = result.devices
            if (!root.inputName || !root.devices.some(d => d.name === root.inputName)) root.inputName = result.defaults?.input ?? ""
        }
    }
    PsJob { id: mutateJob; property var after: null; timeoutMs: 15000; onFinished: s => { if (result && result.kind !== "aivoice.error") { const f = after; after = null; listJob.run([root.bin, "--json", "list"]); if (f) f() } else if (s !== "cancelled") root.error = root._err(mutateJob, "Change failed") } }
    PsJob { id: searchJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.search") { root.hits = result.hits; root.nextCursor = result.next_cursor ?? "" } else if (s !== "cancelled") root.error = root._err(searchJob, "Search failed") } }
    PsJob { id: infoJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.details") root.details = result; else if (s !== "cancelled") root.error = root._err(infoJob, "Details unavailable") } }
    PsJob { id: latencyJob; timeoutMs: 120000; onFinished: s => { if (result?.kind === "aivoice.latency") root.latency = result; else if (s !== "cancelled") root.error = root._err(latencyJob, "Latency test failed") } }

    Process {
        id: liveProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.kind === "aivoice.error") { root.error = ev.message; return }
                if (ev.event === "started") root.started = ev
                else if (ev.event === "status") root.status = ev
                else if (ev.event === "settings") { root.muted = ev.muted; root.ptt = ev.push_to_talk; root.talking = ev.talking }
                else if (ev.event === "stopped") root.stopped = ev
            }
        }
        onExited: (code, st) => {
            stopTimer.stop()
            root.status = null
            if (code !== 0 && !root.error) root.error = "The live session ended unexpectedly (exit " + code + ")."
            root.talking = false
        }
    }
    Process {
        id: installProc
        stdout: StdioCollector { id: installOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => { let ev = null; try { ev = JSON.parse(line) } catch (e) { return } if (ev.event === "download") root.download = ev }
        }
        onExited: (code, st) => {
            let doc = null
            try { doc = JSON.parse(installOut.text.trim().split("\n").pop()) } catch (e) { }
            if (doc?.kind === "aivoice.installed") { root.notice = "Installed " + doc.name + " (" + doc.report.architecture + ", " + Math.round(doc.report.sample_rate / 1000) + " kHz)."; root.model = doc.name }
            else if (doc?.kind === "aivoice.base") root.notice = "Base models installed."
            else if (doc?.kind === "aivoice.error") root.error = doc.message
            else root.error = "Install did not finish (exit " + code + ")."
            root.download = null
            root.refresh()
        }
    }
    Process {
        id: convertProc
        stdout: StdioCollector { id: convertOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => { let ev = null; try { ev = JSON.parse(line) } catch (e) { return } if (ev.event === "convert") root.convertProgress = ev }
        }
        onExited: (code, st) => {
            let doc = null
            try { doc = JSON.parse(convertOut.text.trim().split("\n").pop()) } catch (e) { }
            if (doc?.kind === "aivoice.converted") root.convertResult = doc
            else if (doc?.kind === "aivoice.error") root.error = doc.message
            else root.error = "Conversion did not finish (exit " + code + ")."
            root.convertProgress = null
        }
    }
}
