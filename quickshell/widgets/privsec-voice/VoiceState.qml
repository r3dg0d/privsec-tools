pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the AI Voice Studio (Fish Audio Drama 3, fully local).
// Everything goes through `aivoice --json`. Opening the panel only reads local
// state (doctor, models, voices, projects, jobs); Hugging Face is contacted
// only when the user searches. Long work - downloads, renders, exports,
// previews - runs as an `aivoice jobs` background job that is polled here, so
// it survives the panel closing. Downloads and deletions are confirmed in the
// panel first (size, licence and source are shown).
Scope {
    id: root
    readonly property string bin: "@aivoice@".startsWith("@") ? "aivoice" : "@aivoice@"

    property bool shown: false
    property string tab: "overview"   // overview | models | voices | narrate | live | performance | settings

    // ---- data ----
    property var doctor: null
    property var packages: []
    property var active: null
    property var voices: []
    property string defaultVoice: ""
    property var passages: []
    property var projects: []
    property var project: null         // `narrate show`
    property int segment: 0            // selected segment position (1-based), 0 = none
    property var jobs: []
    property var hits: []
    property var details: null         // `models info`
    property var voiceCheck: null

    // ---- background job being followed ----
    property int pollMs: 1000          // shorter in tests
    property var job: null             // { id, label, refresh: [...] }
    property var jobStatus: null
    readonly property bool jobRunning: !!job && (!jobStatus || jobStatus.state === "running")

    // ---- recording ----
    property real level: -90
    property real recordElapsed: 0
    property var recordResult: null
    readonly property bool recording: recordProc.running

    // ---- live (experimental): one `aivoice live --control` process; it stops
    // listening by itself if this process goes away ----
    property var devices: []
    property string liveInput: ""      // "" = system default
    property string liveVoice: ""      // "" = no voice reference (fastest)
    property bool liveMuted: false
    property string livePhase: "off"   // off | loading | on | stopping
    property var liveStatus: null
    property var heard: []             // newest first: { n, text, latency }
    readonly property bool asrReady: !!doctor?.asr?.ready
    readonly property bool asrInstalled: !!doctor?.asr?.installed
    readonly property var inputs: devices.filter(d => d.kind === "input" && !d.own)

    // ---- settings (session) ----
    property bool allowCommunity: false
    property real exportLufs: -16
    property bool exportSubtitles: true

    property string error: ""
    property string notice: ""

    readonly property bool serverRunning: !!doctor?.server?.running
    readonly property bool canClone: !!doctor?.weights?.can_clone
    readonly property bool ready: !!doctor?.ok
    readonly property bool runtimeReady: !!doctor?.runtime
    readonly property real jobProgress: {
        const p = jobStatus?.progress
        if (!p) return -1
        if (p.event === "segment" && p.total) return (p.index + (p.done ? 1 : 0)) / p.total
        if (p.event === "download" && p.total) return p.bytes / p.total
        return -1
    }
    readonly property string summary: livePhase === "on" ? (liveMuted ? "attention" : "ok") : jobRunning ? "running" : error ? "attention" : !doctor ? "unknown"
        : !ready ? "unavailable" : serverRunning ? "ok" : "idle"
    readonly property string cardText: livePhase === "on" ? (liveMuted ? "Voice: live, muted" : "Voice: LIVE") : jobRunning ? (job.label + (jobProgress >= 0 ? " " + Math.round(jobProgress * 100) + "%" : "…"))
        : serverRunning ? "Voice: model loaded" : "AI Voice"

    function open() { shown = true; refresh() }
    function refresh() {
        error = ""
        if (!doctorJob.running) doctorJob.run([bin, "--json", "doctor"])
        if (!modelsJob.running) modelsJob.run([bin, "--json", "models", "list"])
        refreshVoices()
        refreshProjects()
        if (!jobsJob.running) jobsJob.run([bin, "--json", "jobs", "list"])
    }
    function refreshVoices() { if (!voicesJob.running) voicesJob.run([bin, "--json", "voices", "list"]) }
    function refreshProjects() { if (!projectsJob.running) projectsJob.run([bin, "--json", "narrate", "list"]) }

    // A one-shot change; `after` runs when it succeeded.
    function act(args, after, okText) {
        if (actJob.running) { error = "Another change is still running."; return }
        actJob.after = after ?? null
        actJob.okText = okText ?? ""
        actJob.run([bin, "--json"].concat(args))
    }

    // Start a background job and follow it.
    function submit(args, label, refreshList) {
        if (jobRunning) { error = "Wait for “" + job.label + "” to finish (or cancel it)."; return }
        error = ""
        job = { id: "", label: label, refresh: refreshList ?? [] }
        jobStatus = null
        submitJob.run([bin, "--json", "jobs", "submit", "--"].concat(args))
    }
    function cancelJob() { if (job?.id) cancelJobRun.run([bin, "--json", "jobs", "cancel", job.id]) }

    // ---- models ----
    function search(q) { details = null; searchJob.run([bin, "--json", "models", "search"].concat(q ? [q] : [])) }
    function inspect(id) { details = null; infoJob.run([bin, "--json", "models", "info", id]) }
    // Called only after the panel showed size, licence and source and the user confirmed.
    function download(id, quant, mmproj) {
        let args = ["models", "download", id, "--yes", "--use"]
        if (quant) args.push("--quant", quant)
        if (mmproj) args.push("--mmproj", mmproj)
        if (allowCommunity) args.push("--allow-community")
        submit(args, "Downloading " + id.split("/").pop(), ["models", "doctor"])
    }
    function useModel(pkg, quant, mmprojPkg, mmproj) {
        let args = ["models", "use", pkg]
        if (quant) args.push("--quant", quant)
        if (mmprojPkg) args.push("--mmproj-package", mmprojPkg)
        if (mmproj) args.push("--mmproj", mmproj)
        act(args, () => { modelsJob.run([bin, "--json", "models", "list"]); doctorJob.run([bin, "--json", "doctor"]) }, "Active model changed.")
    }
    function installRuntime() { submit(["runtime", "install", "--yes"], "Installing the runtime", ["doctor"]) }
    function loadModel() { if (!serverJob.running) serverJob.run([bin, "--json", "drama3", "start"]) }
    function unloadModel() { act(["models", "unload"], () => doctorJob.run([bin, "--json", "doctor"]), "Model unloaded; GPU memory released.") }
    function removeModel(key) { act(["models", "remove", key, "--yes"], () => modelsJob.run([bin, "--json", "models", "list"]), "Model removed.") }
    function verifyModels() { act(["models", "verify"], null, "All installed files match their published SHA-256.") }

    // ---- voices ----
    function loadPassages() { if (!passages.length) passagesJob.run([bin, "--json", "voices", "passages"]) }
    function checkVoice(path) { voiceCheck = null; checkJob.run([bin, "--json", "voices", "check", "--audio", path]) }
    function createVoice(name, path, transcript, consent, note) {
        let args = ["voices", "create", name, "--audio", path, "--transcript", transcript, "--consent", consent]
        if (note) args.push("--consent-note", note)
        act(args, () => refreshVoices(), "Voice “" + name + "” created.")
    }
    function recordVoice(name, seconds, passage, consent, note) {
        if (recording) return
        recordResult = null; level = -90; recordElapsed = 0; error = ""
        let cmd = [bin, "--json", "voices", "record", name, "--seconds", String(seconds), "--passage", String(passage), "--consent", consent, "--progress"]
        if (note) cmd.push("--consent-note", note)
        recordProc.command = cmd
        recordProc.running = true
    }
    function stopRecording() { if (recording) recordProc.signal(2) }
    function previewVoice(name) { submit(["voices", "preview", name, "--play"], "Preview of " + name, []) }
    function setDefaultVoice(name) { act(name ? ["voices", "use", name] : ["voices", "use", "--none"], () => refreshVoices(), name ? "Default voice: " + name : "No default voice.") }
    function deleteVoice(name) { act(["voices", "delete", name, "--yes"], () => refreshVoices(), "Voice “" + name + "” deleted.") }

    // ---- narration ----
    function openProject(name) { segment = 0; projectJob.run([bin, "--json", "narrate", "show", name]) }
    function reloadProject() { if (project) projectJob.run([bin, "--json", "narrate", "show", project.name]) }
    function newProject(name, scriptPath) {
        act(["narrate", "new", name, "--script", scriptPath], () => { refreshProjects(); openProject(name) }, "Project “" + name + "” created.")
    }
    function render(all) {
        if (!project) return
        submit(["narrate", "render", project.name].concat(all ? ["--all"] : []), "Rendering " + project.name, ["project", "projects"])
    }
    function regen(pos, direction, text) {
        let args = ["narrate", "regen", project.name, String(pos)]
        if (direction !== undefined && direction !== null) args.push("--direction", direction)
        if (text) args.push("--text", text)
        submit(args, "Segment " + pos, ["project"])
    }
    function editSegment(pos, text, direction) {
        let args = ["narrate", "edit", project.name, String(pos)]
        if (text !== undefined && text !== null) args.push("--text", text)
        if (direction !== undefined && direction !== null) args.push("--direction", direction)
        act(args, () => reloadProject(), "Segment " + pos + " changed; render it again.")
    }
    function selectTake(pos, n) { act(["narrate", "select", project.name, String(pos), String(n)], () => reloadProject()) }
    function playTake(pos, n) {
        if (playJob.running) playJob.cancel()
        playJob.run([bin, "--json", "narrate", "play", project.name, String(pos)].concat(n ? ["--take", String(n)] : []))
    }
    function exportProject(path) {
        let args = ["narrate", "export", project.name, "-o", path, "--lufs", String(exportLufs), "--force"]
        if (exportSubtitles) args.push("--srt", path.replace(/\.(wav|flac)$/i, "") + ".srt", "--subtitle-speakers")
        submit(args, "Exporting " + project.name, ["project"])
    }

    function checkNarration() { if (project) submit(["narrate", "check", project.name], "Checking the words", ["project"]) }

    // ---- live ----
    function installAsr() { submit(["asr", "install", "--yes"], "Downloading speech recognition", ["doctor"]) }
    function refreshDevices() { if (!devicesJob.running) devicesJob.run([bin, "--json", "devices"]) }
    function startLive() {
        if (livePhase !== "off" || !asrReady) return
        error = ""; notice = ""; heard = []; liveStatus = null
        let cmd = [bin, "--json", "live", "--control", "--voice", liveVoice || "none"]
        if (liveInput) cmd.push("--input", liveInput)
        if (liveMuted) cmd.push("--muted")
        livePhase = "loading"
        liveProc.command = cmd
        liveProc.running = true
    }
    function stopLive() {
        if (livePhase === "on") liveProc.write(JSON.stringify({ cmd: "stop" }) + "\n")
        else if (livePhase === "loading") liveProc.signal(2)
        else return
        livePhase = "stopping"
        liveKill.restart()
    }
    function muteLive(on) {
        liveMuted = on
        if (livePhase === "on") liveProc.write(JSON.stringify({ cmd: "mute", on: on }) + "\n")
    }

    function _err(job, what) {
        const r = job.result
        if (r?.kind === "aivoice.error") return r.message
        return what + ": " + (job.errorText || "unexpected output")
    }
    function _afterJob() {
        const list = job?.refresh ?? []
        if (list.indexOf("models") >= 0) modelsJob.run([bin, "--json", "models", "list"])
        if (list.indexOf("doctor") >= 0) doctorJob.run([bin, "--json", "doctor"])
        if (list.indexOf("projects") >= 0) refreshProjects()
        if (list.indexOf("project") >= 0) reloadProject()
        jobsJob.run([bin, "--json", "jobs", "list"])
    }

    // ---- jobs ----
    PsJob { id: doctorJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.doctor") root.doctor = result; else if (s !== "cancelled") root.error = root._err(doctorJob, "aivoice unavailable") } }
    PsJob {
        id: modelsJob
        timeoutMs: 30000
        onFinished: s => {
            if (result?.kind !== "aivoice.models.list") { if (s !== "cancelled") root.error = root._err(modelsJob, "Model list unavailable"); return }
            root.packages = result.packages; root.active = result.active
        }
    }
    PsJob { id: voicesJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.voices.list") { root.voices = result.voices; root.defaultVoice = result.default ?? "" } else if (s !== "cancelled") root.error = root._err(voicesJob, "Voices unavailable") } }
    PsJob { id: passagesJob; timeoutMs: 15000; onFinished: s => { if (result?.kind === "aivoice.voices.passages") root.passages = result.passages } }
    PsJob { id: checkJob; timeoutMs: 60000; onFinished: s => { if (result?.kind === "aivoice.voices.check") root.voiceCheck = result; else if (s !== "cancelled") root.error = root._err(checkJob, "Clip check failed") } }
    PsJob { id: projectsJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.narrate.list") root.projects = result.projects } }
    PsJob { id: projectJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.narrate.project") root.project = result; else if (s !== "cancelled") root.error = root._err(projectJob, "Project unavailable") } }
    PsJob { id: jobsJob; timeoutMs: 30000; onFinished: s => { if (result?.kind === "aivoice.jobs.list") root.jobs = result.jobs } }
    PsJob { id: searchJob; timeoutMs: 60000; onFinished: s => { if (result?.kind === "aivoice.models.search") root.hits = result.hits; else if (s !== "cancelled") root.error = root._err(searchJob, "Search failed") } }
    PsJob { id: infoJob; timeoutMs: 60000; onFinished: s => { if (result?.kind === "aivoice.models.info") root.details = result; else if (s !== "cancelled") root.error = root._err(infoJob, "Details unavailable") } }
    PsJob { id: serverJob; timeoutMs: 600000; onFinished: s => { if (result?.kind === "aivoice.drama3.server") { root.notice = "Model loaded on the GPU."; doctorJob.run([root.bin, "--json", "doctor"]) } else if (s !== "cancelled") root.error = root._err(serverJob, "Loading the model failed") } }
    PsJob { id: playJob; timeoutMs: 600000; onFinished: s => { if (s === "failed" && result?.kind === "aivoice.error") root.error = result.message } }
    PsJob {
        id: actJob
        property var after: null
        property string okText: ""
        timeoutMs: 120000
        onFinished: s => {
            if (result && result.kind !== "aivoice.error" && s === "succeeded") {
                const f = after; after = null
                if (okText) root.notice = okText
                if (f) f()
            } else if (s !== "cancelled") root.error = root._err(actJob, "Change failed")
        }
    }
    PsJob {
        id: submitJob
        timeoutMs: 30000
        onFinished: s => {
            if (result?.kind === "aivoice.jobs.status") {
                root.job = Object.assign({}, root.job, { id: result.id })
                root.jobStatus = result
                poll.start()
            } else {
                root.error = root._err(submitJob, "Could not start the job")
                root.job = null
            }
        }
    }
    PsJob {
        id: statusJob
        timeoutMs: 15000
        onFinished: s => {
            if (result?.kind !== "aivoice.jobs.status") return
            root.jobStatus = result
            if (result.state === "running") return
            poll.stop()
            const r = result.result
            if (result.state === "done") root.notice = root.job.label + ": done."
            else if (result.state === "cancelled") root.notice = root.job.label + ": cancelled."
            else root.error = root.job.label + " failed" + (r?.message ? ": " + r.message : ".")
            root._afterJob()
            root.job = null
        }
    }
    PsJob { id: cancelJobRun; timeoutMs: 15000 }
    Timer { id: poll; interval: root.pollMs; repeat: true; onTriggered: if (root.job?.id && !statusJob.running) statusJob.run([root.bin, "--json", "jobs", "status", root.job.id]) }

    PsJob { id: devicesJob; timeoutMs: 15000; onFinished: s => { if (result?.kind === "aivoice.devices") root.devices = result.devices; else if (s !== "cancelled") root.error = root._err(devicesJob, "Microphones unavailable") } }
    Timer { id: liveKill; interval: 6000; onTriggered: if (liveProc.running) liveProc.signal(2) }
    Process {
        id: liveProc
        stdinEnabled: true
        stdout: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.kind === "aivoice.error") root.error = ev.message
                else if (ev.kind === "aivoice.live.stopped") root.notice = "Live stopped" + (ev.latency_s ? " · median delay " + ev.latency_s.median + " s" : "") + "."
                else if (ev.event === "started") { if (root.livePhase === "loading") root.livePhase = "on" }
                else if (ev.event === "status") root.liveStatus = ev
                else if (ev.event === "muted") root.liveMuted = ev.on
                else if (ev.event === "problem") root.error = ev.message
                else if (ev.event === "heard") root.heard = [{ n: ev.n, text: ev.text, latency: null }].concat(root.heard).slice(0, 6)
                else if (ev.event === "speaking") root.heard = root.heard.map(h => h.n === ev.n ? Object.assign({}, h, { latency: ev.latency_s }) : h)
            }
        }
        onExited: (code, st) => {
            liveKill.stop()
            if (code !== 0 && code !== 130 && !root.error) root.error = "Live voice ended unexpectedly (exit " + code + ")."
            root.livePhase = "off"; root.liveStatus = null
            doctorJob.run([root.bin, "--json", "doctor"])
        }
    }

    Process {
        id: recordProc
        stdout: StdioCollector { id: recordOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.event === "level") { root.level = ev.dbfs; root.recordElapsed = ev.t }
            }
        }
        onExited: (code, st) => {
            let doc = null
            try { doc = JSON.parse(recordOut.text.trim().split("\n").pop()) } catch (e) { }
            if (doc?.kind === "aivoice.voices.created") { root.recordResult = doc; root.notice = "Voice “" + doc.name + "” recorded."; root.refreshVoices() }
            else if (doc?.kind === "aivoice.error") root.error = doc.message
            else if (code === 130) root.notice = "Recording stopped."
            else root.error = "Recording did not finish (exit " + code + ")."
            root.level = -90
        }
    }
}
