//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-opsec against tests/fakes/opsec-check.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/opsec-check.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    function find(id) { return OpsecState.findings.find(f => f.id === id) }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; OpsecView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: OpsecState.open(); break
            case 1:
                root.check("opening reads saved state only (no audit)", root.calls().indexOf(" audit") < 0 && !!OpsecState.report)
                root.check("counts exclude acknowledged; unknown counted", OpsecState.nIssue === 1 && OpsecState.nAttention === 2 && OpsecState.nAcked === 1 && OpsecState.nUnknown === 1)
                root.check("summary reflects worst unacknowledged", OpsecState.summary === "issue")
                root.check("incomplete check surfaced", OpsecState.incompleteChecks.length === 1)
                root.check("review view hides info, keeps unknown", OpsecState.visibleFindings.length === 3 && OpsecState.visibleFindings[0].id === "dns.links_default_route")
                shot("opsec-findings"); break
            case 2: OpsecState.acknowledge("dns.links_default_route", "LAN resolver by design", 90); break
            case 3:
                root.check("ack passes note/days as single argv items", root.calls().indexOf("--json ack add dns.links_default_route --note=LAN resolver by design --days=90") >= 0)
                root.check("new ack shown as pending, leaves the review count", OpsecState.ackState(root.find("dns.links_default_route")) === "pending" && OpsecState.nIssue === 0)
                root.check("unavailable finding is never acknowledged", OpsecState.ackState(root.find("firewall.unavailable")) === "")
                OpsecState.unacknowledge("dns.links_default_route"); break
            case 4:
                root.check("ack removed", OpsecState.ackState(root.find("dns.links_default_route")) === "" && OpsecState.nIssue === 1)
                OpsecState.runAudit(); break
            case 5:
                root.check("audit runs with --save by default, exit 3 accepted", root.calls().indexOf("--json audit --save") >= 0 && OpsecState.report?.operation?.id === "20261208T120000.000Z-13" && !OpsecState.error)
                OpsecState.tab = "history"; break
            case 6:
                root.check("history lists the new report first", OpsecState.history?.entries?.[0]?.id === "20261208T120000.000Z-13")
                shot("opsec-history"); OpsecState.setBaseline("20261205T090000.000Z-12"); break
            case 7:
                root.check("baseline set via CLI", root.calls().indexOf("--json baseline set 20261205T090000.000Z-12") >= 0 && OpsecState.history?.baseline_id === "20261205T090000.000Z-12")
                OpsecState.view("20261201T090000.000Z-11"); break
            case 8:
                root.check("older report viewable, not acknowledgeable", OpsecState.report?.operation?.id === "20261201T090000.000Z-11" && !OpsecState.viewingLatest)
                OpsecState.keepHistory = false; OpsecState.skipSiblings = true; OpsecState.runAudit(); break
            case 9:
                root.check("switches change argv (no --save, --dry-run)", OpsecState.auditing && root.calls().indexOf("--json --dry-run audit") >= 0)
                shot("opsec-running"); OpsecState.cancel(); break
            case 10: break
            case 11:
                root.check("cancel via SIGINT shows cancelled report", OpsecState.report?.state === "cancelled" && OpsecState.unsaved && OpsecState.notice.indexOf("cancelled") >= 0)
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-opsec widget")
                running = false
            }
        }
    }
}
