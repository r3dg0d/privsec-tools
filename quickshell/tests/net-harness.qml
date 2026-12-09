//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-net against tests/fakes/netidentity.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/netidentity.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; NetView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: NetState.open(); break
            case 1:
                root.check("status loaded", NetState.status?.kind === "netidentity.status")
                root.check("report findings loaded", NetState.findings.length === 2)
                root.check("summary is issue", NetState.summary === "issue")
                root.check("every call is --offline or local-only", root.calls().split("\n").filter(l => / (status|report|snapshot)/.test(l)).every(l => l.indexOf("--offline") >= 0))
                root.check("watch event recorded (event-driven)", NetState.liveChanges.length === 1)
                root.check("public IP not checked is not shown as a value", NetState.status?.public_ip?.status === "not_checked")
                shot("net-overview"); break
            case 2: NetState.tab = "snapshots"; NetState.compareLatest(); break
            case 3:
                root.check("compare latest two (s1 → s2)", NetState.compare?.changes?.length === 1)
                NetState.snapshot("test-label"); break
            case 4:
                root.check("snapshot with label, offline", root.calls().indexOf("--json --offline snapshot --label test-label") >= 0)
                shot("net-snapshots"); break
            case 5:
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-net widget")
                running = false
            }
        }
    }
}
