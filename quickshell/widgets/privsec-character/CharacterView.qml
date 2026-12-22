pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "ui"

// Synthetic Character Studio panel content (iNiR-independent).
Item {
    id: view
    signal closeRequested()
    implicitWidth: 512
    implicitHeight: 720
    property alias confirm: portraitConfirm
    property alias deleteConfirm: deleteConfirm
    readonly property var sel: CharacterState.selected

    function money(v) { return v === null || v === undefined ? "–" : "$" + Number(v).toFixed(v < 0.1 ? 4 : 2) }
    function addressLine(p) {
        const a = p.address
        if (!a) return "–"
        return a.lines && a.lines.length ? a.lines.join(", ") : [a.street, a.city, a.state, a.postal_code].filter(x => x).join(", ")
    }
    function sub(c) {
        const p = c.profile
        return [p.age !== null && p.age !== undefined ? p.age : null, p.occupation, p.country.toUpperCase()].filter(x => x !== null && x !== "").join(" · ")
    }

    component Thumb: Rectangle {
        id: thumb
        property url source
        property int size: 44
        implicitWidth: size
        implicitHeight: size * 4 / 3
        radius: 8
        color: Qt.alpha(Ps.ink, 0.06)
        border.color: Ps.rowBorder
        clip: true
        Image {
            anchors.fill: parent
            anchors.margins: 1
            source: thumb.source
            visible: status === Image.Ready
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            sourceSize.width: thumb.size * 2
        }
        PsIcon { anchors.centerIn: parent; visible: !thumb.source.toString(); icon: "person"; size: thumb.size * 0.5; color: Ps.subtext }
    }

    component Field: RowLayout {
        property string k
        property string v
        Layout.fillWidth: true
        spacing: 10
        PsText { text: parent.k; muted: true; Layout.preferredWidth: 92; font.pixelSize: Ps.textSmall }
        PsText { text: parent.v || "–"; Layout.fillWidth: true; wrapMode: Text.Wrap; textFormat: Text.PlainText }
    }

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Ps.pad
        spacing: Ps.gap

        PsHeader {
            Layout.fillWidth: true
            iconName: "face"
            title: "Character Studio"
            subtitle: "Synthetic, clearly labelled fictional people"
            onCloseRequested: view.closeRequested()
            PsIconButton { iconName: "refresh"; label: "Reload"; onClicked: CharacterState.refresh() }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            PsStatusChip {
                status: CharacterState.fngReady ? (CharacterState.freeLeft === 0 ? "attention" : "ok") : "unknown"
                label: CharacterState.fngReady
                    ? (CharacterState.freeLeft === null ? "Identities: quota unknown" : CharacterState.freeLeft + " free identities left today")
                    : "Offline names (no Fake Name Generator key)"
            }
            PsStatusChip {
                status: !CharacterState.falReady || CharacterState.limit === null ? "unknown"
                    : CharacterState.spent >= CharacterState.limit * 0.9 ? "attention" : "ok"
                label: !CharacterState.falReady ? "Portraits: no fal.ai key"
                    : CharacterState.limit === null ? "No spending limit set"
                    : "fal.ai " + view.money(CharacterState.spent) + " of " + view.money(CharacterState.limit)
            }
            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: 6
            Repeater {
                model: [["create", "Create"], ["library", "Library"], ["portrait", "Portrait"], ["settings", "Settings"]]
                delegate: PsButton {
                    required property var modelData
                    Layout.fillWidth: true
                    text: modelData[1]
                    kind: CharacterState.tab === modelData[0] ? "primary" : "normal"
                    onClicked: {
                        CharacterState.tab = modelData[0]
                        if (modelData[0] === "create") CharacterState.loadOptions()
                        if (modelData[0] === "portrait" && !CharacterState.models.length) CharacterState.searchModels("")
                    }
                }
            }
        }

        PsMessage { Layout.fillWidth: true; visible: CharacterState.error.length > 0; kind: "error"; title: "fakeperson"; text: CharacterState.error; actionText: "Dismiss"; onAction: CharacterState.error = "" }
        PsMessage { Layout.fillWidth: true; visible: CharacterState.notice.length > 0; kind: "info"; text: CharacterState.notice; actionText: "OK"; onAction: CharacterState.notice = "" }
        PsActivity { Layout.fillWidth: true; visible: CharacterState.loading || CharacterState.generating }

        StackLayout {
            Layout.fillWidth: true
            Layout.fillHeight: true
            currentIndex: ["create", "library", "portrait", "settings"].indexOf(CharacterState.tab)

            // ================================================================ Create
            ScrollView {
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: parent.width
                    spacing: Ps.gap
                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 8
                        PsText { text: "Country"; muted: true }
                        PsDropdown {
                            id: countryBox
                            Layout.fillWidth: true
                            label: "Country"
                            readonly property var codes: (CharacterState.options?.countries ?? []).map(c => c.code)
                            model: CharacterState.options ? (CharacterState.options.countries ?? []).map(c => c.name + " (" + c.code + ")") : [CharacterState.createArgs.country]
                            currentIndex: Math.max(0, codes.indexOf(CharacterState.createArgs.country))
                            onActivated: i => { if (codes.length) CharacterState.setCreate("country", codes[i]) }
                        }
                        PsText { text: "Name set"; muted: true }
                        PsDropdown {
                            Layout.fillWidth: true
                            label: "Name set"
                            readonly property var codes: (CharacterState.options?.name_sets ?? []).map(n => n.code)
                            model: CharacterState.options ? (CharacterState.options.name_sets ?? []).map(n => n.name) : [CharacterState.createArgs.name_set]
                            currentIndex: Math.max(0, codes.indexOf(CharacterState.createArgs.name_set))
                            onActivated: i => { if (codes.length) CharacterState.setCreate("name_set", codes[i]) }
                        }
                        PsText { text: "Gender"; muted: true }
                        PsDropdown {
                            Layout.fillWidth: true
                            label: "Gender"
                            model: ["random", "female", "male"]
                            currentIndex: model.indexOf(CharacterState.createArgs.gender)
                            onActivated: i => CharacterState.setCreate("gender", model[i])
                        }
                        PsText { text: "Ages"; muted: true }
                        RowLayout {
                            Layout.fillWidth: true
                            PsSlider { Layout.fillWidth: true; label: "Minimum age"; from: 0; to: 100; stepSize: 1; value: CharacterState.createArgs.min_age; format: v => Math.round(v); onMoved: CharacterState.setCreate("min_age", Math.min(Math.round(value), CharacterState.createArgs.max_age)) }
                            PsSlider { Layout.fillWidth: true; label: "Maximum age"; from: 0; to: 100; stepSize: 1; value: CharacterState.createArgs.max_age; format: v => Math.round(v); onMoved: CharacterState.setCreate("max_age", Math.max(Math.round(value), CharacterState.createArgs.min_age)) }
                        }
                        PsText { text: "How many"; muted: true }
                        PsSlider {
                            Layout.fillWidth: true
                            label: "Number of profiles"
                            from: 1; to: 100; stepSize: 1
                            value: CharacterState.createArgs.count
                            format: v => Math.round(v)
                            onMoved: CharacterState.setCreate("count", Math.round(value))
                        }
                        PsText { text: "Seed"; muted: true }
                        RowLayout {
                            Layout.fillWidth: true
                            PsTextField {
                                id: seedField
                                Layout.fillWidth: true
                                placeholderText: "blank: random; same seed gives the same people"
                                text: CharacterState.createArgs.seed
                                validator: RegularExpressionValidator { regularExpression: /[A-Za-z0-9_-]{0,64}/ }
                                onTextEdited: CharacterState.setCreate("seed", text)
                            }
                            PsIconButton { iconName: "casino"; label: "Random seed"; onClicked: CharacterState.setCreate("seed", Math.random().toString(36).slice(2, 12)) }
                        }
                        PsText { text: "Tag"; muted: true }
                        PsTextField {
                            Layout.fillWidth: true
                            placeholderText: "optional, e.g. qa-batch"
                            text: CharacterState.createArgs.tag
                            onTextEdited: CharacterState.setCreate("tag", text)
                        }
                    }
                    PsToggle { text: "Write a fictional biography"; checked: CharacterState.createArgs.bio; onToggled: CharacterState.setCreate("bio", checked) }
                    PsText {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        muted: true
                        font.pixelSize: Ps.textSmall
                        text: (CharacterState.fngReady
                            ? "Uses " + CharacterState.createArgs.count + " of today's free Fake Name Generator identities. "
                            : "Offline provider: invented streets and cities. ")
                            + "Emails use reserved example domains and phones use ranges reserved for fiction, so nobody can be contacted. Profiles are saved to your library."
                    }
                    PsButton {
                        Layout.fillWidth: true
                        kind: "primary"
                        iconName: "person_add"
                        text: CharacterState.generating ? "Generating…" : "Generate " + CharacterState.createArgs.count + " profile" + (CharacterState.createArgs.count === 1 ? "" : "s")
                        enabled: !CharacterState.generating && (!CharacterState.fngReady || CharacterState.freeLeft === null || CharacterState.freeLeft >= CharacterState.createArgs.count)
                        onClicked: CharacterState.generate()
                    }

                    PsSectionHeader { Layout.fillWidth: true; visible: CharacterState.recent.length > 0; text: "Just created" }
                    Repeater {
                        model: CharacterState.characters.filter(c => CharacterState.recent.indexOf(c.id) >= 0).slice(0, 5)
                        delegate: PsCard {
                            id: rc
                            required property var modelData
                            Layout.fillWidth: true
                            ColumnLayout {
                                width: parent.width
                                spacing: 3
                                PsText { text: rc.modelData.profile.name.full; font.weight: Font.DemiBold }
                                PsText { text: view.sub(rc.modelData); muted: true; font.pixelSize: Ps.textSmall }
                                PsText { text: rc.modelData.profile.email + (rc.modelData.profile.phone ? " · " + rc.modelData.profile.phone.number : ""); font.family: Ps.fontMono; font.pixelSize: Ps.textSmall }
                                PsText { text: view.addressLine(rc.modelData.profile); font.pixelSize: Ps.textSmall; Layout.fillWidth: true; wrapMode: Text.Wrap }
                                PsText { visible: !!rc.modelData.profile.bio; text: rc.modelData.profile.bio ?? ""; muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; wrapMode: Text.Wrap; maximumLineCount: 3; elide: Text.ElideRight }
                            }
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: CharacterState.recent.length > 0
                        PsText { Layout.fillWidth: true; muted: true; font.pixelSize: Ps.textSmall; text: CharacterState.recent.length > 5 ? "and " + (CharacterState.recent.length - 5) + " more in the library" : "" }
                        PsButton { text: "Discard these"; iconName: "delete"; onClicked: CharacterState.discardRecent() }
                        PsButton { text: "Open library"; onClicked: CharacterState.tab = "library" }
                    }
                }
            }

            // ================================================================ Library
            ColumnLayout {
                spacing: Ps.gap
                RowLayout {
                    Layout.fillWidth: true
                    visible: !view.sel
                    PsSearchField { Layout.fillWidth: true; placeholderText: "Search characters"; onQueryChanged: CharacterState.filter = query }
                    PsIconButton { iconName: CharacterState.favoritesOnly ? "star" : "star_outline"; label: "Favourites only"; onClicked: CharacterState.favoritesOnly = !CharacterState.favoritesOnly }
                    PsButton { text: "CSV"; iconName: "download"; onClicked: CharacterState.exportLibrary("csv") }
                    PsButton { text: "JSON"; iconName: "download"; onClicked: CharacterState.exportLibrary("json") }
                }
                PsEmptyState {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !view.sel && CharacterState.visibleCharacters.length === 0 && !CharacterState.loading
                    iconName: "group"
                    title: CharacterState.characters.length ? "No matches" : "No characters yet"
                    text: CharacterState.characters.length ? "Try another search." : "Create fictional profiles on the Create tab."
                }
                ListView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !view.sel && CharacterState.visibleCharacters.length > 0
                    clip: true
                    spacing: 6
                    model: CharacterState.visibleCharacters
                    delegate: PsCard {
                        id: lc
                        required property var modelData
                        width: ListView.view.width
                        interactive: true
                        TapHandler { onTapped: CharacterState.select(lc.modelData.id) }
                        RowLayout {
                            width: parent.width
                            spacing: 10
                            Thumb { source: CharacterState.thumb(lc.modelData) }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 2
                                PsText { text: lc.modelData.profile.name.full; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                                PsText { text: view.sub(lc.modelData); muted: true; font.pixelSize: Ps.textSmall; Layout.fillWidth: true; elide: Text.ElideRight }
                                PsText { visible: lc.modelData.tags.length > 0; text: lc.modelData.tags.join(" · "); color: Ps.primary; font.pixelSize: Ps.textSmall }
                            }
                            PsIcon { visible: lc.modelData.favorite; icon: "star"; size: 18; color: Ps.warning }
                            RowLayout {
                                visible: lc.modelData.portraits.length > 0
                                spacing: 2
                                PsIcon { icon: "photo_library"; size: 16; color: Ps.subtext }
                                PsText { text: lc.modelData.portraits.length; muted: true; font.pixelSize: Ps.textSmall }
                            }
                        }
                    }
                }

                // ---- detail ----
                ScrollView {
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    visible: !!view.sel
                    contentWidth: availableWidth
                    clip: true
                    ColumnLayout {
                        width: parent.width
                        spacing: Ps.gap
                        RowLayout {
                            Layout.fillWidth: true
                            PsIconButton { iconName: "arrow_back"; label: "Back to list"; onClicked: CharacterState.select("") }
                            PsText { text: view.sel?.profile.name.full ?? ""; font.pixelSize: Ps.textTitle; font.weight: Font.DemiBold; Layout.fillWidth: true; elide: Text.ElideRight }
                            PsIconButton { iconName: view.sel?.favorite ? "star" : "star_outline"; label: "Favourite"; onClicked: CharacterState.toggleFavorite(view.sel) }
                        }
                        ListView {
                            Layout.fillWidth: true
                            Layout.preferredHeight: (view.sel?.portraits.length ?? 0) ? 200 : 0
                            visible: (view.sel?.portraits.length ?? 0) > 0
                            orientation: ListView.Horizontal
                            spacing: 8
                            clip: true
                            model: view.sel?.portraits ?? []
                            delegate: Thumb {
                                required property var modelData
                                size: 150
                                source: CharacterState.imageUrl(view.sel, modelData)
                            }
                        }
                        PsText { visible: (view.sel?.portraits.length ?? 0) > 0; muted: true; font.pixelSize: Ps.textSmall; text: "Portraits are AI-generated and labelled as such inside each file." }
                        Field { k: "Born"; v: view.sel ? (view.sel.profile.birthday ?? "") + (view.sel.profile.age !== null ? "  (" + view.sel.profile.age + ")" : "") : "" }
                        Field { k: "Gender"; v: view.sel?.profile.gender ?? "" }
                        Field { k: "Occupation"; v: [view.sel?.profile.occupation, view.sel?.profile.company].filter(x => x).join(", ") }
                        Field { k: "Address"; v: view.sel ? view.addressLine(view.sel.profile) : "" }
                        Field { k: "Email"; v: view.sel?.profile.email ?? "" }
                        Field { k: "Phone"; v: view.sel?.profile.phone ? view.sel.profile.phone.number + "  (" + view.sel.profile.phone.reserved_range + ")" : "omitted (no reserved range)" }
                        Field { k: "Username"; v: view.sel?.profile.username ?? "" }
                        Field { k: "Locale"; v: view.sel ? view.sel.profile.locale + " · " + view.sel.profile.country : "" }
                        Field { k: "Source"; v: view.sel ? view.sel.profile.provider + (view.sel.profile.seed ? " · seed " + view.sel.profile.seed : "") : "" }
                        PsSectionHeader { Layout.fillWidth: true; text: "Biography" }
                        PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; text: view.sel?.profile.bio || "No biography yet." ; muted: !view.sel?.profile.bio }
                        PsSectionHeader { Layout.fillWidth: true; text: "Tags" }
                        Flow {
                            Layout.fillWidth: true
                            spacing: 6
                            Repeater {
                                model: view.sel?.tags ?? []
                                delegate: PsButton { required property string modelData; text: modelData + "  ✕"; onClicked: CharacterState.removeTag(view.sel, modelData) }
                            }
                            PsTextField {
                                width: 140
                                placeholderText: "add tag"
                                onAccepted: { CharacterState.addTag(view.sel, text); text = "" }
                            }
                        }
                        PsText { Layout.fillWidth: true; wrapMode: Text.Wrap; muted: true; font.pixelSize: Ps.textSmall; text: (view.sel?.profile.attribution ?? []).map(a => a.source + " (" + a.license + ")").join(" · ") }
                        RowLayout {
                            Layout.fillWidth: true
                            PsButton { text: "New biography"; iconName: "edit_note"; onClicked: CharacterState.regenerateBio(view.sel) }
                            PsButton { text: "Portrait"; iconName: "add_a_photo"; kind: "primary"; onClicked: { CharacterState.tab = "portrait"; if (!CharacterState.models.length) CharacterState.searchModels("") } }
                            Item { Layout.fillWidth: true }
                            PsButton { text: "Delete"; iconName: "delete"; onClicked: deleteConfirm.open() }
                        }
                        PsConfirm {
                            id: deleteConfirm
                            Layout.fillWidth: true
                            destructive: true
                            title: "Delete " + (view.sel?.profile.name.full ?? "") + "?"
                            confirmText: "Delete"
                            details: ["Removes the profile and its " + (view.sel?.portraits.length ?? 0) + " portrait(s) from this computer.", "Exports you already made are not affected."]
                            onConfirmed: CharacterState.deleteCharacter(view.sel)
                        }
                    }
                }
            }

            // ================================================================ Portrait
            ScrollView {
                id: portraitScroll
                contentWidth: availableWidth
                clip: true
                ColumnLayout {
                    width: parent.width
                    spacing: Ps.gap
                    PsMessage {
                        Layout.fillWidth: true
                        visible: !view.sel
                        kind: "info"
                        text: "Choose a character in the Library first."
                        actionText: "Open library"
                        onAction: CharacterState.tab = "library"
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: !!view.sel
                        spacing: 10
                        Thumb { source: CharacterState.thumb(view.sel); size: 56 }
                        ColumnLayout {
                            Layout.fillWidth: true
                            PsText { text: view.sel?.profile.name.full ?? ""; font.weight: Font.DemiBold }
                            PsText { text: view.sel ? view.sub(view.sel) : ""; muted: true; font.pixelSize: Ps.textSmall }
                        }
                    }
                    PsSectionHeader { Layout.fillWidth: true; text: "Model" }
                    PsSearchField { Layout.fillWidth: true; placeholderText: "Search fal.ai text-to-image models"; onQueryChanged: CharacterState.searchModels(query) }
                    ListView {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.min(CharacterState.models.length, 4) * 46
                        clip: true
                        model: CharacterState.models
                        delegate: PsCard {
                            id: mc
                            required property var modelData
                            width: ListView.view.width
                            interactive: true
                            highlighted: CharacterState.model === modelData.endpoint_id
                            TapHandler { onTapped: CharacterState.chooseModel(mc.modelData.endpoint_id) }
                            RowLayout {
                                width: parent.width
                                PsText { text: mc.modelData.name; Layout.fillWidth: true; elide: Text.ElideRight }
                                PsText { text: mc.modelData.endpoint_id; muted: true; font.pixelSize: Ps.textSmall; font.family: Ps.fontMono; elide: Text.ElideMiddle; Layout.maximumWidth: 200 }
                                PsStatusChip { compact: true; visible: !!mc.modelData.license_type; status: mc.modelData.license_type === "commercial" ? "ok" : "attention"; label: mc.modelData.license_type ?? "" }
                            }
                        }
                    }
                    PsText {
                        Layout.fillWidth: true
                        visible: !!CharacterState.model
                        wrapMode: Text.Wrap
                        font.pixelSize: Ps.textSmall
                        // "units" says nothing about one picture: only the estimate does
                        text: CharacterState.model + " · " + (CharacterState.modelInfo?.price?.unit === "units"
                            ? "price depends on the settings, use Estimate cost"
                            : CharacterState.modelInfo?.price
                            ? CharacterState.modelInfo.price.unit_price + " " + CharacterState.modelInfo.price.currency + " per " + CharacterState.modelInfo.price.unit
                            : (CharacterState.modelInfo?.price_error ?? (CharacterState.error ? "price unavailable" : "loading price…")))
                    }

                    GridLayout {
                        Layout.fillWidth: true
                        visible: !!CharacterState.modelInfo
                        columns: 2
                        columnSpacing: 10
                        rowSpacing: 8
                        readonly property var params: CharacterState.modelInfo?.schema?.params ?? []
                        readonly property var sizeP: params.find(p => p.name === "image_size") ?? null
                        readonly property var aspectP: params.find(p => p.name === "aspect_ratio") ?? null
                        readonly property var countP: params.find(p => p.name === "num_images") ?? null
                        PsText { text: "Size"; muted: true; visible: !!parent.sizeP }
                        PsDropdown {
                            Layout.fillWidth: true
                            visible: !!parent.sizeP
                            label: "Image size"
                            model: ["model default"].concat(parent.sizeP?.enum ?? [])
                            currentIndex: Math.max(0, model.indexOf(CharacterState.portraitArgs.size))
                            onActivated: i => CharacterState.setPortrait("size", i === 0 ? "" : model[i])
                        }
                        PsText { text: "Aspect ratio"; muted: true; visible: !!parent.aspectP }
                        PsDropdown {
                            Layout.fillWidth: true
                            visible: !!parent.aspectP
                            label: "Aspect ratio"
                            model: ["model default"].concat(parent.aspectP?.enum ?? [])
                            currentIndex: Math.max(0, model.indexOf(CharacterState.portraitArgs.aspect_ratio))
                            onActivated: i => CharacterState.setPortrait("aspect_ratio", i === 0 ? "" : model[i])
                        }
                        PsText { text: "Images"; muted: true; visible: !!parent.countP }
                        PsSlider {
                            Layout.fillWidth: true
                            visible: !!parent.countP
                            label: "Number of images"
                            from: parent.countP?.minimum ?? 1
                            to: parent.countP?.maximum ?? 1
                            stepSize: 1
                            value: CharacterState.portraitArgs.num_images
                            format: v => Math.round(v)
                            onMoved: CharacterState.setPortrait("num_images", Math.round(value))
                        }
                        PsText { text: "Seed"; muted: true }
                        PsTextField {
                            Layout.fillWidth: true
                            placeholderText: (view.sel?.portraits.length ?? 0) ? "blank: reuse the last seed (same look)" : "blank: random"
                            validator: RegularExpressionValidator { regularExpression: /\d{0,10}/ }
                            onTextEdited: CharacterState.setPortrait("seed", text)
                        }
                    }
                    PsToggle {
                        visible: !!CharacterState.modelInfo?.schema?.accepts_reference_image && (view.sel?.portraits.length ?? 0) > 0
                        text: "Use the last portrait as a reference (same face)"
                        checked: CharacterState.portraitArgs.reference
                        onToggled: CharacterState.setPortrait("reference", checked)
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        PsButton {
                            text: "Estimate cost"
                            iconName: "calculate"
                            enabled: !!view.sel && !!CharacterState.modelInfo && CharacterState.falReady && !CharacterState.portraitRunning
                            onClicked: CharacterState.estimatePortrait()
                        }
                        PsText {
                            Layout.fillWidth: true
                            wrapMode: Text.Wrap
                            font.pixelSize: Ps.textSmall
                            visible: !!CharacterState.estimate
                            text: CharacterState.estimate
                                ? "About " + view.money(CharacterState.estimate.estimate.cost) + " (" + CharacterState.estimate.estimate.basis + ")"
                                  + (CharacterState.estimate.limit !== null ? " · " + view.money(CharacterState.estimate.remaining_after) + " left after" : " · no limit set")
                                : ""
                        }
                    }
                    PsButton {
                        Layout.fillWidth: true
                        kind: "primary"
                        iconName: "auto_awesome"
                        text: "Generate portrait"
                        enabled: !!CharacterState.estimate && !CharacterState.portraitRunning && CharacterState.estimate.limit !== null && CharacterState.estimate.remaining_after >= 0
                        onClicked: portraitConfirm.open()
                    }
                    PsConfirm {
                        id: portraitConfirm
                        Layout.fillWidth: true
                        destructive: false
                        title: "Spend about " + view.money(CharacterState.estimate?.estimate?.cost) + " on fal.ai?"
                        confirmText: "Generate"
                        details: CharacterState.estimate ? [
                            CharacterState.estimate.model + " · " + CharacterState.estimate.estimate.basis,
                            "Spent so far " + view.money(CharacterState.estimate.spent) + " of your " + view.money(CharacterState.estimate.limit) + " limit.",
                            "The result is saved to " + (view.sel?.profile.name.full ?? "") + "'s gallery and labelled as AI-generated."
                        ] : []
                        onConfirmed: CharacterState.confirmPortrait()
                        onVisibleChanged: if (visible) Qt.callLater(() => {
                            const bar = portraitScroll.ScrollBar.vertical
                            bar.position = Math.max(0, 1 - bar.size)
                        })
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: CharacterState.portraitRunning
                        PsActivity { Layout.fillWidth: true }
                        PsText {
                            text: CharacterState.progress?.event === "queued"
                                ? "Queued" + (CharacterState.progress.queue_position !== null ? " · position " + CharacterState.progress.queue_position : "")
                                : CharacterState.progress?.event === "running" ? "Generating…" : "Submitting…"
                        }
                        PsButton { text: "Cancel"; iconName: "stop"; onClicked: CharacterState.cancelPortrait() }
                    }
                    Thumb {
                        Layout.alignment: Qt.AlignHCenter
                        visible: CharacterState.portraitResult?.state === "succeeded"
                        size: 240
                        source: CharacterState.portraitResult?.paths?.length ? "file://" + CharacterState.portraitResult.paths[0] : ""
                    }
                }
            }

            // ================================================================ Settings
            ColumnLayout {
                spacing: Ps.gap
                Field { k: "Identities"; v: CharacterState.fngReady ? "Fake Name Generator key configured" : "No Fake Name Generator key: the offline provider is used" }
                Field { k: "Portraits"; v: CharacterState.falReady ? "fal.ai key configured" : "No fal.ai key: portraits unavailable" }
                Field { k: "Spending limit"; v: CharacterState.limit === null ? "not set: paid jobs are refused" : view.money(CharacterState.limit) + " total, " + view.money(CharacterState.spent) + " spent" }
                Field { k: "Settings file"; v: CharacterState.config?.config_file ?? "" }
                Field { k: "Keys file"; v: CharacterState.config?.secrets_file ?? "" }
                Field { k: "Library"; v: CharacterState.dataDir }
                PsText {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    muted: true
                    font.pixelSize: Ps.textSmall
                    text: "Change the limit or default model in the settings file. API keys live only in the keys file (mode 600) and are never shown here.\n\nIdentity data: Fake Name Generator (fakenamegenerator.com), CC BY 4.0. Profiles are fictional; any resemblance to real people is coincidental."
                }
                Item { Layout.fillHeight: true }
            }
        }
    }
}
