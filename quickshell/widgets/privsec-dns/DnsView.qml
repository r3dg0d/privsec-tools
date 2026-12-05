pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// DNS panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    readonly property var d: DnsState.dns
    property string pendingActive: ""

    function serverLine(s) {
        return s.address + (s.port ? ":" + s.port : "") + (s.server_name ? " #" + s.server_name : "")
            + "  · " + (s.class ?? "?") + (s.attribution && s.attribution !== "unknown" ? " · " + s.attribution : "")
    }
    function when(t) {
        if (!t) return "never"
        const x = new Date(t)
        return isNaN(x.getTime()) ? t : x.toLocaleString(Qt.locale(), "d MMM HH:mm")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "dns"
            title: "DNS"
            subtitle: DnsState.loading ? "Inspecting…" : DnsState.status ? "Last inspected " + view.when(DnsState.status.generated_at) : "Not inspected yet"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Refresh"; enabled: !DnsState.loading; onClicked: DnsState.refresh() }
        }
        PsActivity { Layout.fillWidth: true; visible: DnsState.loading }
        PsMessage { Layout.fillWidth: true; visible: DnsState.error.length > 0; kind: "error"; title: "dnscheck"; text: DnsState.error; actionText: "Retry"; onAction: { DnsState.error = ""; DnsState.refresh() } }

        // ---- summary ----
        Rectangle {
            Layout.fillWidth: true
            visible: !!view.d
            implicitHeight: sum.implicitHeight + 24
            radius: Ps.radiusCard
            color: Qt.alpha(Ps.statusColor(DnsState.summary), 0.12)
            border.color: Qt.alpha(Ps.statusColor(DnsState.summary), 0.3)
            GridLayout {
                id: sum
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 12
                columns: 2
                columnSpacing: 12
                rowSpacing: 6
                PsText { text: "Resolver"; muted: true }
                PsText { text: view.d?.resolver_manager ?? "unknown"; Layout.fillWidth: true }
                PsText { text: "Encryption (DoT)"; muted: true }
                PsText { text: (view.d?.encryption?.dot_configured ?? "unknown") + " · configured, not verified"; Layout.fillWidth: true }
                PsText { text: "DNSSEC"; muted: true }
                PsText {
                    Layout.fillWidth: true
                    text: (view.d?.dnssec?.configured ?? "unknown") + " · " + ({
                        secure_answers_observed: "validation observed", no_secure_answers_observed: "no validated answers seen",
                        unavailable: "validation not observable" })[view.d?.dnssec?.validation_evidence ?? "unavailable"]
                }
                PsText { text: "VPN DNS"; muted: true }
                PsText {
                    Layout.fillWidth: true
                    text: (view.d?.vpn?.vpn_links_up ?? []).length === 0 ? "no VPN link up"
                        : "VPN " + view.d.vpn.vpn_links_up.join(", ") + " · default route via " + ((view.d.vpn.default_route_dns_links ?? []).join(", ") || "none")
                    wrapMode: Text.Wrap
                }
                PsText { text: "Connectivity"; muted: true; visible: !!view.d?.connectivity }
                PsText { text: view.d?.connectivity ?? ""; visible: !!view.d?.connectivity }
            }
        }
        PsText {
            Layout.fillWidth: true
            visible: !!view.d
            text: "Configuration looking right does not prove DNS is leak-free. Use the leak test to observe actual behaviour."
            muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
        }

        // ---- tabs ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["overview", "Links", "lan"], ["findings", "Findings", "policy"], ["changes", "Changes", "history"], ["diagnostics", "Diagnose", "troubleshoot"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]; iconName: modelData[2]
                    kind: DnsState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: DnsState.tab = modelData[0]
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["overview", "findings", "changes", "diagnostics"].indexOf(DnsState.tab)

            // Links
            ListView {
                clip: true
                spacing: 6
                model: view.d?.links ?? []
                ScrollBar.vertical: ScrollBar {}
                delegate: PsCard {
                    id: link
                    required property var modelData
                    width: ListView.view.width
                    ColumnLayout {
                        width: parent.width
                        spacing: 3
                        RowLayout {
                            Layout.fillWidth: true
                            PsText { text: link.modelData.ifname; font.weight: Font.DemiBold; mono: true }
                            PsStatusChip { compact: true; visible: !!link.modelData.vpn; status: "ok"; label: "VPN" }
                            PsStatusChip { compact: true; visible: !!link.modelData.default_route_dns; status: link.modelData.vpn ? "ok" : (view.d?.vpn?.vpn_links_up ?? []).length ? "attention" : "info"; label: "Default DNS route" }
                            Item { Layout.fillWidth: true }
                            PsText { text: link.modelData.up ? "up" : "down"; muted: true; font.pixelSize: Ps.textSmall }
                        }
                        Repeater {
                            model: link.modelData.servers ?? []
                            delegate: PsText { required property var modelData; text: view.serverLine(modelData); mono: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; elide: Text.ElideRight }
                        }
                        PsText {
                            visible: (link.modelData.servers ?? []).length === 0
                            text: "no resolvers on this link"; muted: true; font.pixelSize: Ps.textSmall
                        }
                        PsText {
                            visible: (link.modelData.routing_domains ?? []).length > 0 || (link.modelData.search_domains ?? []).length > 0
                            text: "routing: " + ((link.modelData.routing_domains ?? []).join(" ") || "—") + "   search: " + ((link.modelData.search_domains ?? []).join(" ") || "—")
                            muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; wrapMode: Text.Wrap
                        }
                    }
                }
                PsEmptyState { anchors.centerIn: parent; visible: parent.count === 0 && !DnsState.loading; iconName: "lan"; title: "No interface data"; text: "dnscheck could not read per-link DNS (see Findings)." }
            }

            // Findings
            ScrollView {
                id: fscroll
                clip: true
                contentWidth: availableWidth
                PsFindingsList {
                    width: fscroll.availableWidth
                    findings: DnsState.findings
                    showInformational: false
                }
            }

            // Changes
            PsHistoryList {
                emptyTitle: "No recorded changes"
                emptyText: "dnscheck records a snapshot whenever the DNS configuration changes."
                model: {
                    const out = []
                    for (const r of (DnsState.status?.recent_changes ?? []))
                        for (const c of (r.changes ?? []))
                            out.push({ time: r.at, title: c.kind.replace(/_/g, " ") + (c.ifname ? " · " + c.ifname : ""),
                                       detail: c.detail + (c.reason ? " (" + c.reason + ")" : ""), status: c.unexpected ? "attention" : "info" })
                    return out
                }
            }

            // Diagnostics
            ScrollView {
                id: dscroll
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: dscroll.availableWidth
                    spacing: 10
                    PsSectionHeader { text: "Which resolver handles a name?"; Layout.fillWidth: true }
                    RowLayout {
                        Layout.fillWidth: true
                        PsSearchField { id: dom; Layout.fillWidth: true; placeholderText: "example.org"; onAccepted: DnsState.lookup(text) }
                        PsButton { text: "Check"; onClicked: DnsState.lookup(dom.text) }
                    }
                    Repeater {
                        model: DnsState.route?.decisions ?? []
                        delegate: PsCard {
                            id: dec
                            required property var modelData
                            Layout.fillWidth: true
                            ColumnLayout {
                                width: parent.width
                                PsText { text: dec.modelData.domain + " → " + dec.modelData.mechanism + (dec.modelData.matched_domain ? " (matches " + dec.modelData.matched_domain + ")" : " (default route)"); font.weight: Font.Medium; Layout.fillWidth: true; wrapMode: Text.Wrap }
                                Repeater {
                                    model: dec.modelData.scopes ?? []
                                    delegate: PsText { required property var modelData; Layout.fillWidth: true; text: modelData.ifname + (modelData.vpn ? " (VPN)" : "") + ": " + (modelData.servers ?? []).map(s => s.address).join(", "); mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                                }
                            }
                        }
                    }
                    PsText { Layout.fillWidth: true; visible: !!DnsState.route; text: "Lookup uses no network: it applies resolved's routing rules to the current configuration."; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }

                    PsSectionHeader { text: "Active checks (send DNS queries)"; Layout.fillWidth: true }
                    Repeater {
                        model: [
                            ["latency", "Resolver latency", "Queries your configured resolvers a few times.", "speed"],
                            ["leaktest", "Leak test", "Queries test names whose answers reveal which resolver reached the internet. Contacts third-party test servers.", "travel_explore"],
                            ["dnssec-verify", "DNSSEC verification", "Asks your resolver for a signed and a deliberately broken name.", "verified_user"]
                        ]
                        delegate: PsSettingRow {
                            id: act
                            required property var modelData
                            Layout.fillWidth: true
                            title: modelData[1]
                            description: {
                                const v = DnsState.status?.verification?.[modelData[0] === "dnssec-verify" ? "dnssec" : modelData[0]]
                                return modelData[2] + (v ? "\nLast run " + view.when(v.at) + " · " + v.state : "\nNever run")
                            }
                            PsButton {
                                text: DnsState.running === act.modelData[0] ? "Running…" : "Run…"
                                iconName: act.modelData[3]
                                busy: DnsState.running === act.modelData[0]
                                enabled: DnsState.running === ""
                                onClicked: { view.pendingActive = act.modelData[0]; activeConfirm.open() }
                            }
                        }
                    }
                    PsButton { visible: DnsState.running !== ""; text: "Cancel " + DnsState.running; onClicked: DnsState.cancelActive() }
                    PsConfirm {
                        id: activeConfirm
                        Layout.fillWidth: true
                        destructive: false
                        title: "Send DNS queries for " + view.pendingActive + "?"
                        details: view.pendingActive === "leaktest"
                            ? ["Contacts third-party leak-test servers configured in dnscheck", "They learn your resolver's public address", "Results are stored locally only"]
                            : view.pendingActive === "latency" ? ["Sends a few queries to each configured resolver"]
                            : ["Sends two queries through your current resolver"]
                        confirmText: "Run"
                        onConfirmed: DnsState.runActive(view.pendingActive)
                    }
                    Repeater {
                        model: Object.keys(DnsState.active)
                        delegate: PsExpandable {
                            id: res
                            required property var modelData
                            Layout.fillWidth: true
                            readonly property var rep: DnsState.active[modelData]
                            title: modelData + " result"
                            subtitle: rep.state
                            status: rep.state === "succeeded" ? "ok" : rep.state === "partial" ? "attention" : "unknown"
                            statusLabel: rep.state
                            expanded: true
                            PsFindingsList { Layout.fillWidth: true; findings: res.rep?.findings ?? []; emptyTitle: "No findings" }
                        }
                    }
                }
            }
        }
    }
}
