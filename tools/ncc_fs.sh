#!/bin/sh
# Filesystem + multi-file gate: cc a path from the in-guest NPAF store, with #include.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
IMG=build/nan0s.img
[ -f "$IMG" ] || { echo "ncc_fs: SKIP (no $IMG)"; exit 77; }
T="${TMPDIR:-/tmp}/nccfs.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
K=$(printf '%s' 'cc /useinc.c' | awk '{for(i=1;i<=length($0);i++){c=substr($0,i,1); if(c==" ")c="SPACE"; printf "%s%s",(i>1?",":""),c}}')
# Space the keys so the 16-byte guest ring does not drop the tail of the
# command, and leave enough steps for the include-aware compile and run.
KEYS=""
OLDIFS=$IFS; IFS=,; set -f
for tok in $K; do KEYS="$KEYS,@2000000,$tok"; done
set +f; IFS=$OLDIFS
"$CLI" --img "$IMG" --steps 600000000 --keys "@10000000$KEYS,@2000000,ENTER" --peek 0x40000:1400 > "$T/o" 2> "$T/e" || true
grep -E '^[0-9A-F]{8}$' "$T/o" | awk '{v=strtonum("0x"$1); c=v%256; if(c>=32&&c<127)printf "%c",c; else printf " "}' > "$T/txt"
if grep -q '42' "$T/txt"; then echo "ncc_fs: PASS (path source + #include compiled and ran)"; else echo "ncc_fs: FAIL"; tail -2 "$T/e"; tail -c 300 "$T/txt"; echo; exit 1; fi
