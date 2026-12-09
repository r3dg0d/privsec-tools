pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Control Center panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720

    function when(t) {
        return t ? t.toLocaleString(Qt.locale(), "HH:mm:ss") : ""
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "shield"
            title: "PrivSec"
            subtitle: CenterState.loading ? "Looking for tools…"
                : CenterState.checkedAt ? "Status as of " + view.when(CenterState.checkedAt) : "Status not collected yet"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Reload status"; enabled: !CenterState.loading; onClicked: CenterState.refresh() }
        }
        PsActivity { Layout.fillWidth: true; visible: CenterState.loading || CenterState.checking }
        PsMessage {
            Layout.fillWidth: true
            visible: CenterState.error.length > 0
            kind: "error"; title: "privsec"; text: CenterState.error
            actionText: "Retry"
            onAction: { CenterState.error = ""; CenterState.refresh() }
        }
        PsMessage {
            Layout.fillWidth: true
            visible: CenterState.notice.length > 0
            kind: "warning"; title: "Check all"; text: CenterState.notice
        }

        // ---- overview ----
        RowLayout {
            Layout.fillWidth: true
            visible: CenterState.listed
            spacing: Ps.gap
            PsMetric { Layout.fillWidth: true; Layout.preferredWidth: 1; label: "Installed"; value: CenterState.nInstalled; unit: "/ " + CenterState.catalog.length }
            PsMetric {
                Layout.preferredWidth: 1
                Layout.fillWidth: true; label: "To review"
                available: CenterState.statused; unavailableReason: "status not collected"
                value: CenterState.nIssue + CenterState.nAttention
                // Zero is only "good" once every tool has actually reported.
                status: CenterState.nIssue > 0 ? "issue" : CenterState.nAttention > 0 ? "attention" : CenterState.nUnknown === 0 ? "ok" : ""
                caption: CenterState.nIssue + CenterState.nAttention === 0 && CenterState.nUnknown > 0 ? "among checked tools" : ""
            }
            PsMetric {
                Layout.preferredWidth: 1
                Layout.fillWidth: true; label: "Not checked"
                available: CenterState.statused; unavailableReason: "status not collected"
                value: CenterState.nUnknown
                caption: CenterState.nUnknown > 0 ? "open the tool or Check all" : ""
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: CenterState.listed
            PsText {
                Layout.fillWidth: true
                text: "Shows what each tool's widget last saw. Check all re-reads the read-only status of VPN, DNS, network, MAC, browser and OPSEC history — it does not run an audit."
                muted: true; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall
            }
            PsButton {
                text: "Check all"; iconName: "sync"
                busy: CenterState.checking
                enabled: !CenterState.checking && CenterState.statused
                onClicked: CenterState.checkAll()
            }
        }

        // ---- tools ----
        ScrollView {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: CenterState.listed
            contentWidth: availableWidth
            clip: true
            GridLayout {
                width: parent.width
                columns: width > 440 ? 2 : 1
                columnSpacing: Ps.gap
                rowSpacing: Ps.gap
                Repeater {
                    model: CenterState.rows
                    delegate: PsToolCard {
                        required property var modelData
                        objectName: "tool-" + modelData.short
                        Layout.fillWidth: true
                        iconName: modelData.icon
                        title: modelData.title
                        installed: modelData.toolInstalled
                        enabled: modelData.widgetInstalled
                        status: modelData.toolInstalled && modelData.widgetInstalled ? modelData.summary : "unknown"
                        statusLabel: CenterState.label(modelData)
                        subtitle: CenterState.subtitle(modelData)
                        onClicked: CenterState.openTool(modelData.short)
                    }
                }
            }
        }

        PsEmptyState {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: !CenterState.listed && !CenterState.loading
            iconName: "shield"
            title: "privsec not available"
            text: "The Control Center needs the privsec command. Install privsec-tools and reload."
        }
    }
}
