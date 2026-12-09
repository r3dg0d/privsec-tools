pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Network identity panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    readonly property var st: NetState.status

    function when(t) {
        if (!t) return "never"
        const x = new Date(t)
        return isNaN(x.getTime()) ? t : x.toLocaleString(Qt.locale(), "d MMM HH:mm")
    }
    function changeLine(c) { return c.category + " " + c.kind + ": " + (c.subject ?? "") + (c.after ? " → " + c.after : "") }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "lan"
            title: "Network identity"
            subtitle: NetState.notice || (NetState.loading ? "Collecting…" : view.st ? "Live · " + view.when(view.st.generated_at) : "Not collected yet")
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Refresh"; enabled: !NetState.loading; onClicked: { NetState.refresh(); NetState.loadHistory() } }
        }
        PsActivity { Layout.fillWidth: true; visible: NetState.loading }
        PsMessage { Layout.fillWidth: true; visible: NetState.error.length > 0; kind: "error"; title: "netidentity"; text: NetState.error; actionText: "Retry"; onAction: { NetState.error = ""; NetState.refresh() } }

        // ---- summary ----
        GridLayout {
            Layout.fillWidth: true
            visible: !!view.st
            columns: 3
            columnSpacing: 16
            PsMetric { label: "Egress"; value: view.st?.gateway?.egress?.ipv4?.dev ?? "—"; caption: view.st?.gateway?.ipv4 ? "gateway " + view.st.gateway.ipv4 : "" }
            PsMetric {
                label: "VPN"
                value: NetState.vpnActive ? ((view.st?.vpn?.tunnels ?? []).join(", ") || "active") : "off"
                status: NetState.vpnActive ? "ok" : "attention"
                caption: view.st?.vpn?.mullvad ? "Mullvad: " + view.st.vpn.mullvad : ""
            }
            PsMetric {
                label: "Public IP"
                available: view.st?.public_ip?.status === "verified"
                value: view.st?.public_ip?.address ?? ""
                caption: view.st?.public_ip?.source === "snapshot" ? "from snapshot " + view.when(view.st.public_ip.checked_at) : ""
                unavailableReason: "not checked — " + (view.st?.public_ip?.reason ?? "opt-in only")
            }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                // Text-only tabs: four labels with icons do not fit at 512 px.
                model: [["overview", "Interfaces", ""], ["findings", "Findings", ""], ["changes", "Changes", ""], ["snapshots", "Snapshots", ""]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]; iconName: modelData[2]
                    kind: NetState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: NetState.tab = modelData[0]
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["overview", "findings", "changes", "snapshots"].indexOf(NetState.tab)

            // Interfaces + DNS + listeners
            ScrollView {
                id: oscroll
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: oscroll.availableWidth
                    spacing: 6
                    Repeater {
                        model: (view.st?.interfaces ?? []).filter(i => !i.loopback)
                        delegate: PsCard {
                            id: ifc
                            required property var modelData
                            Layout.fillWidth: true
                            ColumnLayout {
                                width: parent.width
                                spacing: 2
                                RowLayout {
                                    Layout.fillWidth: true
                                    PsText { text: ifc.modelData.name; mono: true; font.weight: Font.DemiBold }
                                    PsStatusChip { compact: true; visible: !!ifc.modelData.tunnel; status: "ok"; label: "Tunnel" }
                                    PsStatusChip { compact: true; status: ifc.modelData.up ? "ok" : "unknown"; label: ifc.modelData.up ? "Up" : "Down" }
                                    Item { Layout.fillWidth: true }
                                    PsText { text: ifc.modelData.mac_assign ? "MAC " + ifc.modelData.mac_assign : ""; muted: true; font.pixelSize: Ps.textSmall }
                                }
                                Repeater {
                                    model: ifc.modelData.addresses ?? []
                                    delegate: PsText { required property var modelData; text: modelData.address + "/" + modelData.prefixlen + (modelData.temporary ? "  (temporary)" : ""); mono: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true }
                                }
                            }
                        }
                    }
                    PsSectionHeader { text: "DNS"; Layout.fillWidth: true; visible: !!view.st }
                    PsText {
                        Layout.fillWidth: true; visible: !!view.st; wrapMode: Text.Wrap; mono: true; font.pixelSize: Ps.textSmall
                        text: (view.st?.dns?.per_link ?? []).map(l => l.link + ": " + l.servers.join(", ")).join("\n") || ("nameservers: " + (view.st?.dns?.nameservers ?? []).join(", "))
                    }
                    PsSectionHeader { text: "Listening services"; Layout.fillWidth: true; visible: !!view.st }
                    PsText {
                        Layout.fillWidth: true; visible: !!view.st; wrapMode: Text.Wrap
                        text: view.st ? view.st.listening.total + " sockets, " + view.st.listening.non_loopback + " reachable beyond localhost (" + view.st.listening.tcp + " TCP / " + view.st.listening.udp + " UDP)" + (view.st.listening.mdns ? " · mDNS active" : "") : ""
                    }
                    Repeater {
                        model: Object.entries(view.st?.sections ?? {}).filter(e => e[1].status !== "ok")
                        delegate: PsMessage { required property var modelData; Layout.fillWidth: true; kind: modelData[1].status === "skipped" ? "info" : "unavailable"; title: modelData[0] + ": " + modelData[1].status; text: modelData[1].error ?? modelData[1].reason ?? "" }
                    }
                }
            }

            // Findings
            ScrollView {
                id: fscroll
                clip: true
                contentWidth: availableWidth
                PsFindingsList { width: fscroll.availableWidth; findings: NetState.findings; showInformational: false }
            }

            // Changes
            ColumnLayout {
                spacing: 8
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Notify on network changes"
                    description: "Desktop notification for interface, gateway and route changes seen while this widget runs."
                    PsToggle { label: "Notify on network changes"; checked: NetState.notifyOnChange; onToggled: NetState.notifyOnChange = checked }
                }
                PsHistoryList {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    emptyTitle: "No changes recorded"
                    emptyText: "Changes are recorded while this widget (or `netidentity watch --record`) runs."
                    model: NetState.liveChanges.map(e => ({ time: e.at, title: view.changeLine(e.change), status: "attention" }))
                        .concat((view.st?.recent_events ?? []).map(e => ({ time: e.at, title: view.changeLine(e.change ?? e), status: "info" })))
                }
            }

            // Snapshots
            ColumnLayout {
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    PsSearchField { id: label; Layout.fillWidth: true; placeholderText: "Label (optional), e.g. before-vpn" }
                    PsButton { text: "Take snapshot"; iconName: "photo_camera"; kind: "primary"; onClicked: { NetState.snapshot(label.text); label.text = "" } }
                }
                PsButton {
                    text: "Compare latest two"
                    iconName: "compare_arrows"
                    enabled: (NetState.history?.snapshots ?? []).length >= 2
                    onClicked: NetState.compareLatest()
                }
                PsExpandable {
                    Layout.fillWidth: true
                    visible: !!NetState.compare
                    expanded: true
                    title: "Comparison: " + ((NetState.compare?.changes ?? []).length) + " change(s)"
                    subtitle: NetState.compare ? view.when(NetState.compare.before.created_at) + " → " + view.when(NetState.compare.after.created_at) : ""
                    status: (NetState.compare?.changes ?? []).length ? "attention" : "ok"
                    statusLabel: (NetState.compare?.changes ?? []).length ? "Changed" : "Same"
                    Repeater {
                        model: NetState.compare?.vpn?.observations ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "• " + modelData; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall }
                    }
                    Repeater {
                        model: NetState.compare?.changes ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; text: view.changeLine(modelData); mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                    }
                    Repeater {
                        model: NetState.compare?.not_compared ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "not compared: " + modelData.section + " (" + modelData.reason + ")"; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                    }
                }
                PsHistoryList {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    emptyTitle: "No snapshots yet"
                    emptyText: "Take one before and after connecting a VPN to compare."
                    model: (NetState.history?.snapshots ?? []).map(s => ({ time: s.created_at, title: s.label || s.id,
                        detail: s.interfaces + " interfaces · VPN " + (s.vpn_active ? "on" : "off"), status: s.vpn_active ? "ok" : "info" }))
                }
            }
        }
    }
}
