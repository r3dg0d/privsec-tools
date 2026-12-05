//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-mac against tests/fakes/macrandom.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/macrandom.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; MacView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: MacState.open(); break
            case 1:
                root.check("interfaces loaded, loopback hidden", MacState.visibleInterfaces.length === 1 && MacState.current?.name === "wlan0")
                root.check("only read-only commands at start", root.calls().indexOf("--yes") < 0 && root.calls().indexOf("--dry-run") < 0)
                MacState.randomize("wlan0"); break
            case 2:
                root.check("preview first (dry-run), nothing applied", MacState.plan?.kind === "plan" && root.calls().indexOf("--yes") < 0)
                shot("mac-preview"); break
            case 3: MacState.confirmPending(); break
            case 4:
                root.check("apply only after confirm, with --yes", root.calls().indexOf("--json --yes randomize wlan0") >= 0)
                root.check("result shows read-back verification", MacState.result?.results?.[0]?.verified === true && MacState.plan === null)
                shot("mac-result"); break
            case 5:
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-mac widget")
                running = false
            }
        }
    }
}
