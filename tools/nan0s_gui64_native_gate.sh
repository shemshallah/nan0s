#!/bin/sh
# nan0s_gui64_native_gate.sh - native x86-64 NaN core desktop + Terminal.
#
# Builds gui_sched_boot.nas, packs it with the native nan16_x64.nan GOLD,
# boots the raw image on qemu-system-x86_64, and requires the 1024x768
# framebuffer plus the desktop/Terminal pixels.  Unlike nan0s_gui64_gate this
# runs the real native x86-64 NaN core, not the S1 C harness.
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
[ -f build/nan0s.img ] || true

echo "== native x64 GUI image =="
awk -f tools/nmk.awk -v CMD=emit src/gui/gui_sched_boot.nas \
  > "$T/gui.nan" 2> "$T/emit.err" || { cat "$T/emit.err" >&2; fail "guest assembly"; }
WORDS=$(sed -n 's/^words //p' "$T/emit.err")
[ -n "$WORDS" ] || fail "no guest word count"
[ "$WORDS" -eq 530842 ] || fail "guest is $WORDS words, want 530842"

gawk -f tools/mkimg.awk -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST="$T/gui.nan" -v CARTS=/dev/null \
  -v OUTB="$T/boot.bin" -v OUTG="$T/guest.bin" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg"; }
cat "$T/boot.bin" "$T/guest.bin" > "$T/gui.img"
sz=$(wc -c < "$T/gui.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/gui.img"
sh tools/manifest_build.sh "$T/gui.img" > "$T/man.out" 2> "$T/man.err" ||
  { cat "$T/man.err" >&2; fail "manifest"; }
truncate -s 1474560 "$T/floppy.img"
dd if="$T/gui.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none

echo "== boot native x64 NaN core =="
set +e
( sleep "${NAN0S_NATIVE_GUI_DELAY:-45}"; echo "screendump $T/gui.ppm"; sleep 2; echo quit ) |
  timeout "${NAN0S_NATIVE_GUI_TIMEOUT:-70}" qemu-system-x86_64 -m 512 \
    -boot order=a \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$T/gui.img" \
    -display none -serial "file:$T/ser" -monitor stdio \
    > /dev/null 2> "$T/err"
set -e
[ -s "$T/ser" ] || { tail -8 "$T/err" >&2; fail "no serial output"; }
grep -aq 'NaN/0S BOOT' "$T/ser" || { cat -v "$T/ser" >&2; fail "missing boot banner"; }
grep -aq 'NANIX SHELL READY' "$T/ser" || { cat -v "$T/ser" >&2; fail "missing shell banner"; }
grep -aq 'N64 OK' "$T/ser" || { cat -v "$T/ser" >&2; fail "missing N64 OK"; }
[ -s "$T/gui.ppm" ] || { tail -8 "$T/err" >&2; fail "no framebuffer dump"; }

python3 - "$T/gui.ppm" <<'PY'
import sys
d = open(sys.argv[1], 'rb').read()
parts = d.split(b'\n')
if len(parts) < 3 or parts[0] != b'P6':
    raise SystemExit("native_gui64: FAIL (not P6)")
w, h = map(int, parts[1].split())
if (w, h) != (1024, 768):
    raise SystemExit("native_gui64: FAIL (mode %dx%d, want 1024x768)" % (w, h))
off = len(b'P6\n%d %d\n255\n' % (w, h))
fb = d[off:]
if len(fb) < w * h * 3:
    raise SystemExit("native_gui64: FAIL (short framebuffer)")
total = sum(1 for b in fb if b)
term = sum(1 for y in range(40, 392) for b in fb[(y*w+60)*3:(y*w+624)*3] if b)
if total < 500000:
    raise SystemExit("native_gui64: FAIL (framebuffer nearly blank: %d)" % total)
if term < 5000:
    raise SystemExit("native_gui64: FAIL (Terminal region blank: %d)" % term)
print("native_gui64: PASS (native x86-64 NaN core 1024x768 desktop+Terminal; total=%d terminal=%d)" % (total, term))
PY
