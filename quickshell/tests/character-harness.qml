//@ pragma UseQApplication
import Quickshell
import QtQuick
import "."
import "ui"

// Behaviour + screenshot harness for privsec-character against tests/fakes/fakeperson.
ShellRoot {
    id: root
    property var failures: []
    property int step: 0
    function check(name, cond) { console.log((cond ? "CASE ok   " : "CASE FAIL ") + name); if (!cond) failures.push(name) }
    function calls() {
        const x = new XMLHttpRequest()
        x.open("GET", "file://" + Quickshell.env("FAKE_DIR") + "/fakeperson.calls", false)
        try { x.send(); return x.responseText ?? "" } catch (e) { return "" }
    }
    function has(re) { return calls().split("\n").some(l => re.test(l)) }
    FloatingWindow {
        implicitWidth: 512; implicitHeight: 720; color: "#000000"
        PsPlate { id: plate; anchors.fill: parent; CharacterView { id: view; anchors.fill: parent } }
    }
    Timer {
        interval: 700; repeat: true; running: true
        readonly property string shotDir: Quickshell.env("PS_SHOT_DIR") ?? ""
        function shot(n) { if (shotDir) plate.grabToImage(r => r.saveToFile(shotDir + "/" + n + ".png")) }
        onTriggered: {
            switch (root.step++) {
            case 0: CharacterState.open(); break
            case 1:
                root.check("config, quota and library loaded on open", !!CharacterState.config && CharacterState.freeLeft === 97 && CharacterState.limit === 10)
                root.check("opening runs no generation and no paid job", !root.has(/^--json (identity|portrait)/))
                CharacterState.tab = "create"; CharacterState.loadOptions()
                CharacterState.setCreate("count", 3); CharacterState.setCreate("seed", "s1"); CharacterState.setCreate("tag", "qa")
                break
            case 2:
                root.check("countries loaded from options", (CharacterState.options?.countries ?? []).length === 2)
                CharacterState.generate(); break
            case 3:
                root.check("generate saves with the chosen settings", root.has(/^--json identity --save -n 3 --country us --name-set american --gender random --min-age 19 --max-age 85 --seed s1 --bio --tag qa$/))
                root.check("three new profiles listed", CharacterState.recent.length === 3 && CharacterState.characters.length === 3)
                break
            case 4: shot("character-create"); break
            case 5:
                CharacterState.tab = "library"
                CharacterState.toggleFavorite(CharacterState.characters[0])
                break
            case 6:
                CharacterState.addTag(CharacterState.characters[0], "hero")
                break
            case 7:
                root.check("favourite and tag saved", CharacterState.characters[0].favorite && CharacterState.characters[0].tags.indexOf("hero") >= 0)
                CharacterState.select(""); break
            case 8: shot("character-library"); break
            case 9: CharacterState.select(CharacterState.characters[0].id); break
            case 10: shot("character-detail"); break
            case 11:
                CharacterState.tab = "portrait"; CharacterState.searchModels("")
                break
            case 12:
                root.check("model browser lists models", CharacterState.models.length === 2)
                CharacterState.chooseModel("fal-ai/flux/schnell"); break
            case 13:
                root.check("model price shown from fakeperson", CharacterState.modelInfo?.price?.unit === "megapixels")
                CharacterState.setPortrait("size", "portrait_4_3")
                CharacterState.estimatePortrait(); break
            case 14:
                root.check("estimate before any paid call", CharacterState.estimate?.estimate?.cost === 0.003 && !root.has(/ --yes /))
                root.check("estimate passes the chosen size", root.has(/portrait \S+ --model fal-ai\/flux\/schnell --size portrait_4_3 --num-images 1 --estimate$/))
                view.confirm.open(); break
            case 15:
                root.check("confirmation shows cost and budget", view.confirm.visible && view.confirm.details.some(d => d.indexOf("$10.00 limit") >= 0))
                shot("character-portrait-confirm"); break
            case 16: view.confirm.confirmed(); break
            case 17: case 18: break
            case 19:
                root.check("portrait generated after confirmation", CharacterState.portraitResult?.state === "succeeded" && root.has(/ --yes --progress$/))
                root.check("gallery and spend updated", CharacterState.selected?.portraits.length === 1 && CharacterState.spent === 0.003)
                shot("character-portrait-result"); break
            case 20:
                CharacterState.setPortrait("seed", "999"); CharacterState.estimatePortrait(); break
            case 21: CharacterState.confirmPortrait(); break
            case 22:
                root.check("portrait running shows progress", CharacterState.portraitRunning && CharacterState.progress?.event === "queued")
                CharacterState.cancelPortrait(); break
            case 23: case 24: break
            case 25:
                root.check("cancel reports not charged", CharacterState.portraitResult?.state === "cancelled" && CharacterState.notice.indexOf("not charged") >= 0)
                CharacterState.tab = "library"; view.deleteConfirm.confirmed(); break
            case 26:
                root.check("delete only through confirmation, with --yes", root.has(/^--json library delete \S+ --yes$/) && CharacterState.characters.length === 2)
                CharacterState.exportLibrary("csv"); break
            case 27:
                root.check("export writes a new file in Downloads", root.has(/library export --format csv -o .*\/Downloads\/fakeperson-\d{8}T\d{6}\.csv$/))
                CharacterState.discardRecent(); break
            case 28: case 29: break
            case 30:
                root.check("discard removes the remaining new profiles", CharacterState.characters.length === 0 && CharacterState.error === "")
                console.log(root.failures.length ? "FAILURE " + root.failures.length + " case(s)" : "PASS privsec-character widget")
                running = false
            }
        }
    }
}
