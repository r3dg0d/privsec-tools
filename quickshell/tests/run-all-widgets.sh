#!/usr/bin/env bash
# Run every widget's offscreen behaviour harness. Each line: <widget> <harness>.
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
status=0
while read -r widget harness; do
  [ -z "$widget" ] && continue
  echo "== $widget"
  bash "$here/run-widget-test.sh" "$widget" "$harness" | grep -E "CASE|PASS|FAIL|ERROR|caused" || true
  bash "$here/run-widget-test.sh" "$widget" "$harness" >/dev/null 2>&1 || status=1
done <<'LIST'
privsec-vpn vpn-harness.qml
privsec-dns dns-harness.qml
privsec-net net-harness.qml
privsec-mac mac-harness.qml
privsec-browser browser-harness.qml
privsec-shred shred-harness.qml
privsec-meta meta-harness.qml
privsec-opsec opsec-harness.qml
privsec-center center-harness.qml
privsec-character character-harness.qml
privsec-voice voice-harness.qml
LIST
exit $status
