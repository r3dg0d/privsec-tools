//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-shred against tests/fakes/fileshred.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/fileshred.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    function deletes() { return root.calls().split("\n").filter(l => l.indexOf("--yes") >= 0).length }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; ShredView { id: v; anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: ShredState.open(); ShredState.addFiles(["/home/user/report.pdf", "/home/user/notes.txt", "/home/user/report.pdf", "relative.txt"]); break
            case 1:
                root.check("staging dedupes and ignores relative paths", ShredState.files.length === 2)
                root.check("staging only previews (no --yes)", root.deletes() === 0 && root.calls().indexOf("delete --preview-json -- /home/user/report.pdf /home/user/notes.txt") >= 0)
                root.check("SSD/CoW file blocked without acknowledgement", ShredState.actionable === 1 && ShredState.blocked === 1)
                shot("shred-preview"); break
            case 2: ShredState.setMode("acknowledge"); break
            case 3:
                root.check("acknowledge re-previews with --i-understand", ShredState.previewCurrent && ShredState.actionable === 2 && root.calls().indexOf("--preview-json --i-understand --") >= 0)
                v.confirm.open(); break
            case 4:
                root.check("confirmation requires typing", v.confirm.visible && !v.confirm.armed && root.deletes() === 0)
                shot("shred-confirm"); break
            case 5: v.confirm.close(); ShredState.confirmDelete(); break
            case 6:
                root.check("delete uses the preview token, same flags, paths after --", root.calls().indexOf("--json delete --yes --confirm-token tok-ack --progress-jsonl --i-understand -- /home/user/report.pdf /home/user/notes.txt") >= 0)
                root.check("result shown honestly", ShredState.result?.files?.[0]?.outcome === "overwritten_and_unlinked" && ShredState.result?.files?.[1]?.outcome === "unlinked" && ShredState.result.guaranteed_physical_erasure === false)
                shot("shred-result"); break
            case 7: ShredState.done(); break
            case 8:
                root.check("done drops deleted files", ShredState.files.length === 0)
                ShredState.setMode("auto"); ShredState.addFiles(["/home/user/changed.txt"]); break
            case 9: ShredState.confirmDelete(); break
            case 10:
                root.check("changed since preview: nothing deleted, new preview", !ShredState.result && ShredState.notice.indexOf("changed since the preview") >= 0 && ShredState.files.length === 1)
                ShredState.clear(); ShredState.addFiles(["/home/user/big.iso"]); break
            case 11: ShredState.confirmDelete(); break
            case 12:
                root.check("progress events update the bar", ShredState.deleting && ShredState.progress.passes === 3)
                shot("shred-progress"); ShredState.cancel(); break
            case 13: break
            case 14:
                root.check("cancel via SIGINT reports incomplete, not unlinked", ShredState.result?.cancelled === true && ShredState.result?.files?.[0]?.outcome === "overwrite_incomplete")
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-shred widget")
                running = false
            }
        }
    }
}
