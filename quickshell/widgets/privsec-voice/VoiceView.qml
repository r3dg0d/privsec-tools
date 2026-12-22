pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import "ui"

// AI Voice Studio panel content: Fish Audio Drama 3, fully local (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 760
    property alias downloadConfirm: downloadConfirm
    property alias removeConfirm: removeConfirm
    property alias deleteVoiceConfirm: deleteVoiceConfirm
    property alias voiceName: voiceName
    property alias consentBox: consent
    property alias clipPath: clipPath
    property alias clipText: clipText
    property alias segText: segText
    property alias segDir: segDir
    property alias micBox: micBox
    property alias liveVoiceBox: liveVoiceBox
    property string pendingRemove: ""
    property string pendingVoiceDelete: ""
    property int passage: 0
    readonly property var seg: VoiceState.project && VoiceState.segment > 0 ? VoiceState.project.segments[VoiceState.segment - 1] : null

    function gb(n) { return n ? (n / 1e9).toFixed(1) + " GB" : "–" }
    function sec(v) { return v === null || v === undefined ? "–" : Number(v).toFixed(1) + " s" }
    function statusTone(s) { return s === "ready" ? "ok" : s === "stale" ? "attention" : "unknown" }
    function backbone() { const b = VoiceState.details?.backbones ?? []; return b.find(v => v.name === "Q4_K_M") ?? b[0] ?? null }
    function mmproj() { const m = VoiceState.details?.mmprojs ?? []; return m.find(v => v.can_clone) ?? m[0] ?? null }

    component Row2: RowLayout {
        property string k
        property string v
        Layout.fillWidth: true
        spacing: 10
        PsText { text: parent.k; muted: true; Layout.preferredWidth: 112; font.pixelSize: Ps.textSmall }
        PsText { text: parent.v || "–"; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText }
    }
    component Note: PsText {
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        muted: true
        font.pixelSize: Ps.textSmall
    }
    component Page: ScrollView {
        id: page
        default property alias body: col.data
        contentWidth: availableWidth
        clip: true
        // scroll so that `item` (e.g. a confirmation that just opened) is in view,
        // after the layout has made room for it
        property Item revealing: null
        function reveal(item) { revealing = item; revealTimer.restart() }
        Timer {
            id: revealTimer
            interval: 60
            onTriggered: {
                const item = page.revealing
                if (!item) return
                const y = item.mapToItem(col, 0, 0).y
                const f = page.contentItem
                const maxY = Math.max(0, col.height - page.height)
                if (y + item.height > f.contentY + page.height) f.contentY = Math.min(maxY, y + item.height - page.height + 24)
                if (y < f.contentY) f.contentY = Math.max(0, y - 24)
            }
        }
        ColumnLayout { id: col; width: parent.width; spacing: Ps.gap }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "graphic_eq"
            title: "AI Voice Studio"
            subtitle: "Fish Audio Drama 3 · local · Built with Fish Audio"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Reload"; onClicked: VoiceState.refresh() }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PsStatusChip {
                status: !VoiceState.doctor ? "unknown" : VoiceState.ready ? (VoiceState.serverRunning ? "ok" : "idle") : "unavailable"
                label: !VoiceState.doctor ? "Checking…" : !VoiceState.ready ? "Drama 3 not installed"
                    : VoiceState.serverRunning ? "Model loaded" : "Model loads on demand"
            }
            PsStatusChip {
                visible: VoiceState.ready
                status: VoiceState.canClone ? "ok" : "attention"
                label: VoiceState.canClone ? "Voice cloning ready" : "No cloning (decoder-only mmproj)"
            }
            Item { Layout.fillWidth: true }
        }

        // the background job being followed
        PsCard {
            Layout.fillWidth: true
            visible: !!VoiceState.job
            RowLayout {
                width: parent.width
                spacing: 8
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 4
                    PsText { text: VoiceState.job?.label ?? ""; font.weight: Font.Medium }
                    PsActivity { Layout.fillWidth: true; visible: VoiceState.jobRunning && VoiceState.jobProgress < 0 }
                    PsProgressBar { Layout.fillWidth: true; visible: VoiceState.jobProgress >= 0; value: Math.max(0, VoiceState.jobProgress) }
                }
                PsButton { text: "Cancel"; enabled: !!VoiceState.job?.id; onClicked: VoiceState.cancelJob() }
            }
        }
        PsMessage { Layout.fillWidth: true; visible: VoiceState.error.length > 0; kind: "error"; text: VoiceState.error }
        PsMessage { Layout.fillWidth: true; visible: VoiceState.notice.length > 0 && !VoiceState.error; kind: "success"; text: VoiceState.notice }

        GridLayout {
            Layout.fillWidth: true
            columns: 4
            columnSpacing: 6
            rowSpacing: 6
            Repeater {
                model: [["overview", "Overview"], ["models", "Models"], ["voices", "Voices"], ["narrate", "Narration"],
                        ["live", "Live"], ["performance", "Performance"], ["settings", "Settings"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: VoiceState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: {
                        VoiceState.tab = modelData[0]; VoiceState.notice = ""
                        if (modelData[0] === "voices") VoiceState.loadPassages()
                        if (modelData[0] === "live") VoiceState.refreshDevices()
                    }
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["overview", "models", "voices", "narrate", "live", "performance", "settings"].indexOf(VoiceState.tab)

            // ---- Overview ----
            Page {
                PsSectionHeader { text: "Model"; iconName: "memory" }
                Row2 { k: "Backbone"; v: VoiceState.active?.backbone ? VoiceState.active.backbone.variant + " · " + VoiceState.active.backbone.package : String(VoiceState.doctor?.weights?.model ?? "").split("/").pop() }
                Row2 { k: "Audio decoder"; v: VoiceState.active?.mmproj ? VoiceState.active.mmproj.variant : String(VoiceState.doctor?.weights?.mmproj ?? "").split("/").pop() }
                Row2 { k: "GPU"; v: VoiceState.doctor?.hardware?.gpu ? VoiceState.doctor.hardware.gpu + " · " + (VoiceState.doctor.hardware.vram_free_gb ?? "?") + " GB free" : "no NVIDIA GPU detected" }
                Row2 { k: "Fit"; v: VoiceState.serverRunning ? "loaded" : (VoiceState.doctor?.estimate?.verdict ?? "") }
                RowLayout {
                    spacing: 8
                    PsButton { text: "Load model"; iconName: "play_arrow"; kind: "primary"; enabled: VoiceState.ready && !VoiceState.serverRunning; onClicked: VoiceState.loadModel() }
                    PsButton { text: "Unload"; iconName: "eject"; enabled: VoiceState.serverRunning; onClicked: VoiceState.unloadModel() }
                }
                PsEmptyState {
                    Layout.fillWidth: true
                    visible: !!VoiceState.doctor && !VoiceState.ready
                    iconName: "download"
                    title: "Drama 3 is not installed"
                    text: (VoiceState.runtimeReady ? "" : "1. Install the runtime below.\n2. ") + "Open Models to search Hugging Face and download it. Nothing is downloaded without your confirmation."
                }
                Note { visible: !!VoiceState.doctor && !VoiceState.runtimeReady; text: "The runtime is the official llama.cpp build with its CUDA libraries (about 680 MB from github.com, checked by SHA-256)." }
                PsButton {
                    visible: !!VoiceState.doctor && !VoiceState.runtimeReady
                    text: "Install runtime"; kind: "primary"; iconName: "download"
                    enabled: !VoiceState.jobRunning
                    onClicked: VoiceState.installRuntime()
                }
                Note {
                    visible: VoiceState.ready && !VoiceState.canClone
                    text: "To clone voices and narrate, build the cloning decoder once in a terminal (9.9 GB download, removed afterwards):\nnix run github:r3dg0d/aivoice#cloning-decoder -- --yes"
                }
                PsSectionHeader { text: "Library"; iconName: "library_music" }
                Row2 { k: "Voices"; v: VoiceState.voices.length + (VoiceState.defaultVoice ? " · default: " + VoiceState.defaultVoice : "") }
                Row2 { k: "Projects"; v: String(VoiceState.projects.length) }
                PsSectionHeader { text: "Recent jobs"; iconName: "history" }
                Repeater {
                    model: VoiceState.jobs.slice(0, 5)
                    delegate: Row2 { required property var modelData; k: modelData.state; v: modelData.argv.join(" ") }
                }
                PsText { visible: !VoiceState.jobs.length; muted: true; text: "No background jobs yet." }
                Note { text: "Built with Fish Audio. Drama 3 is licensed under the Fish Audio Community License v1.0: use your own voice or voices whose owners agreed; outputs must not train other speech models." }
            }

            // ---- Models ----
            Page {
                id: modelsPage
                PsSectionHeader { text: "Installed"; iconName: "inventory_2" }
                Repeater {
                    model: VoiceState.packages
                    delegate: PsCard {
                        id: pkgCard
                        required property var modelData
                        Layout.fillWidth: true
                        ColumnLayout {
                            width: parent.width
                            spacing: 4
                            RowLayout {
                                Layout.fillWidth: true
                                PsText { text: pkgCard.modelData.key; font.weight: Font.Medium; Layout.fillWidth: true; elide: Text.ElideMiddle }
                                PsStatusChip { compact: true; status: pkgCard.modelData.label === "community" ? "attention" : "ok"; label: pkgCard.modelData.label }
                            }
                            Repeater {
                                model: pkgCard.modelData.files
                                delegate: RowLayout {
                                    id: fileRow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    PsIcon { icon: fileRow.modelData.active ? "radio_button_checked" : "radio_button_unchecked"; size: 16; color: fileRow.modelData.active ? Ps.primary : Ps.subtext }
                                    PsText { text: fileRow.modelData.role + " · " + fileRow.modelData.variant + (fileRow.modelData.can_clone ? " · can clone" : ""); Layout.fillWidth: true; elide: Text.ElideRight }
                                    PsText { text: view.gb(fileRow.modelData.size); muted: true }
                                    PsButton {
                                        text: "Use"; visible: !fileRow.modelData.active
                                        onClicked: fileRow.modelData.role === "backbone"
                                            ? VoiceState.useModel(pkgCard.modelData.key, fileRow.modelData.variant, "", "")
                                            : VoiceState.useModel(VoiceState.active?.backbone?.package ?? pkgCard.modelData.key, "", pkgCard.modelData.key, fileRow.modelData.variant)
                                    }
                                }
                            }
                            RowLayout {
                                Item { Layout.fillWidth: true }
                                PsButton { text: "Remove"; kind: "danger"; onClicked: { view.pendingRemove = pkgCard.modelData.key; removeConfirm.open() } }
                            }
                        }
                    }
                }
                PsConfirm {
                    id: removeConfirm
                    Layout.fillWidth: true
                    onVisibleChanged: if (visible) modelsPage.reveal(removeConfirm)
                    title: "Delete " + view.pendingRemove + "?"
                    details: ["Its files are deleted from this computer.", "The active model cannot be removed; choose another first."]
                    confirmText: "Delete"
                    onConfirmed: VoiceState.removeModel(view.pendingRemove)
                }
                PsButton { text: "Verify files"; iconName: "verified"; onClicked: VoiceState.verifyModels() }

                PsSectionHeader { text: "Find on Hugging Face"; iconName: "travel_explore" }
                RowLayout {
                    Layout.fillWidth: true
                    PsTextField { id: query; Layout.fillWidth: true; placeholderText: "filter (optional)"; onAccepted: VoiceState.search(text) }
                    PsButton { text: "Search"; kind: "primary"; onClicked: VoiceState.search(query.text) }
                }
                Note { text: "Searching contacts huggingface.co. official = Fish Audio · llama.cpp = ggml-org's conversion · community = anyone else." }
                Repeater {
                    model: VoiceState.hits
                    delegate: PsCard {
                        id: hit
                        required property var modelData
                        Layout.fillWidth: true
                        interactive: hit.modelData.runnable
                        highlighted: VoiceState.details?.id === hit.modelData.id
                        RowLayout {
                            width: parent.width
                            PsStatusChip { compact: true; status: hit.modelData.label === "community" ? "attention" : "ok"; label: hit.modelData.label }
                            PsText { text: hit.modelData.id; Layout.fillWidth: true; elide: Text.ElideMiddle }
                            PsText { visible: hit.modelData.license_conflict; text: "licence conflict"; color: Ps.warning; font.pixelSize: Ps.textSmall }
                            PsText { visible: !hit.modelData.runnable; text: hit.modelData.format; muted: true; font.pixelSize: Ps.textSmall }
                        }
                        TapHandler { enabled: hit.modelData.runnable; onTapped: VoiceState.inspect(hit.modelData.id) }
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !!VoiceState.details
                    spacing: 6
                    PsSectionHeader { text: VoiceState.details?.id ?? "" }
                    Row2 { k: "Publisher"; v: VoiceState.details?.label ?? "" }
                    Row2 { k: "Licence"; v: VoiceState.details?.license ?? "" }
                    Row2 { k: "Backbone"; v: view.backbone() ? view.backbone().name + " · " + view.gb(view.backbone().size) : "none in this repository" }
                    Row2 { k: "Audio decoder"; v: view.mmproj() ? view.mmproj().name + " · " + view.gb(view.mmproj().size) + (view.mmproj().can_clone ? " · can clone" : " · no cloning") : "none in this repository" }
                    Row2 { k: "On this GPU"; v: view.backbone() ? (VoiceState.details?.estimates?.[view.backbone().name]?.verdict ?? "") + " (estimate)" : "" }
                    Repeater { model: VoiceState.details?.notes ?? []; delegate: PsText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; text: "• " + modelData; color: Ps.warning } }
                    PsButton {
                        text: "Download…"; kind: "primary"; iconName: "download"
                        enabled: !VoiceState.jobRunning && (!!view.backbone() || !!view.mmproj()) && (VoiceState.details?.label !== "community" || VoiceState.allowCommunity)
                        onClicked: downloadConfirm.open()
                    }
                    Note { visible: VoiceState.details?.label === "community" && !VoiceState.allowCommunity; text: "Community uploads can be allowed in Settings." }
                }
                PsConfirm {
                    id: downloadConfirm
                    Layout.fillWidth: true
                    onVisibleChanged: if (visible) modelsPage.reveal(downloadConfirm)
                    destructive: false
                    title: "Download from " + (VoiceState.details?.id ?? "") + "?"
                    details: [
                        "Files: " + [view.backbone(), view.mmproj()].filter(x => x).map(x => x.name + " (" + view.gb(x.size) + ")").join(", "),
                        "Publisher: " + (VoiceState.details?.label ?? "") + " · revision " + String(VoiceState.details?.revision ?? "").slice(0, 12),
                        "Licence: " + (VoiceState.details?.license ?? ""),
                        "Checked by SHA-256, resumable, then made the active model."
                    ]
                    confirmText: "Download"
                    onConfirmed: VoiceState.download(VoiceState.details.id, view.backbone()?.name ?? "none", view.mmproj()?.name ?? "none")
                }
            }

            // ---- Voices ----
            Page {
                id: voicesPage
                PsSectionHeader { text: "Your voices"; iconName: "record_voice_over" }
                PsEmptyState { Layout.fillWidth: true; visible: !VoiceState.voices.length; iconName: "mic"; title: "No voices yet"; text: "Record yourself or add a clip below." }
                Repeater {
                    model: VoiceState.voices
                    delegate: PsCard {
                        id: vcard
                        required property var modelData
                        Layout.fillWidth: true
                        highlighted: vcard.modelData.name === VoiceState.defaultVoice
                        RowLayout {
                            width: parent.width
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.preferredWidth: 1
                                spacing: 2
                                PsText { Layout.fillWidth: true; elide: Text.ElideRight; text: vcard.modelData.name + (vcard.modelData.name === VoiceState.defaultVoice ? " · default" : ""); font.weight: Font.Medium }
                                PsText { Layout.fillWidth: true; elide: Text.ElideRight; text: view.sec(vcard.modelData.reference.duration_s) + " reference · consent: " + vcard.modelData.consent.basis; muted: true; font.pixelSize: Ps.textSmall }
                            }
                            PsIconButton { iconName: "play_arrow"; label: "Preview " + vcard.modelData.name; enabled: !VoiceState.jobRunning && VoiceState.canClone; onClicked: VoiceState.previewVoice(vcard.modelData.name) }
                            PsIconButton { iconName: "star"; label: "Default voice"; onClicked: VoiceState.setDefaultVoice(vcard.modelData.name === VoiceState.defaultVoice ? "" : vcard.modelData.name) }
                            PsIconButton { iconName: "delete"; label: "Delete " + vcard.modelData.name; onClicked: { view.pendingVoiceDelete = vcard.modelData.name; deleteVoiceConfirm.open() } }
                        }
                    }
                }
                PsConfirm {
                    id: deleteVoiceConfirm
                    Layout.fillWidth: true
                    onVisibleChanged: if (visible) voicesPage.reveal(deleteVoiceConfirm)
                    title: "Delete the voice “" + view.pendingVoiceDelete + "”?"
                    details: ["Its recording and consent record are deleted from this computer."]
                    confirmText: "Delete"
                    onConfirmed: VoiceState.deleteVoice(view.pendingVoiceDelete)
                }

                PsSectionHeader { text: "New voice"; iconName: "add" }
                PsTextField { id: voiceName; Layout.fillWidth: true; placeholderText: "Name" }
                RowLayout {
                    Layout.fillWidth: true
                    PsText { text: "Consent"; muted: true }
                    PsDropdown { id: consent; Layout.fillWidth: true; label: "Consent"; model: ["self", "permission", "synthetic"] }
                }
                Note {
                    text: consent.currentText === "self" ? "This is my own voice."
                        : consent.currentText === "permission" ? "The speaker agreed: say who, when and how."
                        : "A generated voice that belongs to no real person."
                }
                PsTextField { id: consentNote; Layout.fillWidth: true; visible: consent.currentText === "permission"; placeholderText: "Who agreed, when and how" }

                PsText { text: "Record yourself reading this aloud:"; font.weight: Font.Medium }
                PsCard {
                    Layout.fillWidth: true
                    PsText { width: parent.width; wrapMode: Text.Wrap; text: VoiceState.passages[view.passage] ?? "…" }
                }
                RowLayout {
                    PsButton { text: "Other text"; onClicked: view.passage = (view.passage + 1) % Math.max(1, VoiceState.passages.length) }
                    PsButton {
                        text: VoiceState.recording ? "Stop" : "Record 12 s"
                        kind: VoiceState.recording ? "danger" : "primary"
                        iconName: VoiceState.recording ? "stop" : "mic"
                        enabled: VoiceState.recording || (voiceName.text.trim().length > 0 && (consent.currentText !== "permission" || consentNote.text.trim().length > 0))
                        onClicked: VoiceState.recording ? VoiceState.stopRecording()
                            : VoiceState.recordVoice(voiceName.text.trim(), 12, view.passage, consent.currentText, consentNote.text.trim())
                    }
                }
                PsLevelMeter { Layout.fillWidth: true; visible: VoiceState.recording; level: VoiceState.level; label: "Microphone · " + VoiceState.recordElapsed.toFixed(1) + " s" }

                PsText { text: "…or use a clip and its exact transcript:"; font.weight: Font.Medium }
                PsTextField { id: clipPath; Layout.fillWidth: true; placeholderText: "/path/to/clip.wav" }
                PsTextField { id: clipText; Layout.fillWidth: true; placeholderText: "Exactly what is said in the clip" }
                RowLayout {
                    PsButton { text: "Check clip"; enabled: clipPath.text.trim().length > 0; onClicked: VoiceState.checkVoice(clipPath.text.trim()) }
                    PsButton {
                        text: "Create voice"; kind: "primary"
                        enabled: voiceName.text.trim().length > 0 && clipPath.text.trim().length > 0 && clipText.text.trim().length > 0
                            && (consent.currentText !== "permission" || consentNote.text.trim().length > 0)
                        onClicked: VoiceState.createVoice(voiceName.text.trim(), clipPath.text.trim(), clipText.text.trim(), consent.currentText, consentNote.text.trim())
                    }
                }
                PsText {
                    Layout.fillWidth: true; wrapMode: Text.Wrap; visible: !!VoiceState.voiceCheck
                    text: VoiceState.voiceCheck ? view.sec(VoiceState.voiceCheck.duration_s) + " of speech, " + Math.round(VoiceState.voiceCheck.snr_db) + " dB above the noise"
                        + (VoiceState.voiceCheck.warnings.length ? "\n" + VoiceState.voiceCheck.warnings.join("\n") : " · looks good") : ""
                }
                Note { text: "8-12 seconds of clean speech works best. Voices stay on this computer." }
            }

            // ---- Narration ----
            Page {
                PsSectionHeader { text: "Projects"; iconName: "menu_book" }
                Repeater {
                    model: VoiceState.projects
                    delegate: PsCard {
                        id: pcard
                        required property var modelData
                        Layout.fillWidth: true
                        interactive: true
                        highlighted: VoiceState.project?.name === pcard.modelData.name
                        RowLayout {
                            width: parent.width
                            PsText { text: pcard.modelData.name; font.weight: Font.Medium; Layout.fillWidth: true }
                            PsText { text: pcard.modelData.ready + "/" + pcard.modelData.segments + " ready · " + Math.round(pcard.modelData.duration_s) + " s"; muted: true }
                        }
                        TapHandler { onTapped: VoiceState.openProject(pcard.modelData.name) }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    PsTextField { id: projName; Layout.preferredWidth: 130; placeholderText: "New project" }
                    PsTextField { id: projScript; Layout.fillWidth: true; placeholderText: "/path/to/script.txt" }
                    PsButton { text: "Create"; enabled: projName.text.trim().length > 0 && projScript.text.trim().length > 0; onClicked: VoiceState.newProject(projName.text.trim(), projScript.text.trim()) }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !!VoiceState.project
                    spacing: 6
                    PsSectionHeader { text: VoiceState.project?.name ?? "" }
                    RowLayout {
                        Layout.fillWidth: true
                        PsStatusChip { compact: true; status: "ok"; label: (VoiceState.project?.summary?.ready ?? 0) + " ready" }
                        PsStatusChip { compact: true; status: "attention"; label: (VoiceState.project?.summary?.stale ?? 0) + " changed"; visible: (VoiceState.project?.summary?.stale ?? 0) > 0 }
                        PsStatusChip { compact: true; status: "unknown"; label: (VoiceState.project?.summary?.missing ?? 0) + " to render"; visible: (VoiceState.project?.summary?.missing ?? 0) > 0 }
                        Item { Layout.fillWidth: true }
                        PsButton {
                            text: "Check words"; iconName: "hearing"
                            visible: VoiceState.asrReady
                            enabled: !VoiceState.jobRunning && (VoiceState.project?.summary?.ready ?? 0) > 0
                            onClicked: VoiceState.checkNarration()
                        }
                        PsButton {
                            text: "Render"; kind: "primary"; iconName: "play_circle"
                            enabled: !VoiceState.jobRunning && VoiceState.canClone && ((VoiceState.project?.summary?.stale ?? 0) + (VoiceState.project?.summary?.missing ?? 0)) > 0
                            onClicked: VoiceState.render(false)
                        }
                    }
                    Repeater {
                        model: VoiceState.project?.segments ?? []
                        delegate: PsCard {
                            id: scard
                            required property var modelData
                            Layout.fillWidth: true
                            interactive: true
                            highlighted: VoiceState.segment === scard.modelData.position
                            RowLayout {
                                width: parent.width
                                PsStatusChip { compact: true; status: view.statusTone(scard.modelData.status); label: String(scard.modelData.position) }
                                PsText { text: "spk " + scard.modelData.speaker; muted: true; font.pixelSize: Ps.textSmall }
                                readonly property var check: (scard.modelData.takes.find(t => t.n === scard.modelData.selected) ?? {}).check
                                PsIcon { visible: !!parent.check; icon: parent.check?.ok ? "check" : "hearing"; size: 16; color: parent.check?.ok ? Ps.success : Ps.warning }
                                PsText { Layout.fillWidth: true; elide: Text.ElideRight; text: (scard.modelData.direction ? "[" + scard.modelData.direction + "] " : "") + scard.modelData.text }
                            }
                            TapHandler { onTapped: VoiceState.segment = scard.modelData.position }
                        }
                    }
                    PsCard {
                        Layout.fillWidth: true
                        visible: !!view.seg
                        ColumnLayout {
                            width: parent.width
                            spacing: 6
                            PsText { text: "Segment " + VoiceState.segment + " · " + (view.seg?.status ?? ""); font.weight: Font.Medium }
                            PsTextField { id: segText; Layout.fillWidth: true; text: view.seg?.text ?? ""; label: "Segment text" }
                            PsTextField { id: segDir; Layout.fillWidth: true; text: view.seg?.direction ?? ""; placeholderText: "Direction, e.g. quietly, with dread"; label: "Direction" }
                            RowLayout {
                                PsButton {
                                    text: "New take"; kind: "primary"; enabled: !VoiceState.jobRunning && VoiceState.canClone
                                    onClicked: VoiceState.regen(VoiceState.segment, segDir.text, segText.text !== view.seg.text ? segText.text : "")
                                }
                                PsButton {
                                    text: "Save text"
                                    enabled: segText.text !== (view.seg?.text ?? "") || segDir.text !== (view.seg?.direction ?? "")
                                    onClicked: VoiceState.editSegment(VoiceState.segment, segText.text, segDir.text)
                                }
                            }
                            Note { text: "Inline: [sighs] [laughs] [pause] at a word, <whisper>…</whisper> for a span." }
                            PsText {
                                readonly property var check: (view.seg?.takes ?? []).find(t => t.n === view.seg.selected)?.check
                                Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText
                                visible: !!check && !check.ok
                                color: Ps.warning
                                text: "Listen to this take. Heard: " + (check?.heard ?? "")
                            }
                            Repeater {
                                model: view.seg?.takes ?? []
                                delegate: RowLayout {
                                    id: trow
                                    required property var modelData
                                    Layout.fillWidth: true
                                    PsIcon { icon: trow.modelData.n === view.seg.selected ? "radio_button_checked" : "radio_button_unchecked"; size: 16; color: Ps.primary }
                                    PsText { text: "Take " + trow.modelData.n + " · " + view.sec(trow.modelData.duration_s) + " · " + trow.modelData.voice; Layout.fillWidth: true; elide: Text.ElideRight }
                                    PsIconButton { iconName: "play_arrow"; label: "Play take " + trow.modelData.n; onClicked: VoiceState.playTake(VoiceState.segment, trow.modelData.n) }
                                    PsButton { text: "Use"; visible: trow.modelData.n !== view.seg.selected; onClicked: VoiceState.selectTake(VoiceState.segment, trow.modelData.n) }
                                }
                            }
                        }
                    }
                    PsSectionHeader { text: "Export"; iconName: "ios_share" }
                    RowLayout {
                        Layout.fillWidth: true
                        PsTextField { id: exportPath; Layout.fillWidth: true; text: VoiceState.project ? "~/Music/" + VoiceState.project.name + ".flac" : "" }
                        PsButton {
                            text: "Export"; kind: "primary"
                            enabled: !VoiceState.jobRunning && (VoiceState.project?.summary?.ready ?? 0) === (VoiceState.project?.summary?.segments ?? -1)
                            onClicked: VoiceState.exportProject(exportPath.text.replace(/^~/, Quickshell.env("HOME")))
                        }
                    }
                    Note { text: VoiceState.exportLufs + " LUFS, true peak −1 dBTP" + (VoiceState.exportSubtitles ? ", with .srt subtitles" : "") + " (change in Settings)" }
                }
            }

            // ---- Live ----
            Page {
                PsSectionHeader { text: "Live voice (experimental)"; iconName: "mic" }
                Note { text: "Speak, then pause: your words are recognised and Drama 3 says them into the “AI Voice microphone”, which other apps can select. Expect 1-3 seconds of delay. Only the words carry over, not your tone, laughter or timing." }
                PsMessage {
                    Layout.fillWidth: true
                    visible: !!VoiceState.doctor && !VoiceState.asrReady
                    kind: "info"
                    title: "Speech recognition needed"
                    text: VoiceState.asrInstalled ? "The sherpa-onnx runtime is missing from this aivoice installation."
                        : "NVIDIA Parakeet (CC-BY-4.0) and Silero VAD (MIT), 674 MB from huggingface.co, checked by SHA-256. It runs on the CPU."
                }
                PsButton {
                    visible: !!VoiceState.doctor && !VoiceState.asrInstalled
                    text: "Download 674 MB"; kind: "primary"; iconName: "download"
                    enabled: !VoiceState.jobRunning
                    onClicked: VoiceState.installAsr()
                }
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Microphone"
                    PsDropdown {
                        id: micBox
                        label: "Microphone"
                        implicitWidth: 260
                        enabled: VoiceState.livePhase === "off"
                        model: ["System default"].concat(VoiceState.inputs.map(d => d.description))
                        // always show what is really selected, also after the panel was reopened
                        currentIndex: Math.max(0, 1 + VoiceState.inputs.findIndex(d => d.name === VoiceState.liveInput))
                        onActivated: i => VoiceState.liveInput = i > 0 ? VoiceState.inputs[i - 1].name : ""
                    }
                }
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Voice"
                    description: "Shorter references answer faster"
                    PsDropdown {
                        id: liveVoiceBox
                        label: "Live voice"
                        implicitWidth: 260
                        enabled: VoiceState.livePhase === "off"
                        model: ["No voice (varies, fastest)"].concat(VoiceState.canClone ? VoiceState.voices.map(v => v.name + " · " + view.sec(v.reference.duration_s)) : [])
                        currentIndex: Math.max(0, 1 + VoiceState.voices.findIndex(v => v.name === VoiceState.liveVoice))
                        onActivated: i => VoiceState.liveVoice = i > 0 ? VoiceState.voices[i - 1].name : ""
                    }
                }
                RowLayout {
                    spacing: 8
                    PsButton {
                        text: VoiceState.livePhase === "off" ? "Start live" : VoiceState.livePhase === "loading" ? "Cancel loading" : VoiceState.livePhase === "stopping" ? "Stopping…" : "Stop"
                        iconName: VoiceState.livePhase === "off" ? "mic" : "stop"
                        kind: VoiceState.livePhase === "off" ? "primary" : "danger"
                        enabled: VoiceState.livePhase === "off" ? VoiceState.ready && VoiceState.asrReady : VoiceState.livePhase !== "stopping"
                        onClicked: VoiceState.livePhase === "off" ? VoiceState.startLive() : VoiceState.stopLive()
                    }
                    PsButton {
                        text: VoiceState.liveMuted ? "Unmute" : "Mute"
                        iconName: VoiceState.liveMuted ? "mic" : "mic_off"
                        onClicked: VoiceState.muteLive(!VoiceState.liveMuted)
                    }
                    PsStatusChip {
                        status: VoiceState.livePhase === "on" ? (VoiceState.liveMuted ? "attention" : "ok") : VoiceState.livePhase === "off" ? "idle" : "busy"
                        label: VoiceState.livePhase === "off" ? "Microphone off" : VoiceState.livePhase === "loading" ? "Loading the model…"
                            : VoiceState.livePhase === "stopping" ? "Stopping…" : VoiceState.liveMuted ? "Muted"
                            : (VoiceState.liveStatus?.speaking_s ?? 0) > 0 ? "Speaking" : VoiceState.liveStatus?.listening ? "Hearing you" : "Listening"
                    }
                }
                PsLevelMeter { Layout.fillWidth: true; visible: VoiceState.livePhase === "on"; level: VoiceState.liveStatus?.level_dbfs ?? -90; label: "Microphone" }
                PsSectionHeader { visible: VoiceState.heard.length > 0; text: "Heard"; iconName: "hearing" }
                Repeater {
                    model: VoiceState.heard
                    delegate: RowLayout {
                        id: hrow
                        required property var modelData
                        Layout.fillWidth: true
                        PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText; text: hrow.modelData.text }
                        PsText { muted: true; font.pixelSize: Ps.textSmall; text: hrow.modelData.latency === null ? "…" : view.sec(hrow.modelData.latency) }
                    }
                }
                Note { text: "Processed in memory on this computer and never saved. Closing this panel does not stop live; the widget button shows LIVE while the microphone is on." }
            }

            // ---- Performance ----
            Page {
                PsSectionHeader { text: "Hardware"; iconName: "speed" }
                GridLayout {
                    Layout.fillWidth: true
                    columns: 2
                    columnSpacing: 10
                    rowSpacing: 10
                    PsMetric { Layout.fillWidth: true; label: "VRAM free"; value: String(VoiceState.doctor?.hardware?.vram_free_gb ?? ""); unit: "GB"; available: (VoiceState.doctor?.hardware?.vram_free_gb ?? null) !== null; unavailableReason: "no NVIDIA GPU" }
                    PsMetric { Layout.fillWidth: true; label: "RAM available"; value: String(VoiceState.doctor?.hardware?.ram_available_gb ?? ""); unit: "GB"; available: (VoiceState.doctor?.hardware?.ram_available_gb ?? null) !== null }
                    PsMetric { Layout.fillWidth: true; label: "Weights on GPU"; value: String(VoiceState.doctor?.estimate?.weights_on_gpu_gb ?? ""); unit: "GB"; caption: "estimate"; available: (VoiceState.doctor?.estimate?.weights_on_gpu_gb ?? null) !== null; unavailableReason: VoiceState.serverRunning ? "model loaded" : "no estimate" }
                    PsMetric { Layout.fillWidth: true; label: "Experts in RAM"; value: String(VoiceState.doctor?.estimate?.experts_in_ram_gb ?? ""); unit: "GB"; caption: "estimate"; available: (VoiceState.doctor?.estimate?.experts_in_ram_gb ?? null) !== null; unavailableReason: VoiceState.serverRunning ? "model loaded" : "no estimate" }
                }
                PsSectionHeader { text: "Recent renders"; iconName: "timer" }
                Repeater {
                    model: (VoiceState.project?.segments ?? []).filter(s => s.takes.length).slice(-6)
                    delegate: Row2 {
                        required property var modelData
                        readonly property var t: modelData.takes[modelData.takes.length - 1]
                        k: "Segment " + modelData.position
                        v: view.sec(t.duration_s) + " in " + view.sec(t.seconds) + " · first audio " + view.sec(t.ttfa_s) + " · RTF " + (t.seconds / Math.max(0.01, t.duration_s)).toFixed(2)
                    }
                }
                PsText { visible: !VoiceState.project; muted: true; text: "Open a narration project to see its render timings." }
            }

            // ---- Settings ----
            Page {
                PsSectionHeader { text: "Export"; iconName: "tune" }
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Loudness"
                    description: "-16 LUFS podcasts, -14 YouTube, -23 broadcast"
                    PsDropdown { label: "Loudness"; model: ["-16", "-14", "-18", "-23"]; currentIndex: Math.max(0, model.indexOf(String(VoiceState.exportLufs))); onActivated: VoiceState.exportLufs = Number(currentText) }
                }
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Subtitles"
                    description: "Write an .srt file next to the audio"
                    PsToggle { label: "Subtitles"; checked: VoiceState.exportSubtitles; onToggled: VoiceState.exportSubtitles = checked }
                }
                PsSectionHeader { text: "Models"; iconName: "security" }
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Allow community uploads"
                    description: "Downloads from anyone other than Fish Audio or llama.cpp (checked only against the hashes Hugging Face publishes)"
                    PsToggle { label: "Allow community uploads"; checked: VoiceState.allowCommunity; onToggled: VoiceState.allowCommunity = checked }
                }
                PsSectionHeader { text: "About"; iconName: "info" }
                Row2 { k: "Runtime"; v: String(VoiceState.doctor?.runtime?.server ?? "").split("/").slice(-2).join("/") }
                Row2 { k: "Free disk"; v: (VoiceState.doctor?.disk_free_gb ?? "–") + " GB" }
                Row2 { k: "Licence"; v: "Fish Audio Community License v1.0 · Built with Fish Audio" }
                Note { text: "Everything runs on this computer. Voices, projects and recordings never leave it unless you export them. Commercial use is allowed while your annual revenue is under USD 500,000." }
            }
        }
    }
}
