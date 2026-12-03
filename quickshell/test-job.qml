import Quickshell
import QtQuick
import "ui"

// Behaviour test for PsJob: outcomes must be reported honestly.
ShellRoot {
    id: root
    property int step: 0
    property var failures: []
    readonly property var cases: [
        { name: "valid JSON succeeds", cmd: ["printf", "{\"a\":1}"], expect: "succeeded", check: j => j.result && j.result.a === 1 },
        { name: "invalid JSON fails", cmd: ["printf", "not json"], expect: "failed", check: j => j.result === null && j.errorText.length > 0 },
        { name: "empty output fails", cmd: ["true"], expect: "failed" },
        { name: "nonzero exit with JSON keeps result", cmd: ["sh", "-c", "printf '{\"x\":2}'; exit 3"], expect: "succeeded", check: j => j.exitCode === 3 && j.result.x === 2 },
        { name: "nonzero exit without JSON mode fails", cmd: ["false"], expect: "failed", json: false },
        { name: "cancel is reported as cancelled", cmd: ["sleep", "5"], expect: "cancelled", cancelAfter: 200 },
        { name: "timeout is reported as timed_out", cmd: ["sleep", "5"], expect: "timed_out", timeout: 300 },
        { name: "missing program fails", cmd: ["/nonexistent/privsec-tool"], expect: "failed" }
    ]
    PsJob { id: job }
    Timer { id: canceller; onTriggered: job.cancel() }
    Timer { id: watchdog; interval: 8000; onTriggered: root.fail(root.cases[root.step].name + ": no result (watchdog)") }
    function fail(msg) { console.log("CASE FAIL", msg); failures.push(msg); next() }
    function start() {
        const c = cases[step]
        job.expectJson = c.json ?? true
        job.timeoutMs = c.timeout ?? 120000
        watchdog.restart()
        job.run(c.cmd)
        if (c.cancelAfter) { canceller.interval = c.cancelAfter; canceller.restart() }
    }
    function next() {
        watchdog.stop()
        step++
        if (step < cases.length) Qt.callLater(start)
        else console.log(failures.length ? "FAIL " + failures.length + " case(s)" : "PASS all PsJob cases")
    }
    Connections {
        target: job
        function onFinished(status) {
            const c = root.cases[root.step]
            if (status !== c.expect) return root.fail(c.name + ": got " + status + " (" + job.errorText + ")")
            if (c.check && !c.check(job)) return root.fail(c.name + ": check failed")
            console.log("CASE ok  ", c.name)
            root.next()
        }
    }
    Component.onCompleted: start()
}
