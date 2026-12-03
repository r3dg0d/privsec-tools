//@ pragma UseQApplication
import Quickshell
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Component gallery for the PrivSec UI library.
//   quickshell -p quickshell/gallery.qml
// With PS_GALLERY_SHOT=/path/out.png it saves a screenshot and exits.
ShellRoot {
    FloatingWindow {
        id: win
        implicitWidth: 1180
        implicitHeight: 940
        color: "#000000"
        title: "PrivSec UI gallery"

        PsPlate {
            id: plate
            anchors.fill: parent
            anchors.margins: 12

            ScrollView {
                id: scroll
                anchors.fill: parent
                anchors.margins: Ps.pad
                contentWidth: availableWidth
                clip: true

                GridLayout {
                    width: scroll.availableWidth
                    columns: 3
                    columnSpacing: 20
                    rowSpacing: 18

                    PsHeader {
                        Layout.columnSpan: 3
                        Layout.fillWidth: true
                        iconName: "shield_lock"
                        title: "Privacy & Security"
                        subtitle: "Component gallery · standalone theme"
                        PsButton { text: "Refresh"; iconName: "refresh" }
                    }

                    // ---- column 1 ----
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        spacing: 10
                        PsSectionHeader { text: "Status"; Layout.fillWidth: true }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            PsStatusChip { status: "ok"; label: "Connected" }
                            PsStatusChip { status: "attention"; label: "Attention" }
                            PsStatusChip { status: "issue"; label: "Issue" }
                            PsStatusChip { status: "running"; label: "Checking" }
                            PsStatusChip { status: "unknown"; label: "Unavailable" }
                        }
                        PsSectionHeader { text: "Tools"; Layout.fillWidth: true; PsText { text: "4 installed"; muted: true; font.pixelSize: Ps.textSmall } }
                        PsToolCard { Layout.fillWidth: true; iconName: "vpn_lock"; title: "Mullvad"; subtitle: "se-got-wg-001 · Gothenburg"; status: "ok"; statusLabel: "Connected" }
                        PsToolCard { Layout.fillWidth: true; iconName: "dns"; title: "DNS"; subtitle: "2 findings need review"; status: "attention"; statusLabel: "Review" }
                        PsToolCard { Layout.fillWidth: true; iconName: "travel_explore"; title: "Browser privacy"; subtitle: "Preferences could not be read"; status: "unknown"; statusLabel: "Unknown" }
                        PsToolCard { Layout.fillWidth: true; iconName: "graphic_eq"; title: "AI Voice"; installed: false }
                        PsSectionHeader { text: "Messages"; Layout.fillWidth: true }
                        PsMessage { Layout.fillWidth: true; kind: "error"; title: "dnscheck failed"; text: "command did not return valid JSON"; actionText: "Retry" }
                        PsMessage { Layout.fillWidth: true; kind: "unavailable"; title: "Not checked"; text: "Unknown is not the same as passed." }
                        PsMessage { Layout.fillWidth: true; kind: "success"; title: "Restore verified"; text: "Tunnel state matches the saved session." }
                    }

                    // ---- column 2 ----
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        spacing: 10
                        PsSectionHeader { text: "Controls"; Layout.fillWidth: true }
                        PsSearchField { Layout.fillWidth: true; placeholderText: "Search relays" }
                        PsDropdown { Layout.fillWidth: true; label: "Country"; model: ["Sweden", "Switzerland", "Germany", "Netherlands"] }
                        RowLayout {
                            spacing: 8
                            PsButton { text: "Primary"; kind: "primary" }
                            PsButton { text: "Normal" }
                            PsButton { text: "Delete"; kind: "danger"; iconName: "delete" }
                            PsIconButton { iconName: "settings"; label: "Settings" }
                        }
                        PsButton { text: "Working…"; busy: true; enabled: false; Layout.fillWidth: true }
                        PsSettingRow { Layout.fillWidth: true; title: "Notify on resolver change"; description: "Desktop notification when DNS servers change."; PsToggle { checked: true; label: "Notify on resolver change" } }
                        PsSettingRow { Layout.fillWidth: true; title: "Keep colour profiles"; description: "ICC profiles affect rendering, not identity."; PsToggle { label: "Keep colour profiles" } }
                        PsSlider { Layout.fillWidth: true; label: "Pitch"; from: -12; to: 12; value: 3; stepSize: 1; format: v => (v > 0 ? "+" : "") + v + " st" }
                        PsSectionHeader { text: "Progress"; Layout.fillWidth: true }
                        PsProgressBar { Layout.fillWidth: true; value: 0.62; label: "Overwrite pass 2 of 3" }
                        PsProgressBar { Layout.fillWidth: true; value: -1; label: "Waiting for daemon" }
                        PsSectionHeader { text: "Confirmation"; Layout.fillWidth: true }
                        PsConfirm {
                            id: confirm
                            Layout.fillWidth: true
                            title: "Delete 3 files?"
                            details: ["report.pdf · ext4 on SSD — overwrite is not reliable here", "photo.jpg · 2 hard links — refused", "Originals cannot be recovered after this"]
                            confirmText: "Delete"
                            requireTyping: true
                            Component.onCompleted: open()
                        }
                        PsDropArea { Layout.fillWidth: true; title: "Drop files to inspect" }
                    }

                    // ---- column 3 ----
                    ColumnLayout {
                        Layout.alignment: Qt.AlignTop
                        Layout.fillWidth: true
                        spacing: 10
                        PsSectionHeader { text: "Metrics"; Layout.fillWidth: true }
                        RowLayout {
                            spacing: 24
                            PsMetric { label: "Latency"; value: "38"; unit: "ms"; caption: "mic → virtual mic" }
                            PsMetric { label: "VRAM"; value: "3.1"; unit: "GiB" }
                            PsMetric { label: "Exit IP"; available: false; unavailableReason: "not verified while disconnected" }
                        }
                        PsSectionHeader { text: "Audio"; Layout.fillWidth: true }
                        PsLevelMeter { Layout.fillWidth: true; level: -18; peak: -9; label: "Input" }
                        PsLevelMeter { Layout.fillWidth: true; level: -4; peak: -2; label: "Output" }
                        PsLevelMeter { Layout.fillWidth: true; active: false; label: "Monitor" }
                        PsWaveform {
                            Layout.fillWidth: true
                            samples: { const a = []; for (let i = 0; i < 120; i++) a.push(Math.abs(Math.sin(i / 7)) * (0.25 + 0.75 * Math.abs(Math.sin(i / 31)))); return a }
                        }
                        PsSectionHeader { text: "Details"; Layout.fillWidth: true }
                        PsExpandable {
                            Layout.fillWidth: true
                            title: "WebRTC may expose your public IP"
                            subtitle: "Helium / Default"
                            status: "attention"
                            statusLabel: "Review"
                            expanded: true
                            PsText { text: "Evidence: webrtc.ip_handling_policy not set (browser default)"; muted: true; wrapMode: Text.Wrap; Layout.fillWidth: true }
                            PsText { text: "Set the WebRtcIPHandling policy to disable_non_proxied_udp."; wrapMode: Text.Wrap; Layout.fillWidth: true }
                        }
                        PsExpandable { Layout.fillWidth: true; title: "Disk encryption"; subtitle: "LUKS on / and swap"; status: "ok"; statusLabel: "OK" }
                        PsSectionHeader { text: "History"; Layout.fillWidth: true }
                        PsHistoryList {
                            Layout.fillWidth: true
                            Layout.preferredHeight: 170
                            model: [
                                { time: new Date().toISOString(), title: "Audit completed", detail: "16 checks · 2 need attention", status: "partial" },
                                { time: new Date().toISOString(), title: "Restore verified", detail: "Tunnel disconnected, relay location restored", status: "ok" },
                                { time: "2026-11-30T09:12:00Z", title: "Metadata cleaned", detail: "3 cleaned · 1 unsupported", status: "attention" }
                            ]
                        }
                        PsEmptyState { Layout.fillWidth: true; iconName: "folder_off"; title: "No snapshots yet"; text: "Take a snapshot to compare network changes later."; actionText: "Take snapshot" }
                    }
                }
            }
        }

        // Exercise PsJob against a real (harmless) process.
        PsJob {
            id: job
            Component.onCompleted: run(["printf", "{\"ok\":true}"])
            onFinished: s => console.log("PsJob:", s, JSON.stringify(result))
        }

        Timer {
            readonly property string shot: Quickshell.env("PS_GALLERY_SHOT") ?? ""
            running: shot.length > 0
            interval: 1500
            onTriggered: plate.grabToImage(r => { r.saveToFile(shot); console.log("saved", shot); Qt.quit() })
        }
    }
}
