//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-voice against tests/fakes/aivoice.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    property int waits: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/aivoice.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    function has(re) { return calls().split("\n").some(l => re.test(l)) }
    // stay on this step until `cond` holds (bounded)
    function waitFor(cond, what) {
        if (cond) { waits = 0; return true }
        if (++waits > 200) { check("timed out waiting for " + what, false); waits = 0; return true }
        root.step--
        return false
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 760; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; VoiceView { id: view; anchors.fill: parent } }
    }
    Timer {
        interval: 150; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: VoiceState.pollMs = 150; VoiceState.open(); break
            case 1: root.waitFor(!!VoiceState.doctor && VoiceState.voices.length === 1 && VoiceState.projects.length === 1, "initial load"); break
            case 2:
                root.check("not installed: doctor says no active model", !VoiceState.ready && VoiceState.summary === "unavailable")
                root.check("opening reads only local state (no search, no download)", !root.has(/models (search|info|download)/) && !root.has(/jobs submit/))
                root.check("local encoder package listed", VoiceState.packages.length === 1 && VoiceState.packages[0].files[0].can_clone)
                break
            case 3: shot("voice-overview-not-installed"); break

            case 4: root.check("runtime offered first", !VoiceState.runtimeReady && !root.has(/runtime install/)); VoiceState.installRuntime(); break
            case 5: root.waitFor(!VoiceState.job && VoiceState.runtimeReady, "runtime"); break
            case 6: root.check("runtime installs as a job", root.has(/^--json jobs submit -- runtime install --yes$/) && !VoiceState.ready); break
            // ---- models: search, inspect, confirm, download as a job ----
            case 7: VoiceState.tab = "models"; VoiceState.search(""); break
            case 8: root.waitFor(VoiceState.hits.length === 3, "search results"); break
            case 9:
                root.check("search labels publishers", VoiceState.hits.map(h => h.label).join() === "official,llama.cpp,community")
                root.check("licence conflict flagged", VoiceState.hits[2].license_conflict)
                VoiceState.inspect("ggml-org/drama-3-GGUF"); break
            case 10: root.waitFor(!!VoiceState.details, "model details"); break
            case 11:
                root.check("default choice: Q4_K_M + its mmproj", view.backbone().name === "Q4_K_M" && view.mmproj().name === "mmproj-drama-3-BF16")
                root.check("estimate shown before download", (VoiceState.details.estimates.Q4_K_M.verdict ?? "").indexOf("RAM") >= 0)
                root.check("nothing downloaded before confirmation", !root.has(/models download/))
                view.downloadConfirm.open(); break
            case 12:
                root.check("confirmation lists files, publisher and licence", view.downloadConfirm.details.length === 4
                    && view.downloadConfirm.details[0].indexOf("Q4_K_M (20.6 GB)") >= 0 && view.downloadConfirm.details[2].indexOf("Community License") >= 0)
                root.check("download confirmation scrolled into view",
                    view.downloadConfirm.mapToItem(view, 0, 0).y + view.downloadConfirm.height <= view.height)
                shot("voice-models-confirm"); break
            case 13: view.downloadConfirm.confirmed(); break
            case 14: root.waitFor(!!VoiceState.job?.id, "download job"); break
            case 15:
                root.check("download runs as a background job with the chosen files", root.has(/^--json jobs submit -- models download ggml-org\/drama-3-GGUF --yes --use --quant Q4_K_M --mmproj mmproj-drama-3-BF16$/))
                root.check("card shows the running job", VoiceState.cardText.indexOf("Downloading") === 0 && VoiceState.summary === "running")
                shot("voice-models-downloading"); break
            case 16: root.waitFor(!VoiceState.job && VoiceState.ready, "download finished"); break
            case 17:
                root.check("downloaded model is active, without cloning", VoiceState.ready && !VoiceState.canClone && VoiceState.packages.length === 2)
                // community: refused unless allowed in Settings
                VoiceState.inspect("someone/Drama-3-GGUF"); break
            case 18: root.waitFor(VoiceState.details?.id === "someone/Drama-3-GGUF", "community details"); break
            case 19:
                root.check("community details warn", VoiceState.details.notes.some(n => n.indexOf("community") >= 0))
                VoiceState.allowCommunity = false
                VoiceState.download("someone/Drama-3-GGUF", "Q4_K_M", "none"); break
            case 20: root.waitFor(!VoiceState.job, "community refusal"); break
            case 21:
                root.check("community download refused without opt-in", VoiceState.error.indexOf("allow-community") >= 0)
                // switch the decoder to the local encoder package (cloning)
                VoiceState.error = ""
                VoiceState.useModel(VoiceState.active.backbone.package, "", "local--drama3-codec-encoder@cdbe90b47132", "mmproj-drama-3-enc-BF16"); break
            case 22: root.waitFor(VoiceState.canClone, "cloning mmproj active"); break
            case 23:
                root.check("mmproj switched by explicit selection", root.has(/^--json models use ggml-org--drama-3-GGUF@b11e7887a6cc --mmproj-package local--drama3-codec-encoder@cdbe90b47132 --mmproj mmproj-drama-3-enc-BF16$/))
                shot("voice-models"); break
            case 24: VoiceState.loadModel(); break
            case 25: root.waitFor(VoiceState.serverRunning, "model loaded"); break
            case 26: VoiceState.tab = "overview"; break
            case 27:
                root.check("overview: model loaded, cloning ready", VoiceState.summary === "ok" && VoiceState.cardText === "Voice: model loaded")
                shot("voice-overview"); break

            // ---- voices ----
            case 28: VoiceState.tab = "voices"; VoiceState.loadPassages(); break
            case 29: root.waitFor(VoiceState.passages.length === 2, "passages"); break
            case 30:
                VoiceState.recordVoice("Me", 12, 0, "self", ""); break
            case 31: root.waitFor(!VoiceState.recording && !!VoiceState.recordResult, "recording"); break
            case 32:
                root.check("recording sends consent and passage", root.has(/^--json voices record Me --seconds 12 --passage 0 --consent self --progress$/))
                root.check("level meter received levels", VoiceState.recordElapsed > 0)
                break
            case 33: root.waitFor(VoiceState.voices.length === 2, "voice list refreshed"); break
            case 34:
                VoiceState.createVoice("Guest", "/clips/guest.wav", "Hello there.", "permission", "Sam agreed by email"); break
            case 35: root.waitFor(VoiceState.voices.length === 3, "voice created"); break
            case 36:
                root.check("permission voices carry the consent note", root.has(/voices create Guest --audio \/clips\/guest.wav --transcript Hello there. --consent permission --consent-note Sam agreed by email$/))
                VoiceState.setDefaultVoice("Me"); break
            case 37: root.waitFor(VoiceState.defaultVoice === "Me", "default voice"); break
            case 38:
                view.pendingVoiceDelete = "Guest"; view.deleteVoiceConfirm.open(); break
            case 39:
                root.check("delete asks first", view.deleteVoiceConfirm.visible && !root.has(/voices delete/))
                shot("voice-voices"); break
            case 40: view.deleteVoiceConfirm.confirmed(); break
            case 41: root.waitFor(VoiceState.voices.length === 2, "voice deleted"); break
            case 42: VoiceState.previewVoice("Me"); break
            case 43: root.waitFor(!VoiceState.job, "preview job"); break
            case 44: root.check("preview plays through a job", root.has(/jobs submit -- voices preview Me --play$/)); break

            // ---- narration ----
            case 45: VoiceState.tab = "narrate"; VoiceState.openProject("Chapter One"); break
            case 46: root.waitFor(!!VoiceState.project, "project"); break
            case 47:
                root.check("project shows two segments to render", VoiceState.project.summary.missing === 2)
                shot("voice-narration-new"); VoiceState.render(false); break
            case 48: root.waitFor(!!VoiceState.job?.id, "render job"); break
            case 49: shot("voice-narration-rendering"); break
            case 50: root.waitFor(!VoiceState.job && VoiceState.project?.summary?.ready === 2, "render done"); break
            case 51:
                root.check("render ran as a job", root.has(/^--json jobs submit -- narrate render Chapter One$/))
                VoiceState.segment = 2; break
            case 52:
                view.segDir.text = "whispering, scared"
                VoiceState.regen(2, view.segDir.text, ""); break
            case 53: root.waitFor(!VoiceState.job && (VoiceState.project?.segments?.[1]?.takes?.length ?? 0) === 2, "regen done"); break
            case 54:
                root.check("regeneration sends the direction", root.has(/^--json jobs submit -- narrate regen Chapter One 2 --direction whispering, scared$/))
                root.check("new take selected", VoiceState.project.segments[1].selected === 2)
                VoiceState.selectTake(2, 1); break
            case 55: root.waitFor(VoiceState.project?.segments?.[1]?.selected === 1, "take selected"); break
            case 56: shot("voice-narration"); VoiceState.exportLufs = -14; VoiceState.exportProject("/tmp/out/Chapter One.flac"); break
            case 57: root.waitFor(!VoiceState.job, "export"); break
            case 58:
                root.check("export with loudness and subtitles", root.has(/^--json jobs submit -- narrate export Chapter One -o \/tmp\/out\/Chapter One.flac --lufs -14 --force --srt \/tmp\/out\/Chapter One.srt --subtitle-speakers$/))
                root.check("export reported done", VoiceState.notice.indexOf("done") >= 0)
                break

            // ---- remaining sections (screenshot one tick after switching) ----
            case 59: VoiceState.tab = "live"; VoiceState.refreshDevices(); break
            case 60: root.waitFor(VoiceState.devices.length === 3, "devices"); break
            case 61:
                root.check("live needs speech recognition first", !VoiceState.asrReady && !root.has(/^--json live/))
                root.check("own virtual microphone is not offered", VoiceState.inputs.length === 1 && VoiceState.inputs[0].name === "mic_usb")
                shot("voice-live-setup"); break
            case 62: VoiceState.startLive(); break
            case 63: root.check("start refused without recognition", VoiceState.livePhase === "off"); VoiceState.installAsr(); break
            case 64: root.waitFor(!VoiceState.job && VoiceState.asrReady, "recognition installed"); break
            case 65: VoiceState.liveInput = "mic_usb"; VoiceState.liveVoice = "Me"; VoiceState.startLive(); break
            case 66: root.waitFor((VoiceState.heard[0]?.latency ?? null) !== null, "live speech"); break
            case 67:
                root.check("live starts with the chosen microphone and voice", root.has(/^--json live --control --voice Me --input mic_usb$/))
                root.check("dropdowns show the microphone and voice in use", view.micBox.currentText === "USB Microphone" && view.liveVoiceBox.currentText.indexOf("Me ") === 0)
                root.check("card shows the open microphone", VoiceState.cardText === "Voice: LIVE" && VoiceState.liveStatus.level_dbfs === -24)
                break
            case 68: shot("voice-live"); break
            case 69: VoiceState.muteLive(true); break
            case 70: root.waitFor(root.has(/^live< {"cmd":"mute","on":true}$/), "mute command"); break
            case 71: root.check("muted shown", VoiceState.liveMuted && VoiceState.cardText === "Voice: live, muted"); VoiceState.stopLive(); break
            case 72: root.waitFor(VoiceState.livePhase === "off", "live stopped"); break
            case 73: root.check("live stopped cleanly", root.has(/^live< {"cmd":"stop"}$/) && !VoiceState.error); break
            case 74: VoiceState.tab = "narrate"; VoiceState.checkNarration(); break
            case 75: root.waitFor(!VoiceState.job && !!VoiceState.project?.segments?.[1]?.takes?.[0]?.check, "word check"); break
            case 76: root.check("word check flags the misheard take", !VoiceState.project.segments[1].takes[0].check.ok && root.has(/^--json jobs submit -- narrate check Chapter One$/)); break
            case 77: shot("voice-narration-check"); break
            case 78: VoiceState.tab = "performance"; break
            case 79: shot("voice-performance"); break
            case 80: VoiceState.tab = "settings"; break
            case 81: shot("voice-settings"); break
            case 82: VoiceState.unloadModel(); break
            case 83: root.waitFor(!VoiceState.serverRunning, "unloaded"); break
            case 84:
                root.check("unload frees the GPU", root.has(/^--json models unload$/))
                root.check("no external call outside user actions", !root.has(/--allow-community/))
                break
            case 85:
                console.log(root.failures.length ? "qml: FAIL " + root.failures.join("; ") : "qml: PASS")
                running = false
                break
            }
        }
    }
}
