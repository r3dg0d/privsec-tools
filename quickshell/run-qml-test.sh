#!/usr/bin/env bash
# Run a QML test harness under quickshell (offscreen) and report its result.
# Quickshell offers no quit API, so the harness prints a result line and this
# script stops the process once it appears.
#
#   usage: run-qml-test.sh <harness.qml> [timeout-seconds]
# Exit 0 when the harness prints "ALL COMPONENTS LOADED"/"PASS", 1 on
# "FAILURE"/"FAIL" or any QML load error, 2 on timeout.
set -euo pipefail
harness=$1
limit=${2:-30}
log=$(mktemp)
trap 'rm -f "$log"' EXIT
# Job control: otherwise the background job (and every backend it spawns)
# inherits SIGINT as ignored, and cancel-by-SIGINT cannot be tested.
set -m 2>/dev/null || true
QT_QPA_PLATFORM=offscreen quickshell --no-color -p "$harness" >"$log" 2>&1 &
pid=$!
status=2
for _ in $(seq $((limit * 10))); do
  if grep -qE "ALL COMPONENTS LOADED|qml: PASS" "$log"; then status=0; break; fi
  if grep -qE "FAILURE|qml: FAIL|Failed to load configuration" "$log"; then status=1; break; fi
  kill -0 "$pid" 2>/dev/null || break
  sleep 0.1
done
kill "$pid" 2>/dev/null || true
wait "$pid" 2>/dev/null || true
grep -vE "INFO: (Launching|Shell ID|Saving logs)|WAYLAND_DISPLAY|QT_QPA_PLATFORM|WARNING ---|actually running wayland" "$log" || true
[ "$status" -eq 2 ] && echo "TIMEOUT after ${limit}s" >&2
exit "$status"
