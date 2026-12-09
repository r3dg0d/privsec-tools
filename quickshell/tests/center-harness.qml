//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-center against tests/fakes/privsec.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/privsec.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    function row(s) { return CenterState.rows.find(r => r.short === s) }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; CenterView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: CenterState.open(); break
            case 1:
                root.check("inventory loaded", CenterState.listed && CenterState.nInstalled === 7)
                root.check("missing tool labelled", CenterState.label(root.row("browser")) === "Not installed")
                root.check("CLI-only tool labelled", CenterState.label(root.row("meta")) === "No widget")
                root.check("dns ok", CenterState.label(root.row("dns")) === "OK")
                root.check("unchecked tools keep overall state unknown", CenterState.summary === "unknown" && CenterState.nUnknown === 4)
                root.check("only list + status ran", root.calls().trim().split("\n").sort().join("|") === "--json list|--json status")
                shot("center-initial"); break
            case 2: CenterState.checkAll(); break
            case 3:
                root.check("checking while widgets settle", CenterState.checking)
                break
            case 4: case 5: case 6: break
            case 7:
                root.check("refresh requested once", root.calls().split("\n").filter(l => l === "--json refresh").length === 1)
                root.check("unreachable widget reported", CenterState.notice.indexOf("net") >= 0)
                root.check("status collected after refresh", CenterState.nIssue === 1 && CenterState.nAttention === 1)
                root.check("overall issue", CenterState.summary === "issue" && CenterState.cardText === "PrivSec: 2 to review")
                break
            case 8: shot("center-checked"); break
            case 9:
                CenterState.openTool("meta")      // widget not installed: no-op
                CenterState.openTool("vpn")       // fails
                break
            case 10:
                root.check("no open for missing widget", root.calls().indexOf("open meta") < 0)
                root.check("open failure shown, panel stays", CenterState.error.indexOf("no such target") >= 0 && CenterState.shown)
                CenterState.openTool("dns")
                break
            case 11:
                root.check("open success hands over to the tool panel", !CenterState.shown && root.calls().indexOf("open dns") >= 0)
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-center widget")
                running = false
            }
        }
    }
}
