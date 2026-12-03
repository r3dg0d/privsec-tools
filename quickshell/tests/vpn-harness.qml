//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for the privsec-vpn widget. Copied into an
// assembled widget folder and run against fake backends (tests/fakes).
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls(file) { return file.trim() }

    FloatingWindow {
        id: win
        implicitWidth: 512
        implicitHeight: 720
        color: "#000000"
        PsPlate {
            id: plate
            anchors.fill: parent
            VpnView { id: view; anchors.fill: parent }
        }
    }

    Timer {
        id: driver
        interval: 700
        repeat: true
        running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        onTriggered: {
            switch (root.step++) {
            case 0:
                VpnState.open()
                break
            case 1:
                root.check("status report loaded (privsec.report/v1)", VpnState.report?.schema === "privsec.report/v1")
                root.check("tunnel state connected", VpnState.state === "connected" && VpnState.connected)
                root.check("relays loaded with country summary", VpnState.relays.length === 4 && VpnState.countries.length === 2)
                root.check("history loaded", VpnState.history.length === 3)
                root.check("only non-informational findings listed", VpnState.findings.length === 1 && VpnState.findings[0].id === "vpn.lockdown_off")
                root.check("no exit check before the user asks", VpnState.exitCheck === null)
                if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/vpn-relays.png"))
                VpnState.toggleFavorite("se-got-wg-002")
                break
            case 2:
                root.check("favorite added through mullvadctl", VpnState.favorites.indexOf("se-got-wg-002") >= 0)
                VpnState.verifyExit()
                break
            case 3:
                root.check("explicit exit verification shown", VpnState.exitCheck?.mullvad_exit_ip === true)
                VpnState.setLocation("se sto")
                break
            case 4:
                root.check("location set via official CLI with split argv", mullvadCalls.text().indexOf("relay set location se sto") >= 0)
                VpnState.tab = "findings"
                break
            case 5:
                if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/vpn-findings.png"))
                break
            case 6:
                VpnState.tab = "history"
                break
            case 7:
                if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/vpn-history.png"))
                break
            case 8:
                VpnState.tab = "settings"
                break
            case 9:
                if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/vpn-settings.png"))
                break
            case 10:
                VpnState.disconnect()
                break
            case 11:
                root.check("disconnect via official CLI", mullvadCalls.text().indexOf("disconnect") >= 0)
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-vpn widget")
                running = false
                break
            }
        }
    }

    // Read the fake daemon's call log.
    QtObject {
        id: mullvadCalls
        function text() {
            const x = new XMLHttpRequest()
            x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/mullvad.calls", false)
            try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
        }
    }
}
