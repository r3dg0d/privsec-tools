pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// MAC address panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    readonly property var c: MacState.current
    readonly property var pol: (MacState.policies?.connections ?? []).find(p => p.device === view.c?.name) ?? null

    function row(label, value) { return { l: label, v: value } }
    function when(t) { const x = new Date(t); return isNaN(x.getTime()) ? (t ?? "") : x.toLocaleString(Qt.locale(), "d MMM HH:mm") }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "fingerprint"
            title: "MAC addresses"
            subtitle: MacState.list ? "Backend: " + MacState.list.backend.replace(/_/g, " ") : "Loading…"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Refresh"; enabled: !MacState.busy; onClicked: MacState.refresh() }
        }
        PsMessage { Layout.fillWidth: true; visible: MacState.error.length > 0; kind: "error"; title: "macrandom"; text: MacState.error }
        PsMessage {
            Layout.fillWidth: true
            visible: MacState.needsAttention
            kind: "warning"
            title: "An operation did not finish cleanly"
            text: "An interface has an interrupted or unverified change. Restoring its original address is recommended."
        }
        PsText {
            Layout.fillWidth: true
            text: "MAC randomization reduces tracking across Wi-Fi networks. It does not hide your IP address or accounts. Use it only on networks you are allowed to use."
            muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["interfaces", "Interface"], ["history", "History"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: MacState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: MacState.tab = modelData[0]
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["interfaces", "history"].indexOf(MacState.tab)

            ScrollView {
                id: iscroll
                clip: true
                contentWidth: availableWidth
                ColumnLayout {
                    width: iscroll.availableWidth
                    spacing: 10
                    PsDropdown {
                        id: pick
                        Layout.fillWidth: true
                        label: "Interface"
                        model: MacState.visibleInterfaces.map(i => i.name + " (" + i.kind + ")")
                        onActivated: idx => MacState.selected = MacState.visibleInterfaces[idx]?.name ?? ""
                    }
                    // ---- preview / confirm (shown at the top so it is never off-screen) ----
                    Rectangle {
                        Layout.fillWidth: true
                        visible: !!MacState.plan
                        implicitHeight: planCol.implicitHeight + 24
                        radius: Ps.radiusCard
                        color: Qt.alpha(MacState.plan?.disruptive ? Ps.warning : Ps.primary, 0.12)
                        border.color: Qt.alpha(MacState.plan?.disruptive ? Ps.warning : Ps.primary, 0.4)
                        ColumnLayout {
                            id: planCol
                            anchors.left: parent.left; anchors.right: parent.right; anchors.top: parent.top
                            anchors.margins: 12
                            spacing: 6
                            PsText { text: MacState.pendingLabel + "?"; font.weight: Font.DemiBold; Layout.fillWidth: true; wrapMode: Text.Wrap }
                            Repeater {
                                model: (MacState.plan?.impact ?? []).filter(i => i.will_drop)
                                delegate: PsText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; color: Ps.warning; text: "• " + (modelData.connection_id ?? modelData.interface) + " will disconnect briefly — " + modelData.reason }
                            }
                            Repeater {
                                model: MacState.plan?.steps ?? []
                                delegate: PsText { required property var modelData; Layout.fillWidth: true; mono: true; font.pixelSize: Ps.textSmall; text: modelData.interface + ": " + modelData.from_mac + " → " + modelData.to_mac + "  (example; a fresh address is generated)"; wrapMode: Text.Wrap }
                            }
                            Repeater {
                                model: MacState.plan?.nm_changes ?? []
                                delegate: PsText { required property var modelData; Layout.fillWidth: true; mono: true; font.pixelSize: Ps.textSmall; text: modelData.setting + ": '" + modelData.from + "' → '" + modelData.to + "'"; wrapMode: Text.Wrap }
                            }
                            PsText {
                                Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
                                visible: (MacState.plan?.privileged_commands ?? []).length + (MacState.plan?.polkit_commands ?? []).length > 0
                                text: ((MacState.plan?.privileged_commands ?? []).length ? "Needs CAP_NET_ADMIN: " + MacState.plan.privileged_commands.join("; ") + "\n" : "")
                                    + ((MacState.plan?.polkit_commands ?? []).length ? "Authorised by NetworkManager/polkit: " + MacState.plan.polkit_commands.join("; ") : "")
                            }
                            Repeater {
                                model: MacState.plan?.warnings ?? []
                                delegate: PsText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; text: "⚠ " + modelData }
                            }
                            RowLayout {
                                Layout.fillWidth: true
                                Item { Layout.fillWidth: true }
                                PsButton { text: "Cancel"; onClicked: MacState.cancelPending() }
                                PsButton { text: "Apply"; kind: "primary"; busy: MacState.busy; enabled: !MacState.busy; onClicked: MacState.confirmPending() }
                            }
                        }
                    }

                    PsMessage {
                        Layout.fillWidth: true
                        visible: !!MacState.result
                        kind: MacState.result?.outcome === "succeeded" ? "success" : "error"
                        title: (MacState.result?.operation ?? "").replace(/_/g, " ") + ": " + (MacState.result?.outcome ?? "").replace(/_/g, " ")
                        text: (MacState.result?.results ?? []).map(r => r.interface + " " + r.status + (r.verified ? " (read back " + r.read_back_mac + ")" : " (NOT verified)")).join("\n")
                            || (MacState.result?.read_back_value !== undefined ? "NetworkManager now reports '" + MacState.result.read_back_value + "'" : "")
                    }
                    PsCard {
                        Layout.fillWidth: true
                        visible: !!view.c
                        GridLayout {
                            width: parent.width
                            columns: 2
                            columnSpacing: 12
                            rowSpacing: 4
                            Repeater {
                                model: view.c ? [
                                    view.row("Status", view.c.connection_status),
                                    view.row("Current MAC", view.c.current_mac),
                                    view.row("Hardware MAC", view.c.permanent_mac ?? "unknown"),
                                    view.row("Randomized now", view.c.differs_from_permanent === null ? "unknown" : view.c.differs_from_permanent ? "yes" : "no"),
                                    view.row("Original saved", view.c.original_mac_saved ? "yes" : "no"),
                                    view.row("Recovery", view.c.recovery_status),
                                    view.row("NetworkManager", view.c.nm ? (view.c.nm.managed ? "managed" : "not managed") + (view.c.nm.connection_id ? " · " + view.c.nm.connection_id : "") : "not available"),
                                    view.row("NM MAC policy", view.c.nm?.policy ?? "—")
                                ] : []
                                delegate: RowLayout {
                                    required property var modelData
                                    Layout.columnSpan: 2
                                    Layout.fillWidth: true
                                    PsText { text: modelData.l; muted: true; Layout.preferredWidth: 130 }
                                    PsText { text: String(modelData.v); mono: modelData.l.indexOf("MAC") >= 0; Layout.fillWidth: true; elide: Text.ElideRight }
                                }
                            }
                        }
                    }

                    PsSectionHeader { text: "Change now (runtime)"; Layout.fillWidth: true; visible: !!view.c }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: !!view.c
                        spacing: 6
                        PsButton { text: "Randomize…"; iconName: "shuffle"; kind: "primary"; enabled: !MacState.busy; onClicked: MacState.randomize(view.c.name) }
                        PsButton { text: "Restore original…"; iconName: "undo"; enabled: !MacState.busy && !!view.c?.original_mac_saved; onClicked: MacState.restore(view.c.name) }
                        PsButton { text: "Hardware MAC…"; enabled: !MacState.busy && !!view.c?.permanent_mac; onClicked: MacState.restorePermanent(view.c.name) }
                    }

                    PsSectionHeader { text: "NetworkManager policy (persistent)"; Layout.fillWidth: true; visible: !!view.c?.nm?.managed }
                    PsText {
                        Layout.fillWidth: true; visible: !!view.c?.nm?.managed; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
                        text: "random: new address on every connection · stable: a private address per network that stays the same (trusted networks) · preserve: keep the current one · permanent: the hardware address"
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: !!view.c?.nm?.managed
                        spacing: 6
                        Repeater {
                            model: ["random", "stable", "preserve", "permanent"]
                            delegate: PsButton {
                                required property var modelData
                                Layout.fillWidth: true
                                text: modelData
                                kind: view.c?.nm?.policy === modelData ? "primary" : "normal"
                                enabled: !MacState.busy && view.c?.nm?.policy !== modelData
                                onClicked: MacState.setPolicy(modelData, view.c.name)
                            }
                        }
                    }
                    PsButton {
                        visible: view.pol?.managed_by_macrandom ?? false
                        text: "Restore previous NetworkManager policy…"
                        enabled: !MacState.busy
                        onClicked: MacState.restorePolicy(view.c.name)
                    }

                }
            }

            PsHistoryList {
                emptyTitle: "No operations yet"
                model: MacState.history.map(h => ({ time: h.at, title: h.operation.replace(/_/g, " ") + " · " + h.outcome.replace(/_/g, " "),
                    detail: (h.items ?? []).map(i => (i.interface ?? i.connection) + ": " + i.result).join(", "),
                    status: h.outcome === "succeeded" ? "ok" : h.outcome === "failed_rolled_back" ? "attention" : "issue" }))
            }
        }
    }
}
