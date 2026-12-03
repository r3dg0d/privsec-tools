pragma Singleton
import QtQuick

// Design tokens for every PrivSec widget.
//
// Defaults mirror iNiR's current dark palette so components render
// standalone (gallery, tests). Inside the shell, call
// `Ps.bindAppearance(Appearance)` once from the widget root: every token then
// follows iNiR's theme live, including theme switches.
//
// Values taken from the nixos-update-glass widget: plate radius 22, card
// radius 11–13, button radius 11, padding 19, spacing 12, 1px borders at
// primary @0.23–0.48, hover/press alpha 0.065/0.12/0.18, 110 ms colour
// transitions, 1450 ms InOutSine activity sweep.
QtObject {
    id: ps

    // ---- colour ----
    property color primary: "#3174c2"
    property color inkOnPrimary: "#000000"
    property color layer1: "#0a0a0a"
    property color layer2: "#141414"
    property color layer3: "#1a1a1a"
    property color ink: "#ededed"
    property color subtext: "#a1a1a1"
    property color outline: "#454545"
    readonly property color defaultSuccess: "#5fae7f"
    readonly property color defaultWarning: "#c99a4a"
    property color success: defaultSuccess
    property color warning: defaultWarning
    property color error: "#c6676a"
    property color inkOnError: "#000000"
    property bool blur: false

    // ---- type ----
    property string fontMain: "Rubik"
    property string fontMono: "JetBrainsMono Nerd Font"
    property string fontIcon: "Material Symbols Rounded"
    property real fontScale: 1.0
    readonly property int textSmall: Math.round(12 * fontScale)
    readonly property int textBody: Math.round(14 * fontScale)
    readonly property int textLarge: Math.round(16 * fontScale)
    readonly property int textTitle: Math.round(22 * fontScale)
    readonly property int textNumeral: Math.round(26 * fontScale)

    // ---- shape & space ----
    readonly property int radiusPlate: 22
    readonly property int radiusCard: 13
    readonly property int radiusRow: 11
    readonly property int radiusControl: 11
    readonly property int pad: 19
    readonly property int gap: 12
    readonly property int gapSmall: 6
    readonly property int controlHeight: 36

    // ---- motion ----
    property real motionScale: 1.0
    readonly property int durFast: Math.round(110 * motionScale)
    readonly property int durNormal: Math.round(200 * motionScale)
    readonly property int durSweep: Math.round(1450 * motionScale)

    // ---- derived surfaces ----
    function tint(c, a) { return Qt.alpha(c, a) }
    readonly property color rowFill: Qt.alpha(ink, 0.048)
    readonly property color rowBorder: Qt.alpha(ink, 0.08)
    readonly property color hoverFill: Qt.alpha(ink, 0.12)
    readonly property color pressFill: Qt.alpha(ink, 0.18)
    readonly property color idleFill: Qt.alpha(ink, 0.065)
    readonly property color accentBorder: Qt.alpha(primary, 0.23)
    readonly property color focusBorder: Qt.alpha(primary, 0.85)

    // Semantic colour for a status keyword shared across the suite.
    function statusColor(state) {
        switch (String(state)) {
        case "ok": case "succeeded": case "connected": case "cleaned": case "completed": case "observed":
            return success
        case "attention": case "attention_recommended": case "partial": case "partially_cleaned": case "connecting": case "unverified": case "warning":
            return warning
        case "issue": case "configuration_issue": case "failed": case "error": case "critical":
            return error
        case "running": case "checking": case "busy":
            return primary
        default:
            return subtext   // unknown, unavailable, skipped, idle, disconnected
        }
    }

    // Follow iNiR's Appearance singleton live. Safe to call more than once.
    function bindAppearance(a) {
        if (!a || !a.colors)
            return
        primary = Qt.binding(() => a.colors.colPrimary)
        inkOnPrimary = Qt.binding(() => a.colors.colOnPrimary)
        layer1 = Qt.binding(() => a.colors.colLayer1)
        layer2 = Qt.binding(() => a.colors.colLayer2)
        layer3 = Qt.binding(() => a.colors.colLayer3 ?? a.colors.colLayer2)
        ink = Qt.binding(() => a.colors.colOnLayer1)
        subtext = Qt.binding(() => a.colors.colSubtext ?? a.colors.colOnSurfaceVariant)
        outline = Qt.binding(() => a.colors.colOutline)
        success = Qt.binding(() => a.colors.colSuccess ?? ps.defaultSuccess)
        warning = Qt.binding(() => a.colors.colWarning ?? ps.defaultWarning)
        error = Qt.binding(() => a.colors.colError)
        inkOnError = Qt.binding(() => a.colors.colOnError ?? "#000000")
        blur = Qt.binding(() => !!a.compositorBlurActive)
        if (a.font && a.font.family) {
            fontMain = Qt.binding(() => a.font.family.main)
            fontMono = Qt.binding(() => a.font.family.monospace)
            fontIcon = Qt.binding(() => a.font.family.iconMaterial)
        }
    }
}
