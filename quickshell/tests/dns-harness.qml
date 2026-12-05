//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-dns against tests/fakes/dnscheck.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/dnscheck.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; DnsView { anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: DnsState.open(); break
            case 1:
                root.check("status loaded despite exit 3 (attention)", DnsState.status?.schema_version === 1)
                root.check("summary is issue", DnsState.summary === "issue")
                root.check("two links", (DnsState.dns?.links ?? []).length === 2)
                root.check("only passive command ran", root.calls().trim() === "--json status")
                shot("dns-links"); break
            case 2: DnsState.tab = "findings"; break
            case 3: shot("dns-findings"); break
            case 4: DnsState.tab = "diagnostics"; DnsState.lookup("example.org"); break
            case 5:
                root.check("route lookup result", DnsState.route?.decisions?.[0]?.domain === "example.org")
                DnsState.runActive("latency"); break
            case 6:
                root.check("active check only when requested", root.calls().indexOf("--json latency") >= 0 && root.calls().indexOf("leaktest") < 0)
                root.check("active result stored", DnsState.active["latency"]?.state === "succeeded")
                shot("dns-diagnostics"); break
            case 7:
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-dns widget")
                running = false
            }
        }
    }
}
