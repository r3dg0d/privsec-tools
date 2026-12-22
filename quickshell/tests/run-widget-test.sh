#!/usr/bin/env bash
# Assemble a widget, run its harness against fake backends, optionally save
# screenshots.   usage: tests/run-widget-test.sh <widget> <harness.qml> [shot-dir]
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
bash "$here/assemble.sh" "$1" "$work/w" >/dev/null
cp "$here/tests/$2" "$work/w/shell.qml"
cp "$here/run-qml-test.sh" "$work/w/"
export FAKE_DIR="$work/fake"
mkdir -p "$FAKE_DIR"
export PATH="$here/tests/fakes:$PATH"
export QML_XHR_ALLOW_FILE_READ=1
[ -n "${3:-}" ] && export PS_SHOT_DIR=$(cd "$3" && pwd)
cd "$work/w"
bash ./run-qml-test.sh shell.qml 120
