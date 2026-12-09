import Quickshell
import QtQuick
import "ui"

// Compiles and instantiates every component in ../ui, then exits with the
// number of failures as the exit code. Used by CI and `nix flake check`.
//   QT_QPA_PLATFORM=offscreen quickshell -p quickshell/test-load.qml
ShellRoot {
    id: root
    readonly property var names: [
        "PsText", "PsIcon", "PsButton", "PsIconButton", "PsStatusChip", "PsSectionHeader",
        "PsCard", "PsToolCard", "PsSearchField", "PsTextField", "PsDropdown", "PsProgressBar", "PsActivity",
        "PsMessage", "PsEmptyState", "PsConfirm", "PsDropArea", "PsSettingRow", "PsToggle",
        "PsSlider", "PsHistoryList", "PsMetric", "PsLevelMeter", "PsWaveform", "PsExpandable",
        "PsPlate", "PsHeader", "PsJob", "PsFindingsList"
    ]
    Item { id: host }
    Component.onCompleted: {
        let failures = 0
        // Touch the singleton so its errors surface too.
        if (Ps.statusColor("ok") === undefined) failures++
        for (const n of names) {
            const c = Qt.createComponent(Qt.resolvedUrl("ui/" + n + ".qml"))
            if (c.status !== Component.Ready) {
                console.error("FAIL", n, c.errorString())
                failures++
                continue
            }
            const o = c.createObject(host)
            if (!o) {
                console.error("FAIL", n, "could not instantiate")
                failures++
                continue
            }
            o.destroy()
            console.log("ok  ", n)
        }
        console.log(failures === 0 ? "ALL COMPONENTS LOADED" : failures + " FAILURE(S)")
        Qt.exit(failures)
    }
}
