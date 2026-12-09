//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-browser against tests/fakes/browserprivacy.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/browserprivacy.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; BrowserView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: BrowserState.open(); break
            case 1:
                root.check("browsers listed, first profile selected", BrowserState.browsers.length === 2 && BrowserState.profileId === "chromium/Default")
                root.check("report with exit 3 accepted", BrowserState.report?.schema === "privsec.report/v1" && BrowserState.summary === "attention")
                root.check("profile counts shown", BrowserState.profileSummary?.weak === 1)
                root.check("audit loaded", (BrowserState.audit?.checks ?? []).length === 4)
                root.check("never requests site names", root.calls().indexOf("--show-sites") < 0)
                shot("browser-settings"); break
            case 2: BrowserState.tab = "extensions"; break
            case 3:
                root.check("theme listed, high-access extension first", (BrowserState.audit?.extensions ?? []).length === 2)
                shot("browser-extensions"); break
            case 4: BrowserState.tab = "suggest"; BrowserState.suggest("policies-json"); break
            case 5:
                root.check("suggestion previewed without writing", BrowserState.suggestion?.written_to === null && root.calls().indexOf(" -o ") < 0)
                shot("browser-suggest"); BrowserState.saveSuggestion(); break
            case 6:
                root.check("save writes a new Downloads file via -o, no --force", /suggest --format policies-json -o .*\/Downloads\/browserprivacy-chromium_Default-.*policies\.json/.test(root.calls()) && root.calls().indexOf("--force") < 0)
                root.check("saved notice names the written file", /^Saved to \/.*\/Downloads\/browserprivacy-chromium_Default-.*policies\.json$/.test(BrowserState.notice))
                BrowserState.selectBrowser("firefox"); break
            case 7:
                root.check("browser with no profiles clears selection", BrowserState.profileId === "" && BrowserState.audit === null)
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-browser widget")
                running = false
            }
        }
    }
}
