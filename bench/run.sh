#!/usr/bin/env bash
# Reproducible, safe benchmarks for the PrivSec tools.
#
#   nix shell nixpkgs#hyperfine nixpkgs#imagemagick nixpkgs#exiftool -c bench/run.sh [workdir]
#
# Uses the release binaries built from this flake and only inputs generated
# in <workdir> (default: a new temporary directory). Nothing touches the
# network, the VPN, NetworkManager or polkit; tools that inspect live system
# state (dnscheck, netidentity, macrandom, mullvadctl, opsec-check audit) are
# measured at startup only. The fileshred overwrite runs on a generated
# 256 MiB file with --force (needed on SSDs, where fileshred otherwise refuses).
set -euo pipefail
here=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
B=${1:-$(mktemp -d)}; rm -rf "$B"; mkdir -p $B/home $B/sys $B/xdg/cfg $B/xdg/data $B/xdg/state
declare -A P
for n in macrandom mullvadctl dnscheck netidentity fileshred metaclean browserprivacy opsec-check privsec; do
  P[$n]=$(nix build --no-link --print-out-paths "$here#$n")/bin/$n
done
export HOME=$B/home XDG_CONFIG_HOME=$B/xdg/cfg XDG_DATA_HOME=$B/xdg/data XDG_STATE_HOME=$B/xdg/state
J=$B/json; mkdir -p $J
HF="$(command -v hyperfine) -N --style none --warmup 3"

# 1. startup (--version) for every binary
args=(); for n in macrandom mullvadctl dnscheck netidentity fileshred metaclean browserprivacy opsec-check privsec; do args+=("${P[$n]} --version"); done
$HF --export-json $J/startup.json "${args[@]}" >/dev/null

# 2. privsec list (runs every tool's --version)
mkdir -p $B/bin; for n in "${!P[@]}"; do ln -sf ${P[$n]} $B/bin/$n; done
PATH=$B/bin:/run/current-system/sw/bin PRIVSEC_QS=/nonexistent $HF --export-json $J/privsec-list.json "${P[privsec]} --json list" >/dev/null

# 3. metaclean: 12 MP JPEG with EXIF+GPS; 200 small JPEGs
magick -size 4000x3000 plasma:fractal -quality 90 $B/photo.jpg
exiftool -q -overwrite_original -Make=Cam -Model=X -GPSLatitude=51.5 -GPSLatitudeRef=N -GPSLongitude=0.1 -GPSLongitudeRef=W -Artist=Someone $B/photo.jpg
mkdir -p $B/many; for i in $(seq 200); do cp $B/photo.jpg $B/many/p$i.jpg; done
magick -size 640x480 plasma: -quality 85 $B/small.jpg; exiftool -q -overwrite_original -Make=Cam -GPSLatitude=1 -GPSLatitudeRef=N $B/small.jpg
rm -rf $B/many; mkdir -p $B/many; for i in $(seq 200); do cp $B/small.jpg $B/many/p$i.jpg; done
$HF --export-json $J/meta-inspect.json "${P[metaclean]} --json inspect $B/photo.jpg" >/dev/null
$HF --export-json $J/meta-scrub.json --prepare "rm -f $B/out.jpg" "${P[metaclean]} --json scrub -o $B/out.jpg $B/photo.jpg" >/dev/null
$HF --export-json $J/meta-inspect200.json "${P[metaclean]} --json inspect -r $B/many" >/dev/null
ls -l $B/photo.jpg | awk '{print "photo bytes", $5}'

# 4. fileshred: preview 100 files; overwrite+unlink of 256 MiB (scratch only)
mkdir -p $B/shred; for i in $(seq 100); do head -c 4096 /dev/urandom > $B/shred/f$i; done
$HF --export-json $J/shred-preview.json "${P[fileshred]} delete --preview-json -- $(ls -d $B/shred/f* | tr '\n' ' ')" >/dev/null
for run in 1 2 3; do
  head -c $((256<<20)) /dev/zero > $B/big; sync
  tok=$(${P[fileshred]} delete --preview-json --force -- $B/big | python3 -c 'import json,sys;print(json.load(sys.stdin)["confirm_token"])')
  s=$(date +%s.%N); ${P[fileshred]} --json delete --yes --confirm-token "$tok" --force -- $B/big > $J/shred-run$run.json 2>/dev/null || true; e=$(date +%s.%N)
  echo "shred256 run$run $(python3 -c "print(round($e-$s,3))")s exists_after=$([ -e $B/big ] && echo yes || echo no)"
done

# 5. browserprivacy report on a generated home (Firefox + 2 Chromium-family profiles)
H=$B/bp; mkdir -p "$H/.mozilla/firefox/t.default" "$H/.config/net.imput.helium/Default"
printf '[Profile0]\nName=default\nIsRelative=1\nPath=t.default\n' > $H/.mozilla/firefox/profiles.ini
python3 -c "
import sys;print('\n'.join(f'user_pref(\"bench.pref.{i}\", {i});' for i in range(3000)))
print('user_pref(\"network.cookie.cookieBehavior\", 0);')" > $H/.mozilla/firefox/t.default/prefs.js
printf '[Compatibility]\nLastVersion=128.0_1/1\n' > $H/.mozilla/firefox/t.default/compatibility.ini
echo '131.0.6778.85' > "$H/.config/net.imput.helium/Last Version"; echo '{}' > "$H/.config/net.imput.helium/Local State"
echo '{"webrtc":{"ip_handling_policy":"default"}}' > "$H/.config/net.imput.helium/Default/Preferences"
HOME=$H XDG_CONFIG_HOME=$H/.config BROWSERPRIVACY_SYSROOT=$B/sys $HF -i --export-json $J/browser-report.json "${P[browserprivacy]} --json report" >/dev/null || true

# summary (hyperfine 2.x JSON)
python3 - $J "$B" <<'PY'
import json,sys,glob,os
for f in sorted(glob.glob(sys.argv[1]+"/*.json")):
    if "shred-run" in f: continue
    for r in json.load(open(f))["results"]:
        w=r["summary"]["time_wall_clock"]
        cmd=r['command'].split('/bin/')[-1].replace(sys.argv[2],'…')
        print(f"{os.path.basename(f)[:-5]:15} | {cmd[:52]:52} | mean {w['mean']*1000:7.2f} ms ±{w['stddev']*1000:5.2f} | median {w['median']*1000:7.2f} | n={w['count']}")
PY
echo "results: $J"
