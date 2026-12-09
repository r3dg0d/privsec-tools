pragma Singleton
pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io
import "ui"

// Backend state for the Synthetic Character Studio. Everything goes through
// `fakeperson --json`; the widget never reads API keys. Paid portrait jobs
// run only after the panel's confirmation step, with the cost estimate and
// budget shown, and fakeperson itself refuses anything over the limit.
Scope {
    id: root
    readonly property string bin: "@fakeperson@".startsWith("@") ? "fakeperson" : "@fakeperson@"

    property bool shown: false
    property string tab: "create"            // create | library | portrait | settings
    property var config: null                // `config`
    property var quota: null                 // `quota`
    property var options: null               // `options` (countries, name sets)
    property var characters: []              // `library list`
    property var recent: []                  // ids created by the last Generate
    property string selectedId: ""
    property string filter: ""
    property bool favoritesOnly: false
    property string error: ""
    property string notice: ""
    // Create
    property var createArgs: ({ count: 1, country: "us", name_set: "american", gender: "random",
                                min_age: 19, max_age: 85, seed: "", bio: true, tag: "" })
    // Portrait
    property var models: []
    property string modelQuery: ""
    property string model: ""
    property var modelInfo: null             // `models show`
    property var portraitArgs: ({ size: "", aspect_ratio: "", seed: "", num_images: 1, reference: false })
    property var estimate: null              // `portrait --estimate`
    property var progress: null              // { event, queue_position, elapsed_s }
    property var portraitResult: null
    readonly property bool generating: identityJob.running
    readonly property bool portraitRunning: portraitProc.running
    readonly property bool loading: libraryJob.running && characters.length === 0

    readonly property string dataDir: config?.data_dir ?? ""
    readonly property var selected: characters.find(c => c.id === selectedId) ?? null
    readonly property var visibleCharacters: characters.filter(c =>
        (!favoritesOnly || c.favorite)
        && (!filter || (c.profile.name.full + " " + (c.profile.occupation ?? "") + " " + c.tags.join(" "))
            .toLowerCase().indexOf(filter.toLowerCase()) >= 0))
    readonly property real spent: quota?.fal?.spent ?? 0
    readonly property var limit: quota?.fal?.limit ?? config?.settings?.fal?.spend_limit_usd ?? null
    readonly property var freeLeft: quota?.fng?.identities_free_remaining ?? null
    readonly property bool falReady: (config?.keys_present ?? []).indexOf("FAL_KEY") >= 0
    readonly property bool fngReady: (config?.keys_present ?? []).indexOf("FNG_API_KEY") >= 0

    readonly property string summary: !config ? (configJob.status === "failed" ? "unavailable" : "unknown")
        : portraitRunning || generating ? "running" : "ok"
    readonly property string cardText: !config ? "Characters"
        : characters.length + " character" + (characters.length === 1 ? "" : "s")

    function open() { shown = true; refresh() }
    function refresh() {
        error = ""
        if (!configJob.running) configJob.run([bin, "--json", "config"])
        loadQuota()
        loadLibrary()
    }
    function loadQuota() { if (!quotaJob.running) quotaJob.run([bin, "--json", "quota"]) }
    function loadLibrary() { if (!libraryJob.running) libraryJob.run([bin, "--json", "library", "list"]) }
    function loadOptions() { if (!options && !optionsJob.running) optionsJob.run([bin, "--json", "options"]) }
    function imageUrl(c, p) { return dataDir && c && p ? "file://" + dataDir + "/library/" + c.id + "/" + p.file : "" }
    function thumb(c) { return c && c.portraits.length ? imageUrl(c, c.portraits[c.portraits.length - 1]) : "" }

    // ---- create ----
    function setCreate(key, value) { const a = Object.assign({}, createArgs); a[key] = value; createArgs = a }
    function generate() {
        if (identityJob.running) return
        const a = createArgs
        let cmd = [bin, "--json", "identity", "--save", "-n", String(a.count), "--country", a.country,
                   "--name-set", a.name_set, "--gender", a.gender,
                   "--min-age", String(a.min_age), "--max-age", String(a.max_age)]
        if (!fngReady) cmd.push("--provider", "local")
        if (a.seed) cmd.push("--seed", a.seed)
        if (a.bio) cmd.push("--bio")
        if (a.tag) cmd.push("--tag", a.tag)
        notice = ""; error = ""
        identityJob.run(cmd)
    }
    function discardRecent() {
        recent = recent.filter(id => characters.some(c => c.id === id))
        if (!recent.length) return
        mutate(["library", "delete", recent[0], "--yes"], () => {
            recent = recent.slice(1)
            if (recent.length) discardRecent()
        })
    }

    // ---- library ----
    function select(id) { selectedId = id; estimate = null; portraitResult = null }
    function mutate(args, after) {
        mutateJob.after = after ?? null
        mutateJob.run([bin, "--json"].concat(args))
    }
    function toggleFavorite(c) { mutate(["library", "favorite", c.id, c.favorite ? "off" : "on"]) }
    function addTag(c, t) { if (String(t).trim()) mutate(["library", "tag", c.id, "--add", String(t).trim()]) }
    function removeTag(c, t) { mutate(["library", "tag", c.id, "--remove", t]) }
    function regenerateBio(c) { mutate(["bio", c.id]) }
    function deleteCharacter(c) {      // only from the panel's confirmation step
        mutate(["library", "delete", c.id, "--yes"], () => { if (selectedId === c.id) selectedId = "" })
    }
    function exportLibrary(fmt) {
        const stamp = new Date().toISOString().replace(/[-:]/g, "").replace(/\..*/, "")
        const home = Quickshell.env("HOME")
        const path = home + "/Downloads/fakeperson-" + stamp + "." + fmt
        mutate(["library", "export", "--format", fmt, "-o", path], () => { notice = "Exported to " + path })
    }

    // ---- portrait ----
    function searchModels(q) {
        modelQuery = q
        let cmd = [bin, "--json", "models", "search", "--limit", "30"]
        if (q) cmd.push(q)
        modelsJob.run(cmd)
    }
    function chooseModel(id) {
        model = id; modelInfo = null; estimate = null
        portraitArgs = { size: "", aspect_ratio: "", seed: "", num_images: 1, reference: false }
        modelJob.run([bin, "--json", "models", "show", id])
    }
    function setPortrait(key, value) {
        const a = Object.assign({}, portraitArgs); a[key] = value; portraitArgs = a; estimate = null
    }
    function portraitFlags() {
        const a = portraitArgs
        let f = ["--model", model]
        if (a.size) f.push("--size", a.size)
        if (a.aspect_ratio) f.push("--aspect-ratio", a.aspect_ratio)
        if (String(a.seed).length) f.push("--seed", String(a.seed))
        if (modelInfo?.schema?.params?.some(p => p.name === "num_images")) f.push("--num-images", String(a.num_images))
        if (a.reference) f.push("--reference")
        return f
    }
    function estimatePortrait() {
        if (!selected || !model) return
        estimate = null; error = ""
        estimateJob.run([bin, "--json", "portrait", selected.id].concat(portraitFlags(), ["--estimate"]))
    }
    // Called only from the panel's confirmation step, after an estimate.
    function confirmPortrait() {
        if (!selected || !estimate || portraitProc.running) return
        portraitResult = null; progress = null; error = ""
        portraitProc.command = [bin, "--json", "portrait", selected.id].concat(portraitFlags(), ["--yes", "--progress"])
        portraitProc.running = true
    }
    function cancelPortrait() { if (portraitProc.running) portraitProc.signal(2) }   // SIGINT: fakeperson cancels the fal.ai job

    function _err(job, what) {
        const r = job.result
        if (r?.kind === "fakeperson.error") return r.message
        return what + ": " + (job.errorText || "unexpected output")
    }

    PsJob {
        id: configJob
        timeoutMs: 20000
        onFinished: s => { if (result?.kind === "fakeperson.config") root.config = result; else if (s !== "cancelled") root.error = root._err(configJob, "fakeperson unavailable") }
    }
    PsJob {
        id: quotaJob
        timeoutMs: 30000
        onFinished: s => { if (result?.kind === "fakeperson.quota") root.quota = result }
    }
    PsJob {
        id: libraryJob
        timeoutMs: 30000
        onFinished: s => {
            if (result?.kind === "fakeperson.library") {
                root.characters = result.characters
                if (root.selectedId && !root.characters.some(c => c.id === root.selectedId)) root.selectedId = ""
            } else if (s !== "cancelled") root.error = root._err(libraryJob, "Library unavailable")
        }
    }
    PsJob {
        id: optionsJob
        timeoutMs: 30000
        onFinished: s => { if (result?.kind === "fakeperson.options") root.options = result }
    }
    PsJob {
        id: identityJob
        timeoutMs: 120000
        onFinished: s => {
            if (result?.kind === "fakeperson.identities") {
                root.recent = result.characters.map(c => c.id)
                root.notice = "Saved " + result.count + " fictional profile" + (result.count === 1 ? "" : "s") + " to the library."
                if (result.characters.length) root.selectedId = result.characters[0].id
                root.loadLibrary(); root.loadQuota()
            } else if (s !== "cancelled") root.error = root._err(identityJob, "Generation failed")
        }
    }
    PsJob {
        id: mutateJob
        property var after: null
        timeoutMs: 30000
        onFinished: s => {
            if (result && result.kind !== "fakeperson.error") {
                const f = after; after = null
                root.loadLibrary()
                if (f) f()
            } else if (s !== "cancelled") root.error = root._err(mutateJob, "Change failed")
        }
    }
    PsJob {
        id: modelsJob
        timeoutMs: 30000
        onFinished: s => { if (result?.kind === "fakeperson.models") root.models = result.models; else if (s !== "cancelled") root.error = root._err(modelsJob, "Model search failed") }
    }
    PsJob {
        id: modelJob
        timeoutMs: 30000
        onFinished: s => { if (result?.kind === "fakeperson.model") root.modelInfo = result; else if (s !== "cancelled") root.error = root._err(modelJob, "Model details unavailable") }
    }
    PsJob {
        id: estimateJob
        timeoutMs: 30000
        onFinished: s => { if (result?.kind === "fakeperson.estimate") root.estimate = result; else if (s !== "cancelled") root.error = root._err(estimateJob, "No estimate") }
    }
    Process {
        id: portraitProc
        stdout: StdioCollector { id: portraitOut; waitForEnd: true }
        stderr: SplitParser {
            onRead: line => {
                let ev = null
                try { ev = JSON.parse(line) } catch (e) { return }
                if (ev.event) root.progress = ev
            }
        }
        onExited: (code, status) => {
            let doc = null
            const lines = portraitOut.text.trim().split("\n")
            try { doc = JSON.parse(lines[lines.length - 1]) } catch (e) { }
            if (doc?.kind === "fakeperson.portrait") {
                root.portraitResult = doc
                root.notice = doc.state === "succeeded" ? "Portrait saved." : doc.state === "cancelled"
                    ? (doc.charged === "no" ? "Cancelled before it ran; not charged." : "Cancelled; fal.ai may still charge the started job.")
                    : "Portrait failed: " + (doc.error ?? "unknown error")
            } else if (doc?.kind === "fakeperson.error") root.error = doc.message
            else root.error = "fakeperson returned no result (exit " + code + ")."
            root.progress = null
            root.estimate = null
            root.loadLibrary(); root.loadQuota()
        }
    }
}
