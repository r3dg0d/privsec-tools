pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Panel content for the Mullvad VPN widget. Independent of iNiR so it can
// be rendered and tested standalone; VpnPanel.qml hosts it in a layer shell.
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 696

    readonly property var t: VpnState.tunnel
    readonly property string stateLabel: ({
        connected: "Connected", connecting: "Connecting", disconnected: "Disconnected",
        disconnecting: "Disconnecting", error: "Error", unavailable: "Unavailable", unknown: "Unknown"
    })[VpnState.state] ?? VpnState.state
    property string pendingLocation: ""
    property string pendingLabel: ""

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: VpnState.connected ? "vpn_lock" : "vpn_key_off"
            title: "Mullvad VPN"
            subtitle: VpnState.notice || (VpnState.available ? stateLabel : "mullvadctl not found")
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Refresh"; enabled: !VpnState.busy; onClicked: { VpnState.refresh(); VpnState.loadHistory() } }
        }

        // ---- hero ----
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: hero.implicitHeight + 24
            radius: Ps.radiusCard
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.alpha(Ps.statusColor(VpnState.connected ? "ok" : VpnState.state === "disconnected" ? "attention" : VpnState.state), 0.18) }
                GradientStop { position: 1; color: Qt.alpha(Ps.primary, 0.05) }
            }
            ColumnLayout {
                id: hero
                anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                anchors.margins: 12
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    PsStatusChip {
                        status: VpnState.connected ? "ok" : VpnState.state === "disconnected" ? "attention" : VpnState.state
                        label: view.stateLabel
                    }
                    Item { Layout.fillWidth: true }
                    PsActivity { visible: VpnState.busy || VpnState.state === "connecting"; Layout.preferredWidth: 80 }
                }
                PsText {
                    Layout.fillWidth: true
                    text: VpnState.connected && view.t ? (view.t.city ?? "?") + ", " + (view.t.country ?? "?")
                        : VpnState.state === "disconnected" ? "Traffic is not going through Mullvad" : ""
                    font.pixelSize: Ps.textLarge
                    font.weight: Font.DemiBold
                    visible: text.length > 0
                }
                PsText {
                    Layout.fillWidth: true
                    visible: VpnState.connected && !!view.t?.hostname
                    text: (view.t?.hostname ?? "") + "  ·  " + (view.t?.mullvad_exit_ip === true ? "daemon reports a Mullvad exit IP"
                        : view.t?.mullvad_exit_ip === false ? "daemon reports a NON-Mullvad exit IP" : "exit not yet verified by the daemon")
                    muted: true
                    font.pixelSize: Ps.textSmall
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 6
                    PsButton {
                        text: VpnState.connected || VpnState.state === "connecting" ? "Disconnect" : "Connect"
                        kind: VpnState.connected ? "normal" : "primary"
                        iconName: VpnState.connected ? "link_off" : "link"
                        enabled: VpnState.available && !VpnState.busy
                        onClicked: VpnState.connected || VpnState.state === "connecting" ? VpnState.disconnect() : VpnState.connect()
                    }
                    PsButton { text: "Reconnect"; iconName: "sync"; visible: VpnState.connected; enabled: !VpnState.busy; onClicked: VpnState.reconnect() }
                    Item { Layout.fillWidth: true }
                    PsButton {
                        text: "Verify exit"
                        iconName: "verified_user"
                        visible: VpnState.connected
                        enabled: !VpnState.busy
                        ToolTip.visible: hovered
                        ToolTip.text: "One request to am.i.mullvad.net (only offered while connected)"
                        onClicked: VpnState.verifyExit()
                    }
                }
                PsText {
                    Layout.fillWidth: true
                    visible: !!VpnState.exitCheck
                    text: VpnState.exitCheck ? "Exit IP " + (VpnState.exitCheck.ip ?? "?") + " — "
                        + (VpnState.exitCheck.mullvad_exit_ip === true ? "confirmed Mullvad" : VpnState.exitCheck.mullvad_exit_ip === false ? "NOT Mullvad" : "unconfirmed")
                        + (VpnState.exitCheck.error ? " (" + VpnState.exitCheck.error + ")" : "") : ""
                    font.pixelSize: Ps.textSmall
                    mono: true
                }
            }
        }

        PsMessage { Layout.fillWidth: true; visible: VpnState.error.length > 0; kind: "error"; title: "Something went wrong"; text: VpnState.error; actionText: "Retry"; onAction: VpnState.refresh() }
        PsMessage {
            Layout.fillWidth: true
            visible: VpnState.recoveryPending
            kind: "warning"
            title: "A privacy session was not restored"
            text: "mullvadctl saved your previous VPN state before a session that did not finish."
            actionText: "Restore…"
            onAction: restoreConfirm.open()
        }
        PsConfirm {
            id: restoreConfirm
            Layout.fillWidth: true
            destructive: false
            title: "Restore the saved VPN state?"
            details: ["Restores the relay location and tunnel state saved before the session", "Only reported as done after mullvadctl reads the result back"]
            confirmText: "Restore"
            onConfirmed: VpnState.restoreSession()
        }

        // ---- tabs ----
        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["relays", "Relays", "public"], ["findings", "Findings", "policy"], ["history", "History", "history"], ["settings", "Settings", "tune"]]
                delegate: PsButton {
                    required property var modelData
                    text: modelData[1]
                    iconName: modelData[2]
                    kind: VpnState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: VpnState.tab = modelData[0]
                    Layout.fillWidth: true
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["relays", "findings", "history", "settings"].indexOf(VpnState.tab)

            // Relays
            ColumnLayout {
                spacing: 8
                RowLayout {
                    Layout.fillWidth: true
                    PsSearchField { id: search; Layout.fillWidth: true; placeholderText: "Search relays, cities, countries" }
                    PsDropdown {
                        id: countryBox
                        Layout.preferredWidth: 150
                        label: "Country"
                        model: ["All countries"].concat(VpnState.countries.map(c => c.name))
                    }
                    PsIconButton { id: favOnly; checkable: true; iconName: checked ? "star" : "star_border"; label: "Favorites only" }
                }
                PsConfirm {
                    id: switchConfirm
                    Layout.fillWidth: true
                    destructive: false
                    title: "Switch relay location to " + view.pendingLabel + "?"
                    details: VpnState.connected ? ["The tunnel reconnects; traffic pauses briefly", "Sets `mullvad relay set location " + view.pendingLocation + "`"]
                                                : ["Sets `mullvad relay set location " + view.pendingLocation + "`", "Takes effect on the next connection"]
                    confirmText: "Switch"
                    onConfirmed: VpnState.setLocation(view.pendingLocation)
                }
                ListView {
                    id: relayList
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: 4
                    activeFocusOnTab: true
                    readonly property string country: countryBox.currentIndex > 0 ? VpnState.countries[countryBox.currentIndex - 1]?.code ?? "" : ""
                    model: VpnState.relays.filter(r => (!country || r.country_code === country)
                        && (!favOnly.checked || VpnState.isFavorite(r))
                        && (!search.query || (r.hostname + " " + r.city + " " + r.country).toLowerCase().indexOf(search.query.toLowerCase()) >= 0))
                    ScrollBar.vertical: ScrollBar {}
                    delegate: PsCard {
                        id: row
                        required property var modelData
                        width: ListView.view.width
                        interactive: true
                        highlighted: view.t?.hostname === modelData.hostname
                        RowLayout {
                            width: parent.width
                            spacing: 8
                            PsIconButton {
                                iconName: VpnState.favorites.indexOf(row.modelData.hostname) >= 0 ? "star" : "star_border"
                                label: "Toggle favorite " + row.modelData.hostname
                                implicitWidth: 28; implicitHeight: 28
                                onClicked: VpnState.toggleFavorite(row.modelData.hostname)
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 0
                                PsText { text: row.modelData.hostname; font.weight: Font.Medium; mono: true }
                                PsText { text: row.modelData.city + ", " + row.modelData.country + " · " + (row.modelData.provider ?? "?"); muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true }
                            }
                            PsStatusChip { compact: true; visible: row.modelData.owned === true; status: "ok"; label: "Owned" }
                            PsButton {
                                text: "Use"
                                implicitHeight: 28
                                enabled: !VpnState.busy
                                onClicked: { view.pendingLocation = row.modelData.hostname; view.pendingLabel = row.modelData.hostname; switchConfirm.open() }
                            }
                        }
                    }
                    PsEmptyState {
                        anchors.centerIn: parent
                        visible: relayList.count === 0
                        iconName: VpnState.relays.length ? "search_off" : "cloud_off"
                        title: VpnState.relays.length ? "No matching relays" : "Relay list not loaded"
                        actionText: VpnState.relays.length ? "" : "Load"
                        onAction: VpnState.loadRelays()
                    }
                }
            }

            // Findings
            ListView {
                clip: true
                spacing: 6
                model: VpnState.findings
                delegate: PsMessage {
                    required property var modelData
                    width: ListView.view.width
                    kind: modelData.status !== "observed" ? "unavailable" : modelData.severity === "configuration_issue" ? "error" : "warning"
                    title: modelData.title
                    text: (modelData.remediation_hints ?? []).join("\n")
                }
                PsEmptyState { anchors.centerIn: parent; visible: parent.count === 0; iconName: "verified"; title: "Nothing needs attention"; text: "Based on the Mullvad daemon's settings. This is not proof of anonymity." }
            }

            // History
            PsHistoryList {
                emptyText: "Tunnel state changes are recorded while this widget (or `mullvadctl watch`) is running."
                model: VpnState.history.map(e => ({ time: e.time, title: e.kind === "state" ? e.state : e.state.replace(/_/g, " "),
                    detail: [e.relay, e.city, e.detail].filter(x => !!x).join(" · "),
                    status: e.state === "connected" ? "ok" : e.state === "error" ? "error" : e.kind === "action" ? "running" : "attention" }))
            }

            // Settings
            ColumnLayout {
                spacing: 10
                PsSettingRow {
                    Layout.fillWidth: true
                    title: "Notify on state changes"
                    description: "Desktop notification when the tunnel connects, disconnects or errors."
                    PsToggle { label: "Notify on state changes"; checked: VpnState.notifyOnChange; onToggled: VpnState.notifyOnChange = checked }
                }
                PsSectionHeader { text: "Mullvad settings (read-only)"; Layout.fillWidth: true }
                Repeater {
                    model: {
                        const f = VpnState.features
                        const yn = v => v === true ? "on" : v === false ? "off" : "unknown"
                        return f ? [["Lockdown mode", yn(f.lockdown_mode)], ["Auto-connect", yn(f.auto_connect)], ["LAN sharing", yn(f.lan_sharing)],
                            ["Quantum resistance", f.quantum_resistance ?? "unknown"], ["DAITA", yn(f.daita)], ["DNS blocking", f.dns_blocking?.length ? f.dns_blocking.join(", ") : "none"]] : []
                    }
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        PsText { text: modelData[0]; Layout.fillWidth: true }
                        PsText { text: modelData[1]; muted: true; mono: true }
                    }
                }
                PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: "Change these in the Mullvad app or with the `mullvad` CLI. This widget never changes lockdown, DNS or account settings." }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
