import QtQuick
import Quickshell.Io

// Runs one backend command asynchronously and tracks its state honestly.
//
//   status: "idle" | "running" | "succeeded" | "failed" | "cancelled" | "timed_out"
//
// With `expectJson`, stdout must be a single JSON document; anything else is
// a failure (never treated as an empty success). The UI thread is never
// blocked. Commands are argv arrays — no shell, no string interpolation.
Item {
    id: job
    property var command: []
    property bool expectJson: true
    property int timeoutMs: 120000
    property string status: "idle"
    property var result: null
    property string output: ""
    property string errorText: ""
    property int exitCode: -1
    property date startedAt
    property date finishedAt
    readonly property bool running: status === "running"
    property bool _cancelRequested: false
    property bool _timedOut: false
    property bool _exited: false
    signal finished(string status)
    visible: false

    function run(cmd) {
        if (running) return false
        const argv = cmd ?? command
        if (!Array.isArray(argv) || argv.length === 0) {
            errorText = "no command"; status = "failed"; finished(status); return false
        }
        _cancelRequested = false
        _timedOut = false
        result = null
        output = ""
        errorText = ""
        exitCode = -1
        _exited = false
        startedAt = new Date()
        proc.command = argv
        status = "running"
        proc.running = true
        if (timeoutMs > 0) timer.restart()
        startCheck.restart()
        return true
    }

    // Quickshell reports no exit for a program that fails to start (for
    // example, not installed). Detect that instead of staying "running".
    Timer {
        id: startCheck
        interval: 150
        onTriggered: {
            if (job.running && !proc.running && !job._exited) {
                timer.stop()
                job.errorText = "could not start " + String(proc.command[0]) + " (is it installed?)"
                job.finishedAt = new Date()
                job.status = "failed"
                job.finished(job.status)
            }
        }
    }

    function cancel() {
        if (!running) return
        _cancelRequested = true
        proc.running = false   // Quickshell sends SIGTERM
    }

    Timer {
        id: timer
        interval: job.timeoutMs
        onTriggered: if (job.running) { job._timedOut = true; proc.running = false }
    }

    Process {
        id: proc
        stdout: StdioCollector { id: out; waitForEnd: true }
        stderr: StdioCollector { id: err; waitForEnd: true }
        onExited: (code, exitStatus) => {
            if (!job.running) return
            job._exited = true
            timer.stop()
            job.exitCode = code
            job.output = out.text
            job.finishedAt = new Date()
            const stderrTail = err.text.trim().split("\n").slice(-3).join("\n")
            if (job._cancelRequested) {
                job.status = "cancelled"
            } else if (job._timedOut) {
                job.errorText = "timed out after " + Math.round(job.timeoutMs / 1000) + " s"
                job.status = "timed_out"
            } else {
                let parsed = null
                let parseError = ""
                if (job.expectJson) {
                    try { parsed = JSON.parse(out.text) } catch (e) { parseError = "output was not valid JSON" }
                }
                job.result = parsed
                // Tools use non-zero exits to signal findings; keep parsed JSON
                // either way, but a missing/invalid document is a failure.
                if (job.expectJson && parseError) {
                    job.errorText = parseError + (stderrTail ? ": " + stderrTail : "")
                    job.status = "failed"
                } else if (!job.expectJson && code !== 0) {
                    job.errorText = stderrTail || ("exit code " + code)
                    job.status = "failed"
                } else {
                    job.status = "succeeded"
                }
            }
            job.finished(job.status)
        }
    }
}
