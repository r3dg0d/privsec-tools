pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// AI Voice Studio panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    property alias installConfirm: installConfirm
    property alias deleteConfirm: deleteConfirm
    property var pendingInstall: null      // { id, file, index, bytes, license }
    property var pendingDelete: null

    function mb(n) { return n === null || n === undefined ? "?" : (n / 1e6).toFixed(1) + " MB" }
    function khz(sr) { return sr ? Math.round(sr / 1000) + " kHz" : "?" }
    function archLine(r) {
        if (!r) return ""
        return "RVC " + r.version + " · " + (r.f0 ? "pitch" : "no pitch") + " · " + view.khz(r.sample_rate) + " · " + Math.round((r.parameters ?? 0) / 1e6) + " M params"
    }

    component Row2: RowLayout {
        property string k
        default property alias content: box.data
        Layout.fillWidth: true
        spacing: 10
        PsText { text: parent.k; muted: true; Layout.preferredWidth: 96; font.pixelSize: Ps.textSmall }
        RowLayout { id: box; Layout.fillWidth: true; spacing: 6 }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "graphic_eq"
            title: "AI Voice Studio"
            subtitle: VoiceState.running ? (VoiceState.muted ? "Live · muted" : "Live · virtual microphone active") : "RVC voice conversion · consented voices only"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Reload"; onClicked: VoiceState.refresh() }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["live", "Live"], ["models", "Models"], ["browse", "Browse"], ["convert", "Convert"], ["settings", "Settings"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: VoiceState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: { VoiceState.tab = modelData[0]; if (modelData[0] === "browse" && !VoiceState.hits.length) VoiceState.search("", true) }
                }
            }
        }

        PsMessage { Layout.fillWidth: true; visible: VoiceState.error.length > 0; kind: "error"; title: "aivoice"; text: VoiceState.error; actionText: "Dismiss"; onAction: VoiceState.error = "" }
        PsMessage { Layout.fillWidth: true; visible: VoiceState.notice.length > 0; kind: "info"; text: VoiceState.notice; actionText: "OK"; onAction: VoiceState.notice = "" }
        PsMessage {
            Layout.fillWidth: true
            visible: !!VoiceState.base && !VoiceState.baseReady
            kind: "warning"; title: "Base models needed"
            text: "Conversion needs ContentVec and RMVPE (about 370 MB, MIT licence). Install them in Settings."
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["live", "models", "browse", "convert", "settings"].indexOf(VoiceState.tab)

            // ================================================================ Live
            ScrollView {
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: parent.width
                    spacing: Ps.gap
                    Row2 {
                        k: "Voice"
                        PsDropdown {
                            Layout.fillWidth: true; label: "Voice model"; enabled: !VoiceState.running
                            model: VoiceState.models.map(m => m.name)
                            currentIndex: Math.max(0, model.indexOf(VoiceState.model))
                            onActivated: i => VoiceState.model = model[i]
                        }
                    }
                    PsText { Layout.fillWidth: true; visible: !!VoiceState.selected; muted: true; font.pixelSize: Ps.textSmall; text: view.archLine(VoiceState.selected?.report) + (VoiceState.selected?.has_index ? " · index" : " · no index") }
                    Row2 {
                        k: "Microphone"
                        PsDropdown {
                            Layout.fillWidth: true; label: "Microphone"; enabled: !VoiceState.running
                            model: VoiceState.inputs.map(d => d.description + (d.default ? " (default)" : ""))
                            currentIndex: Math.max(0, VoiceState.inputs.findIndex(d => d.name === VoiceState.inputName))
                            onActivated: i => VoiceState.inputName = VoiceState.inputs[i].name
                        }
                    }
                    Row2 {
                        k: "Hear yourself"
                        PsDropdown {
                            Layout.fillWidth: true; label: "Monitor output"; enabled: !VoiceState.running
                            model: ["Off"].concat(VoiceState.outputs.map(d => d.description))
                            currentIndex: VoiceState.monitorName ? 1 + VoiceState.outputs.findIndex(d => d.name === VoiceState.monitorName) : 0
                            onActivated: i => VoiceState.monitorName = i === 0 ? "" : VoiceState.outputs[i - 1].name
                        }
                    }
                    PsMessage { Layout.fillWidth: true; visible: !!VoiceState.started?.warning; kind: "warning"; text: VoiceState.started?.warning ?? "" }
                    RowLayout {
                        Layout.fillWidth: true
                        PsButton {
                            Layout.fillWidth: true
                            kind: VoiceState.running ? "normal" : "primary"
                            iconName: VoiceState.running ? "stop" : "play_arrow"
                            text: VoiceState.running ? "Stop" : "Start live voice"
                            enabled: VoiceState.running || (!!VoiceState.model && VoiceState.baseReady && !VoiceState.testing)
                            onClicked: VoiceState.running ? VoiceState.stop() : VoiceState.start()
                        }
                        PsButton {
                            iconName: VoiceState.muted ? "mic_off" : "mic"
                            text: VoiceState.muted ? "Muted" : "Mute"
                            kind: VoiceState.muted ? "primary" : "normal"
                            onClicked: VoiceState.setMuted(!VoiceState.muted)
                        }
                    }
                    PsWaveform {
                        Layout.fillWidth: true
                        implicitHeight: 64
                        samples: VoiceState.status?.envelope ?? []
                        tone: VoiceState.muted ? Ps.subtext : Ps.primary
                    }
                    Row2 { k: "Input"; PsLevelMeter { Layout.fillWidth: true; label: "Input level"; active: VoiceState.running && !!VoiceState.status; level: VoiceState.status?.in_dbfs ?? -90; peak: level } }
                    Row2 { k: "Output"; PsLevelMeter { Layout.fillWidth: true; label: "Output level"; active: VoiceState.running && !!VoiceState.status; level: VoiceState.status?.out_dbfs ?? -90; peak: level } }
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 3
                        columnSpacing: Ps.gap
                        PsMetric { Layout.fillWidth: true; Layout.preferredWidth: 1; label: "Block time"; available: !!VoiceState.status; unavailableReason: "not running"; value: VoiceState.status?.infer_ms ?? 0; unit: "ms"; caption: VoiceState.status ? "p95 " + VoiceState.status.infer_p95_ms + " of " + VoiceState.status.budget_ms + " ms" : "" ; status: VoiceState.status && VoiceState.status.infer_p95_ms > VoiceState.status.budget_ms ? "attention" : "" }
                        PsMetric { Layout.fillWidth: true; Layout.preferredWidth: 1; label: "GPU"; available: VoiceState.status?.gpu?.utilization_pct !== undefined && VoiceState.status?.gpu?.utilization_pct !== null; unavailableReason: VoiceState.running ? "not reported" : "not running"; value: VoiceState.status?.gpu?.utilization_pct ?? 0; unit: "%"; caption: VoiceState.status?.gpu ? Math.round(VoiceState.status.gpu.used_mb) + " / " + Math.round(VoiceState.status.gpu.total_mb) + " MB VRAM" : "" }
                        PsMetric {
                            Layout.fillWidth: true; Layout.preferredWidth: 1; label: "Latency"
                            available: !!VoiceState.latency?.measured_ms?.median || !!VoiceState.started
                            unavailableReason: "not measured"
                            value: VoiceState.latency?.measured_ms?.median ?? VoiceState.started?.algorithmic_latency_ms ?? 0
                            unit: "ms"
                            caption: VoiceState.latency?.measured_ms?.median ? "measured end to end" : "algorithmic only"
                        }
                    }
                    PsText { Layout.fillWidth: true; visible: !!VoiceState.status; muted: true; font.pixelSize: Ps.textSmall; text: VoiceState.status ? (VoiceState.status.late ?? 0) + " late block(s) of " + (VoiceState.status.blocks ?? 0) : "" }
                    RowLayout {
                        Layout.fillWidth: true
                        PsToggle { text: "Push to talk"; checked: VoiceState.ptt; onToggled: VoiceState.setPtt(checked) }
                        Item { Layout.fillWidth: true }
                        PsButton {
                            visible: VoiceState.ptt
                            text: VoiceState.talking ? "Talking" : "Hold to talk"
                            kind: VoiceState.talking ? "primary" : "normal"
                            onPressed: VoiceState.setTalking(true)
                            onReleased: VoiceState.setTalking(false)
                        }
                    }
                    PsSectionHeader { Layout.fillWidth: true; text: "Voice" }
                    Row2 { k: "Pitch"; PsSlider { Layout.fillWidth: true; label: "Pitch in semitones"; from: -24; to: 24; stepSize: 1; value: VoiceState.live.pitch; format: v => (v > 0 ? "+" : "") + Math.round(v); onMoved: VoiceState.setLive("pitch", Math.round(value)) } }
                    Row2 { k: "Index"; PsSlider { Layout.fillWidth: true; label: "Retrieval index blend"; enabled: !!VoiceState.selected?.has_index; from: 0; to: 1; stepSize: 0.05; value: VoiceState.live.index_rate; onMoved: VoiceState.setLive("index_rate", value) } }
                    Row2 { k: "Protect"; PsSlider { Layout.fillWidth: true; label: "Protect consonants"; from: 0; to: 0.5; stepSize: 0.01; value: VoiceState.live.protect; onMoved: VoiceState.setLive("protect", value) } }
                    PsSectionHeader { Layout.fillWidth: true; text: "Audio" }
                    Row2 { k: "Noise gate"; PsSlider { Layout.fillWidth: true; label: "Noise gate in dBFS"; from: -60; to: -10; stepSize: 1; value: VoiceState.live.gate; format: v => v <= -60 ? "off" : Math.round(v) + " dB"; onMoved: VoiceState.setLive("gate", Math.round(value)) } }
                    Row2 { k: "Input gain"; PsSlider { Layout.fillWidth: true; label: "Input gain"; from: -20; to: 20; stepSize: 1; value: VoiceState.live.input_gain; format: v => Math.round(v) + " dB"; onMoved: VoiceState.setLive("input_gain", Math.round(value)) } }
                    Row2 { k: "Output gain"; PsSlider { Layout.fillWidth: true; label: "Output gain"; from: -20; to: 20; stepSize: 1; value: VoiceState.live.output_gain; format: v => Math.round(v) + " dB"; onMoved: VoiceState.setLive("output_gain", Math.round(value)) } }
                    Row2 { k: "Block"; PsSlider { Layout.fillWidth: true; label: "Block size"; enabled: !VoiceState.running; from: 0.1; to: 0.5; stepSize: 0.05; value: VoiceState.live.block; format: v => Math.round(v * 1000) + " ms"; onMoved: VoiceState.setLive("block", value) } }
                    RowLayout {
                        Layout.fillWidth: true
                        PsButton { text: VoiceState.testing ? "Measuring…" : "Measure latency"; iconName: "timer"; enabled: !VoiceState.running && !VoiceState.testing && !!VoiceState.model && VoiceState.baseReady; onClicked: VoiceState.measureLatency() }
                        PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: "Plays a synthetic test signal through a temporary virtual source; your microphone is not used." }
                    }
                }
            }

            // ================================================================ Models
            ColumnLayout {
                spacing: Ps.gap
                PsEmptyState {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: VoiceState.models.length === 0
                    iconName: "library_music"; title: "No voice models"
                    text: "Find licensed models in Browse, or import a .pth/.zip with 'aivoice import-file'."
                }
                ListView {
                    Layout.fillWidth: true; Layout.fillHeight: true
                    visible: VoiceState.models.length > 0
                    clip: true; spacing: 6
                    model: VoiceState.models
                    delegate: PsCard {
                        id: mc
                        required property var modelData
                        width: ListView.view.width
                        interactive: true
                        highlighted: VoiceState.model === modelData.name
                        TapHandler { onTapped: VoiceState.model = mc.modelData.name }
                        RowLayout {
                            width: parent.width
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                PsText { text: mc.modelData.name; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                                PsText { text: view.archLine(mc.modelData.report) + (mc.modelData.has_index ? " · index" : ""); muted: true; font.pixelSize: Ps.textSmall }
                                PsText { text: (mc.modelData.source.provider === "huggingface" ? mc.modelData.source.id : mc.modelData.source.provider) + " · licence " + (mc.modelData.source.license ?? "not stated"); muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; elide: Text.ElideMiddle }
                            }
                            PsIconButton { iconName: mc.modelData.favorite ? "star" : "star_outline"; label: "Favourite"; onClicked: VoiceState.favorite(mc.modelData) }
                            PsIconButton { iconName: "delete"; label: "Delete"; enabled: !VoiceState.running; onClicked: { view.pendingDelete = mc.modelData; deleteConfirm.open() } }
                        }
                    }
                }
                PsConfirm {
                    id: deleteConfirm
                    Layout.fillWidth: true
                    title: "Delete " + (view.pendingDelete?.name ?? "") + "?"
                    confirmText: "Delete"
                    details: ["Removes the converted model and its index from this computer."]
                    onConfirmed: VoiceState.remove(view.pendingDelete)
                }
            }

            // ================================================================ Browse
            ColumnLayout {
                spacing: Ps.gap
                RowLayout {
                    Layout.fillWidth: true
                    PsSearchField { id: q; Layout.fillWidth: true; placeholderText: "Search RVC models on Hugging Face"; onQueryChanged: VoiceState.search(query, licensedOnly.checked) }
                    PsToggle { id: licensedOnly; text: "Licensed"; checked: true; onToggled: VoiceState.search(q.query, checked) }
                }
                PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: "Use only your own voice, original or fictional voices, or voices you have permission to use. Do not impersonate real people." }
                ListView {
                    Layout.fillWidth: true
                    Layout.preferredHeight: VoiceState.details ? 150 : 400
                    clip: true; spacing: 4
                    model: VoiceState.hits
                    delegate: PsCard {
                        id: hc
                        required property var modelData
                        width: ListView.view.width
                        interactive: true
                        highlighted: VoiceState.details?.id === modelData.id
                        TapHandler { onTapped: VoiceState.inspect(hc.modelData.id) }
                        RowLayout {
                            width: parent.width
                            PsText { text: hc.modelData.id; Layout.fillWidth: true; elide: Text.ElideRight }
                            PsStatusChip { compact: true; status: hc.modelData.license ? "ok" : "attention"; label: hc.modelData.license ?? "no licence" }
                            PsText { text: hc.modelData.architecture_hint ?? ""; muted: true; font.pixelSize: Ps.textSmall }
                        }
                    }
                    footer: PsButton { visible: !!VoiceState.nextCursor; text: "More"; onClicked: VoiceState.more() }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: !!VoiceState.details
                    spacing: 4
                    PsText { text: (VoiceState.details?.id ?? "") + " · licence " + (VoiceState.details?.license ?? "not stated"); font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                    Repeater {
                        model: (VoiceState.details?.files ?? []).filter(f => f.kind === "model" || f.kind === "archive").slice(0, 6)
                        delegate: RowLayout {
                            id: fr
                            required property var modelData
                            Layout.fillWidth: true
                            PsText { text: fr.modelData.path; Layout.fillWidth: true; elide: Text.ElideMiddle; font.pixelSize: Ps.textSmall }
                            PsText { text: view.mb(fr.modelData.size); muted: true; font.pixelSize: Ps.textSmall }
                            PsButton {
                                text: "Install"
                                enabled: !VoiceState.installing
                                onClicked: {
                                    const idx = (VoiceState.details.files ?? []).filter(f => f.kind === "index")
                                    view.pendingInstall = { id: VoiceState.details.id, file: fr.modelData.path,
                                        index: fr.modelData.kind === "model" && idx.length === 1 ? idx[0].path : "",
                                        bytes: (fr.modelData.size ?? 0) + (fr.modelData.kind === "model" && idx.length === 1 ? (idx[0].size ?? 0) : 0),
                                        license: VoiceState.details.license }
                                    installConfirm.open()
                                }
                            }
                        }
                    }
                    PsText { visible: (VoiceState.details?.files ?? []).some(f => f.kind === "sample"); muted: true; font.pixelSize: Ps.textSmall; text: (VoiceState.details?.files ?? []).filter(f => f.kind === "sample").length + " sample audio file(s) in this repository" }
                }
                PsConfirm {
                    id: installConfirm
                    Layout.fillWidth: true
                    destructive: false
                    title: "Download " + view.mb(view.pendingInstall?.bytes) + "?"
                    confirmText: "Install"
                    details: view.pendingInstall ? [view.pendingInstall.id + " · " + view.pendingInstall.file,
                        "Licence: " + (view.pendingInstall.license ?? "not stated"),
                        "Checked against Hugging Face's SHA-256, converted safely (no code in the file runs), then inspected.",
                        "Only for voices you have permission to use."] : []
                    onConfirmed: VoiceState.install(view.pendingInstall.id, view.pendingInstall.file, view.pendingInstall.index)
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: VoiceState.installing
                    PsProgressBar { Layout.fillWidth: true; value: VoiceState.download?.total ? VoiceState.download.bytes / VoiceState.download.total : 0; label: VoiceState.download ? view.mb(VoiceState.download.bytes) + " of " + view.mb(VoiceState.download.total) : "Starting…" }
                    PsButton { text: "Cancel"; iconName: "close"; onClicked: VoiceState.cancelInstall() }
                }
                Item { Layout.fillHeight: true }
            }

            // ================================================================ Convert
            ColumnLayout {
                spacing: Ps.gap
                PsDropArea {
                    Layout.fillWidth: true
                    implicitHeight: 110
                    enabled: !VoiceState.converting
                    title: "Drop audio files"
                    hint: "WAV, FLAC, OGG, MP3 and anything FFmpeg reads. Results go to ~/Music/aivoice."
                    onFilesDropped: paths => VoiceState.addFiles(paths)
                }
                Repeater {
                    model: VoiceState.convertFiles
                    delegate: PsText { required property string modelData; text: modelData.split("/").pop(); Layout.fillWidth: true; elide: Text.ElideMiddle }
                }
                RowLayout {
                    Layout.fillWidth: true
                    PsDropdown { id: fmt; label: "Format"; model: ["wav", "flac", "ogg"] }
                    PsButton { kind: "primary"; text: "Convert with " + (VoiceState.model || "…"); enabled: !VoiceState.converting && VoiceState.convertFiles.length > 0 && !!VoiceState.model && VoiceState.baseReady; onClicked: VoiceState.convert(fmt.currentText) }
                    PsButton { text: "Clear"; enabled: !VoiceState.converting; onClicked: VoiceState.clearFiles() }
                }
                RowLayout {
                    Layout.fillWidth: true
                    visible: VoiceState.converting
                    PsProgressBar { Layout.fillWidth: true; value: VoiceState.convertProgress ? (VoiceState.convertProgress.file - 1 + VoiceState.convertProgress.chunk / VoiceState.convertProgress.chunks) / VoiceState.convertProgress.files : 0; label: VoiceState.convertProgress ? "File " + VoiceState.convertProgress.file + " of " + VoiceState.convertProgress.files : "Loading models…" }
                    PsButton { text: "Cancel"; iconName: "close"; onClicked: VoiceState.cancelConvert() }
                }
                Repeater {
                    model: VoiceState.convertResult?.results ?? []
                    delegate: RowLayout {
                        id: cr
                        required property var modelData
                        Layout.fillWidth: true
                        PsStatusChip { compact: true; status: cr.modelData.verified.ok ? "ok" : "error"; label: cr.modelData.verified.ok ? "verified" : "check failed" }
                        PsText { text: cr.modelData.output.split("/").pop(); Layout.fillWidth: true; elide: Text.ElideMiddle }
                        PsText { text: cr.modelData.verified.duration_s + " s · " + cr.modelData.timing.rtf + "× RT"; muted: true; font.pixelSize: Ps.textSmall }
                    }
                }
                Item { Layout.fillHeight: true }
            }

            // ================================================================ Settings
            ColumnLayout {
                spacing: Ps.gap
                Row2 { k: "Base models"; PsStatusChip { status: VoiceState.baseReady ? "ok" : "attention"; label: VoiceState.baseReady ? "installed" : "not installed" } }
                PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: "ContentVec (features) and RMVPE (pitch) from " + (VoiceState.base?.repo ?? "the RVC project") + ", licence " + (VoiceState.base?.license ?? "MIT") + ". " + (VoiceState.base?.requirements?.disk ?? "") + ". " + (VoiceState.base?.requirements?.hardware ?? "") }
                PsButton { visible: !!VoiceState.base && !VoiceState.baseReady; kind: "primary"; text: "Install base models (about 370 MB)"; enabled: !VoiceState.installing; onClicked: VoiceState.installBase() }
                Row2 { k: "Models folder"; PsText { text: VoiceState.selected?.path?.replace(/\/[^/]+$/, "") ?? "~/.local/share/aivoice/models"; Layout.fillWidth: true; elide: Text.ElideMiddle } }
                Row2 { k: "Virtual mic"; PsText { text: VoiceState.running ? "\"AI Voice microphone\" (aivoice_mic) is available to other apps" : "created only while live voice runs"; Layout.fillWidth: true; wrapMode: Text.Wrap } }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
