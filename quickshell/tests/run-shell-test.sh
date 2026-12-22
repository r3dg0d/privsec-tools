#!/usr/bin/env bash
# Load every widget the way iNiR does - its service from a folder outside the shell, with
# iNiR's `qs.*` modules (stubbed here) - in a headless compositor. Then open each panel over
# IPC, as `privsec open` does, and require that its layer surface appears.
# Then drag one with real pointer events.
#   needs: quickshell, sway (headless, no GPU), jq, python3     usage: tests/run-shell-test.sh
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
work=$(mktemp -d)
pids=()
cleanup() { for p in "${pids[@]}"; do kill "$p" 2>/dev/null || true; done; wait 2>/dev/null || true; rm -rf "$work"; }
trap cleanup EXIT
export XDG_RUNTIME_DIR="$work/run" HOME="$work/home" FAKE_DIR="$work/fake"
mkdir -p "$HOME" "$FAKE_DIR"; mkdir -m700 "$XDG_RUNTIME_DIR"
unset WAYLAND_DISPLAY DISPLAY SWAYSOCK NIRI_SOCKET HYPRLAND_INSTANCE_SIGNATURE
export PATH="$here/tests/fakes:$PATH"

shell="$work/shell"
mkdir -p "$shell"/{modules/common,services,modules/shared/background/widgets} "$work/widgets"
cat > "$shell/modules/common/Appearance.qml" <<'QML'
pragma Singleton
import QtQuick
import Quickshell
Singleton {
    readonly property bool compositorBlurActive: false
    readonly property var font: null
    readonly property var colors: ({ colPrimary: "#3174c2", colOnPrimary: "#000", colLayer1: "#0a0a0a", colLayer2: "#141414",
        colOnLayer1: "#ededed", colSubtext: "#a1a1a1", colOutline: "#454545", colError: "#c6676a" })
}
QML
echo 'singleton Appearance 1.0 Appearance.qml' > "$shell/modules/common/qmldir"
cat > "$shell/modules/shared/background/widgets/AbstractBackgroundWidget.qml" <<'QML'
import QtQuick
Item { property string configEntryName }
QML
echo 'AbstractBackgroundWidget 1.0 AbstractBackgroundWidget.qml' > "$shell/modules/shared/background/widgets/qmldir"

names=() list=""
for d in "$here"/widgets/*/; do
  n=$(basename "$d"); names+=("$n")
  bash "$here/assemble.sh" "$n" "$work/widgets/$n" > /dev/null
  main=$(jq -r .main "$d/widget.json") service=$(jq -r .service "$d/widget.json")
  list+="{ id: \"$n\", qmlPath: \"file://$work/widgets/$n/$main\", servicePath: \"file://$work/widgets/$n/$service\" },"
done
cat > "$shell/services/CustomWidgets.qml" <<QML
pragma Singleton
import QtQuick
import Quickshell
Singleton { readonly property var widgets: [$list] }
QML
echo 'singleton CustomWidgets 1.0 CustomWidgets.qml' > "$shell/services/qmldir"
cat > "$shell/shell.qml" <<'QML'
//@ pragma UseQApplication
import QtQuick
import Quickshell
import qs.services
import qs.modules.common
import qs.modules.shared.background.widgets
ShellRoot {
    Instantiator {
        model: CustomWidgets.widgets
        delegate: Loader { required property var modelData; source: modelData.servicePath }
    }
    FloatingWindow {
        implicitWidth: 600; implicitHeight: 900
        Column { Repeater { model: CustomWidgets.widgets; Loader { required property var modelData; source: modelData.qmlPath } } }
    }
}
QML

printf 'output HEADLESS-1 resolution 1280x900\n' > "$work/sway.conf"
WLR_BACKENDS=headless WLR_RENDERER=pixman WLR_LIBINPUT_NO_DEVICES=1 sway -c "$work/sway.conf" > "$work/sway.log" 2>&1 &
pids+=($!)
for _ in $(seq 300); do WAYLAND_DISPLAY=$(cd "$XDG_RUNTIME_DIR" && ls | grep -m1 -E '^wayland-[0-9]+$' || true); [ -n "$WAYLAND_DISPLAY" ] && break; sleep 0.1; done
export WAYLAND_DISPLAY
SWAYSOCK=$(ls "$XDG_RUNTIME_DIR"/sway-ipc.* | head -1); export SWAYSOCK
[ -n "$WAYLAND_DISPLAY" ] || { cat "$work/sway.log"; echo "FAIL no compositor"; exit 1; }
WAYLAND_DEBUG=client QT_QUICK_BACKEND=software quickshell --no-color -p "$shell" > "$work/log" 2>&1 &
pids+=($!)
ipc() { quickshell ipc -p "$shell" "$@"; }
for _ in $(seq 400); do [ "$(ipc show 2>/dev/null | grep -c '^target privsec')" = "${#names[@]}" ] && break; sleep 0.2; done

fail=0
# From the Wayland protocol log: the id of the widget's layer surface, once the compositor
# configured it and the panel acknowledged; and whether that surface was destroyed again.
surface_id() { grep -oE "new id zwlr_layer_surface_v1[#@][0-9]+, .*\"quickshell:$1\"" "$work/log" | tail -1 | grep -oE '_v1[#@][0-9]+' | grep -oE '[0-9]+$' || true; }
shown() { local id; id=$(surface_id "$1"); [ -n "$id" ] && grep -qE "zwlr_layer_surface_v1[#@]$id\.ack_configure" "$work/log"; }
gone() { local id; id=$(surface_id "$1"); [ -n "$id" ] && grep -qE "zwlr_layer_surface_v1[#@]$id\.destroy" "$work/log"; }
for n in "${names[@]}"; do
  short=${n#privsec-}; target="privsec${short^}"
  ok=1
  ipc call "$target" status 2>/dev/null | jq -e . > /dev/null 2>&1 || ok=0
  ipc call "$target" open > /dev/null 2>&1 || ok=0
  shown=0; for _ in $(seq 200); do shown "$n" && { shown=1; break; }; sleep 0.1; done
  [ -n "${PS_SHOT_DIR:-}" ] && [ $shown = 1 ] && command -v grim > /dev/null && { sleep 0.5; grim "$PS_SHOT_DIR/shell-$n.png"; }
  ipc call "$target" close > /dev/null 2>&1 || ok=0
  gone=0; for _ in $(seq 200); do gone "$n" && { gone=1; break; }; sleep 0.1; done
  if [ $ok$shown$gone = 111 ]; then echo "CASE ok   $n opens and closes over IPC"; else echo "CASE FAIL $n (ipc $ok, panel shown $shown, closed $gone)"; fail=1; fi
done
# ---- dragging (1280x900 output; a 512 px panel starts at x=750, y=47) ----
opened() { grep -cE "new id zwlr_layer_surface_v1.*\"quickshell:$1\"" "$work/log" || true; }
until_true() { local _; for _ in $(seq 100); do eval "$1" && return 0; sleep 0.1; done; return 1; }  # slow CI machines
check() { if until_true "$2"; then echo "CASE ok   $1"; else echo "CASE FAIL $1"; fail=1; fi; }
reopen() { local n; ipc call privsecVoice close; until_true 'gone privsec-voice'; n=$(opened privsec-voice); ipc call privsecVoice open; until_true "[ \"\$(opened privsec-voice)\" -gt $n ] && shown privsec-voice"; sleep 1.5; }
mkfifo "$work/mouse"; python3 "$here/tests/virtual-pointer.py" 1280 900 < "$work/mouse" & pids+=($!)
exec 9> "$work/mouse"
at() { mx=$1 my=$2; echo "at $mx $my" >&9; sleep 0.15; }
state="$HOME/.local/state/privsec/panels/privsec-voice.json"
pos() { jq -r '"\(.x) \(.y)"' "$state" 2>/dev/null || echo none; }
drag() { echo down >&9; sleep 0.1; for _ in 1 2 3 4 5 6 7 8; do at $((mx + $1)) $((my + $2)); done; echo up >&9; sleep 0.5; }
click() { echo down >&9; sleep 0.05; echo up >&9; sleep 0.8; }
shot() { [ -n "${PS_SHOT_DIR:-}" ] && command -v grim > /dev/null && grim "$PS_SHOT_DIR/$1.png" || true; }
reopen
at 1000 250; drag -20 10; sleep 0.5
check "dragging the panel body does not move it" '[ "$(pos)" = none ]'
at 900 75; drag -40 15
check "dragging the header moves the panel with the pointer" '[ "$(pos)" = "430 167" ]'; echo "         position: $(pos)"
shot drag-moved
reopen; shot drag-reopened
at 580 195; drag 200 200
check "it reopens where it was left, and stays on screen" '[ "$(pos)" = "760 172" ]'; echo "         position: $(pos)"
swaymsg -q '[app_id="org.quickshell"] fullscreen enable'; sleep 0.6; shot drag-over-fullscreen
n=$(opened privsec-center); at 138 84; click
check "a click beside the panel reaches the window below" '[ "$(opened privsec-center)" = $((n + 1)) ]'
ipc call privsecCenter close; sleep 0.4
at 1235 212; click
check "the close button in the header still works" 'gone privsec-voice'

# anything QML complains about in our files is a failure, even if the panel appeared
if grep -E 'WARN|ERROR' "$work/log" | grep -E 'widgets/privsec-|not a type|unavailable|TypeError|ReferenceError' | sort | uniq -c | head -30; then echo "CASE FAIL QML problems above"; fail=1; fi
[ $fail = 0 ] && echo "PASS widget shells" || { echo "FAIL widget shells"; exit 1; }
