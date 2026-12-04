#!/usr/bin/env bash
# Assemble an installable iNiR widget: the widget's files plus a private copy
# of the shared ui/ library (iNiR loads each widget from its own folder, so
# the library cannot be imported from elsewhere).
#   usage: assemble.sh <widget-name> <output-dir>
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
name=$1
out=$2
src="$here/widgets/$name"
[ -f "$src/widget.json" ] || { echo "no widget '$name'" >&2; exit 2; }
mkdir -p "$out"
cp -r "$src"/. "$out"/
rm -rf "$out/ui"
cp -r "$here/ui" "$out/ui"
echo "$out"
