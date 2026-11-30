#!/bin/sh
# nan0s_gui64_native_gate.sh - native x86-64 NaN core desktop + Terminal,
# first startup and persistent reboot.
#
# Builds gui_sched_boot.nas, packs it with the native nan16_x64.nan GOLD,
# boots the raw image on qemu-system-x86_64, and requires the 1024x768
# desktop/Terminal.  The first boot formats the RAM NPAF store, writes
# /persist and saves the disk snapshot; the second boot loads the snapshot
# and must reach the desktop without formatting again.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/native_gui64.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "native_gui64: FAIL: $*" >&2; exit 1; }

command -v qemu-system-x86_64 >/dev/null 2>&1 ||
  { echo "native_gui64: SKIP (no qemu-system-x86_64)"; exit 0; }
[ -f src/gui/gui_sched_boot.nas ] || fail "missing gui_sched_boot.nas"
[ -f src/native/nan16_x64.nan ] || fail "missing x64 GOLD"
[ -f tools/native_gui_boot.py ] || fail "missing native_gui_boot.py"

echo "== native x64 GUI image =="
if [ -n "${NATIVE64_IMAGE_DIR:-}" ]; then
  cp "$NATIVE64_IMAGE_DIR/system64.img" "$T/gui.img"
  cp "$NATIVE64_IMAGE_DIR/boot64.img" "$T/floppy.img"
else
  sh tools/build_wasm64.sh "$T/disks"
  cp "$T/disks/system64.img" "$T/gui.img"
  cp "$T/disks/boot64.img" "$T/floppy.img"
fi

check_ppm() {
  ppm=$1; label=$2
  [ -s "$ppm" ] || fail "$label: no framebuffer dump"
  python3 - "$ppm" "$label" <<'PY'
import sys
d = open(sys.argv[1], 'rb').read()
parts = d.split(b'\n')
if len(parts) < 3 or parts[0] != b'P6':
    raise SystemExit("%s: FAIL (not P6)" % sys.argv[2])
w, h = map(int, parts[1].split())
if (w, h) != (1024, 768):
    raise SystemExit("%s: FAIL (mode %dx%d, want 1024x768)" % (sys.argv[2], w, h))
off = len(b'P6\n%d %d\n255\n' % (w, h))
fb = d[off:]
if len(fb) < w * h * 3:
    raise SystemExit("%s: FAIL (short framebuffer)" % sys.argv[2])
total = sum(1 for b in fb if b)
term = sum(1 for y in range(40, 392) for b in fb[(y*w+60)*3:(y*w+624)*3] if b)
if total < 500000:
    raise SystemExit("%s: FAIL (framebuffer nearly blank: %d)" % (sys.argv[2], total))
if term < 5000:
    raise SystemExit("%s: FAIL (Terminal region blank: %d)" % (sys.argv[2], term))
print("%s: 1024x768 total=%d terminal=%d" % (sys.argv[2], total, term))
PY
}

check_serial() {
  ser=$1; label=$2
  grep -aq 'NaN/0S BOOT' "$ser" || { cat -v "$ser" >&2; fail "$label: missing boot banner"; }
  grep -aq 'NANIX SHELL READY' "$ser" || { cat -v "$ser" >&2; fail "$label: missing shell banner"; }
  grep -aq 'N64 OK' "$ser" || { cat -v "$ser" >&2; fail "$label: missing N64 OK"; }
}

echo "== first startup: format/seed/save =="
T1=$(python3 tools/native_gui_boot.py qemu-system-x86_64 "$T/gui.img" \
  "$T/floppy.img" "$T/first.ser" "$T/first.ppm" "$T/first.mon" S 40) ||
  fail "first startup marker S not reached"
check_serial "$T/first.ser" first
check_ppm "$T/first.ppm" first
grep -aq '^S' "$T/first.ser" || fail "first startup did not save the snapshot"

echo "== second startup: load snapshot =="
T2=$(python3 tools/native_gui_boot.py qemu-system-x86_64 "$T/gui.img" \
  "$T/floppy.img" "$T/second.ser" "$T/second.ppm" "$T/second.mon" P 20) ||
  fail "second startup marker P not reached"
check_serial "$T/second.ser" second
check_ppm "$T/second.ppm" second
grep -aq '^P' "$T/second.ser" || fail "second startup did not load /persist"

echo "native_gui64: PASS (native x86-64 NaN core; first startup ${T1}s, snapshot reboot ${T2}s; both 1024x768 desktop+Terminal)"
