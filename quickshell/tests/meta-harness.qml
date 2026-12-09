//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-meta against tests/fakes/metaclean.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/metaclean.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; MetaView { id: v; anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: MetaState.open(); break
            case 1: MetaState.addFiles(["/home/user/photo.jpg", "/home/user/letter.pdf", "/home/user/song.xyz", "/home/user/photo.jpg"]); break
            case 2:
                root.check("default policy loaded", MetaState.policy === "share-online")
                root.check("staging only inspects (no scrub)", MetaState.files.length === 3 && root.calls().indexOf("scrub") < 0 && root.calls().indexOf("inspect -p share-online -- /home/user/photo.jpg /home/user/letter.pdf /home/user/song.xyz") >= 0)
                root.check("inspection shown", MetaState.inspectionCurrent && MetaState.inspection.files[0].plan.would_remove === 7)
                shot("meta-inspect"); break
            case 3: MetaState.clean(); break
            case 4:
                root.check("copy mode: no --in-place, no --force/--no-backup", /--json --progress scrub -p share-online -- /.test(root.calls()) && !/--in-place|--force|--no-backup/.test(root.calls()))
                root.check("result shows output beside original and verification", MetaState.scrub?.results?.[0]?.output === "/home/user/photo.cleaned.jpg" && MetaState.scrub.results[0].verification.integrity.passed)
                shot("meta-result"); break
            case 5: MetaState.done(); MetaState.inPlace = true; MetaState.addFiles(["/home/user/photo.jpg"]); break
            case 6:
                v.confirm.open()
                root.check("in-place needs confirmation; nothing run yet", root.calls().indexOf("--in-place") < 0); break
            case 7: shot("meta-confirm"); break
            case 8: v.confirm.close(); MetaState.clean(); break
            case 9:
                root.check("in-place keeps a backup", root.calls().indexOf("scrub -p share-online --in-place -- /home/user/photo.jpg") >= 0 && !!MetaState.scrub?.results?.[0]?.backup_id)
                MetaState.done(); MetaState.tab = "backups"; MetaState.loadBackups(); break
            case 10: MetaState.planRestore("photo.jpg.20261208T100000.aaaaaa.bak"); break
            case 11:
                root.check("restore previewed with --dry-run, confirm shown", root.calls().indexOf("--json --dry-run backups restore photo.jpg") >= 0 && v.restoreConfirm.visible && root.calls().split("\n").filter(l => l === "--json backups restore photo.jpg.20261208T100000.aaaaaa.bak").length === 0)
                shot("meta-backups"); break
            case 12: v.restoreConfirm.close(); MetaState.confirmRestore(); break
            case 13:
                root.check("restore runs after confirm and verifies", MetaState.restoreResult?.outcome === "restored" && MetaState.restoreResult.verified)
                MetaState.planRestore("old.jpg.bak"); break
            case 14:
                root.check("refused restore is shown, never confirmed", MetaState.restoreResult?.outcome === "refused" && !MetaState.restorePlan && !v.restoreConfirm.visible)
                MetaState.planRestore("photo.jpg.20261208T100000.aaaaaa.bak"); break
            case 15:
                root.check("confirm reopens for a second restore", v.restoreConfirm.visible)
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-meta widget")
                running = false
            }
        }
    }
}
