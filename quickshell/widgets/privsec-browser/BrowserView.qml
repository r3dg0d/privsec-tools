pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Browser privacy panel content (iNiR-independent, read-only).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    readonly property var ps: BrowserState.profileSummary
    readonly property var a: BrowserState.audit

    function assessStatus(x) {
        return ({ hardened: "ok", default: "info", weak: "attention", unknown: "unknown", info: "info", not_applicable: "info" })[x] ?? "unknown"
    }
    function settingText(st) {
        if (!st) return ""
        if (st.state === "set") return st.value + (st.meaning ? " — " + st.meaning : "") + " [" + st.source + (st.policy ? ": " + st.policy : "") + "]"
        if (st.state === "not_set") return "not set — " + st.default
        return "unknown — " + (st.reason ?? "")
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "travel_explore"
            title: "Browser privacy"
            subtitle: BrowserState.notice || (BrowserState.loading ? "Reading profiles…" : BrowserState.browsers.length + " browser installation(s)")
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Refresh"; enabled: !BrowserState.loading; onClicked: BrowserState.refresh() }
        }
        PsActivity { Layout.fillWidth: true; visible: BrowserState.loading }
        PsMessage { Layout.fillWidth: true; visible: BrowserState.error.length > 0; kind: "error"; title: "browserprivacy"; text: BrowserState.error; actionText: "Retry"; onAction: { BrowserState.error = ""; BrowserState.refresh() } }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PsDropdown {
                Layout.fillWidth: true
                label: "Browser"
                model: BrowserState.browsers.map(b => b.label + (b.profile_count ? "" : " (no profiles)"))
                currentIndex: Math.max(0, BrowserState.browsers.findIndex(b => b.id === BrowserState.browser?.id))
                onActivated: idx => BrowserState.selectBrowser(BrowserState.browsers[idx].id)
            }
            PsDropdown {
                Layout.preferredWidth: 160
                label: "Profile"
                model: BrowserState.profiles.map(p => p.name)
                currentIndex: Math.max(0, BrowserState.profiles.findIndex(p => p.id === BrowserState.profileId))
                onActivated: idx => BrowserState.selectProfile(BrowserState.profiles[idx].id)
            }
        }

        RowLayout {
            Layout.fillWidth: true
            visible: !!view.ps
            spacing: 18
            PsMetric { label: "Hardened"; value: String(view.ps?.hardened ?? 0); status: "ok" }
            PsMetric { label: "Default"; value: String(view.ps?.default ?? 0) }
            PsMetric { label: "Weak"; value: String(view.ps?.weak ?? 0); status: (view.ps?.weak ?? 0) ? "attention" : "" }
            PsMetric { label: "Unknown"; value: String(view.ps?.unknown ?? 0); status: (view.ps?.unknown ?? 0) ? "unknown" : "" }
            PsMetric { label: "Policies"; value: String(view.ps?.policies_in_force ?? 0) }
        }
        PsText {
            Layout.fillWidth: true
            visible: (BrowserState.browser?.note ?? "") !== ""
            text: BrowserState.browser?.note ?? ""
            muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["checks", "Settings"], ["extensions", "Extensions"], ["permissions", "Permissions"], ["suggest", "Suggest"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: BrowserState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: BrowserState.tab = modelData[0]
                }
            }
        }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["checks", "extensions", "permissions", "suggest"].indexOf(BrowserState.tab)

            // Settings
            ListView {
                clip: true
                spacing: 6
                model: (view.a?.checks ?? []).slice().sort((x, y) => ["weak", "unknown", "default", "info", "hardened", "not_applicable"].indexOf(x.assessment) - ["weak", "unknown", "default", "info", "hardened", "not_applicable"].indexOf(y.assessment))
                ScrollBar.vertical: ScrollBar {}
                delegate: PsExpandable {
                    id: chk
                    required property var modelData
                    width: ListView.view.width
                    title: modelData.title
                    subtitle: modelData.area
                    status: view.assessStatus(modelData.assessment)
                    statusLabel: modelData.assessment
                    PsText { Layout.fillWidth: true; text: view.settingText(chk.modelData.setting); mono: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                    PsText { Layout.fillWidth: true; visible: !!chk.modelData.version_note; text: chk.modelData.version_note ?? ""; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                    PsText {
                        Layout.fillWidth: true; visible: !!chk.modelData.recommendation; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall
                        text: chk.modelData.recommendation ? "→ " + chk.modelData.recommendation.reason : ""
                    }
                }
                PsEmptyState { anchors.centerIn: parent; visible: parent.count === 0 && !BrowserState.loading; iconName: "manage_search"; title: BrowserState.profileId ? "Reading profile…" : "No profile selected" }
            }

            // Extensions
            ListView {
                clip: true
                spacing: 6
                model: (view.a?.extensions ?? []).filter(e => e.kind !== "component")
                    .sort((x, y) => ["high", "medium", "unknown", "low"].indexOf(x.risk) - ["high", "medium", "unknown", "low"].indexOf(y.risk))
                ScrollBar.vertical: ScrollBar {}
                header: PsText {
                    width: ListView.view.width
                    bottomPadding: 6
                    wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall
                    text: view.a?.extension_summary ? view.a.extension_summary.installed + " installed · " + view.a.extension_summary.all_sites + " can access all sites · " + view.a.extension_summary.high_risk + " high access. Risk means breadth of access, not malice." : ""
                }
                delegate: PsExpandable {
                    id: ext
                    required property var modelData
                    width: ListView.view.width
                    title: modelData.name ?? modelData.id
                    subtitle: (modelData.enabled === false ? "disabled · " : "") + modelData.install_source + " · " + (modelData.host_access ?? "?").replace(/_/g, " ")
                    status: ({ high: "attention", medium: "attention", low: "ok" })[modelData.risk] ?? "unknown"
                    statusLabel: modelData.risk + " access"
                    Repeater {
                        model: ext.modelData.risk_reasons ?? []
                        delegate: PsText { required property var modelData; Layout.fillWidth: true; text: "• " + modelData; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                    }
                    PsText { Layout.fillWidth: true; visible: (ext.modelData.sensitive_permissions ?? []).length > 0; text: "Sensitive permissions: " + (ext.modelData.sensitive_permissions ?? []).join(", "); muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                }
                PsEmptyState { anchors.centerIn: parent; visible: parent.count === 0 && !!view.a; iconName: "extension_off"; title: "No extensions" }
            }

            // Permissions (counts only; sites are never requested)
            ColumnLayout {
                spacing: 6
                PsMessage { Layout.fillWidth: true; visible: !!view.a?.permissions?.unavailable; kind: "unavailable"; title: "Permissions not checked"; text: view.a?.permissions?.unavailable ?? "" }
                Repeater {
                    model: view.a?.permissions?.exceptions ?? []
                    delegate: PsSettingRow {
                        required property var modelData
                        Layout.fillWidth: true
                        title: modelData.permission
                        description: modelData.allowed + " allowed · " + modelData.blocked + " blocked · " + modelData.ask + " ask"
                        PsStatusChip { compact: true; status: modelData.allowed > 0 ? "attention" : "ok"; label: modelData.allowed > 0 ? modelData.allowed + " allowed" : "none allowed" }
                    }
                }
                PsText { Layout.fillWidth: true; text: "Site names are not shown here. Run `browserprivacy --show-sites audit` in a terminal to see them."; muted: true; font.pixelSize: Ps.textSmall; wrapMode: Text.Wrap }
                Item { Layout.fillHeight: true }
            }

            // Suggestions
            ColumnLayout {
                spacing: 8
                PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: "Generates a configuration you can review and apply yourself. This widget never changes a browser." }
                RowLayout {
                    Layout.fillWidth: true
                    PsButton { text: "Policy file"; enabled: !!BrowserState.profileId; onClicked: BrowserState.suggest("policies-json") }
                    PsButton { text: "user.js"; enabled: !!BrowserState.profileId; onClicked: BrowserState.suggest("user-js") }
                    Item { Layout.fillWidth: true }
                    PsButton { text: "Save to Downloads"; iconName: "download"; kind: "primary"; enabled: !!BrowserState.suggestion; onClicked: BrowserState.saveSuggestion() }
                }
                Repeater {
                    model: BrowserState.suggestion?.changes ?? []
                    delegate: PsText { required property var modelData; Layout.fillWidth: true; wrapMode: Text.Wrap; font.pixelSize: Ps.textSmall; text: "• " + modelData.title + " → " + modelData.setting.name + " = " + JSON.stringify(modelData.setting.value) }
                }
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !!BrowserState.suggestion
                    clip: true
                    PsText { text: BrowserState.suggestion?.content ?? ""; mono: true; font.pixelSize: Ps.textSmall }
                }
            }
        }
    }
}
