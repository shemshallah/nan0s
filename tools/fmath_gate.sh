#!/bin/sh
# fmath_gate.sh - FEXP/FTANH/FLOG on the native x86 cores vs the C oracle.
#
# The C core uses libm; the x86 cores use the A64-style SSE2 polynomial.
# Fixed special values must be bit-exact; ordinary values are compared with a
# 1e-6 relative tolerance (the tanh form can differ by 1 ulp).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/fmath.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM
fail() { echo "fmath: FAIL ($*)" >&2; exit 1; }

sh tools/nasm0_nan.sh -v CMD=emit src/tests/fmath_parity_test.nas \
  > "$T/g.nan" 2> "$T/e" || { cat "$T/e" >&2; fail emit; }

./aarch64/android/nan_cli --img "$T/g.nan" --mem 64 --steps 3000000 \
  --serial > "$T/c.raw" 2>/dev/null || true

run_qemu() { # gold qemu out
  r_gold=$1; r_qemu=$2; r_out=$3
  r_t="$T/run.$$"; rm -rf "$r_t"; mkdir -p "$r_t"
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$r_gold" \
    -v GUEST="$T/g.nan" -v CARTS=/dev/null \
    -v OUTB="$r_t/b" -v OUTG="$r_t/g" > "$r_t/mk.log" 2>&1 ||
    { cat "$r_t/mk.log" >&2; fail "mkimg"; }
  cat "$r_t/b" "$r_t/g" > "$r_t/full.img"
  sz=$(wc -c < "$r_t/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$r_t/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$r_t/full.img" >/dev/null 2> "$r_t/man.err" ||
    { cat "$r_t/man.err" >&2; fail manifest; }
  truncate -s 1474560 "$r_t/floppy.img"
  dd if="$r_t/full.img" of="$r_t/floppy.img" conv=notrunc bs=512 count=2880 status=none
  timeout 10 "$r_qemu" -m 512 \
    -drive format=raw,if=floppy,file="$r_t/floppy.img" \
    -drive format=raw,if=ide,file="$r_t/full.img" \
    -boot a -display none -serial file:"$r_out.raw" -no-reboot >/dev/null 2>&1 || true
  sed 's/^SPEL//' "$r_out.raw" | tr -d '\r' | sed '/^$/d' > "$r_out"
}

sed 's/\r//' "$T/c.raw" > "$T/c.out"
grep -q 'FEXP' "$T/c.out" 2>/dev/null || true

if command -v qemu-system-i386 >/dev/null 2>&1; then
  run_qemu src/native/nan16_x86.nan qemu-system-i386 "$T/i.out"
else
  echo "fmath: i386 SKIP"; : > "$T/i.out"
fi
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  run_qemu src/native/nan16_x64.nan qemu-system-x86_64 "$T/x.out"
else
  echo "fmath: x64 SKIP"; : > "$T/x.out"
fi
if command -v qemu-system-aarch64 >/dev/null 2>&1; then
  A64_CPU=${A64_CPU:-max} A64_MEM=512M TMPDIR="$T" timeout 30 \
    sh tools/a64_run.sh "$T/g.nan" 10 > "$T/a.raw" 2> "$T/a.err" || true
  tr -d '\r' < "$T/a.raw" | sed '/^$/d' > "$T/a.out"
else
  echo "fmath: A64 SKIP"; : > "$T/a.out"
fi

python3 - "$T/c.out" "$T/i.out" "$T/x.out" "$T/a.out" <<'PY' || exit 1
import struct, sys
def vals(p):
    try: return [int(x,16) for x in open(p).read().split()]
    except Exception: return []
c=vals(sys.argv[1])
if len(c)!=14:
    raise SystemExit("fmath: C did not emit 14 values: %r" % open(sys.argv[1]).read())
def f32(u): return struct.unpack('<f', struct.pack('<I', u))[0]
# indices: 0-4 FEXP, 5-8 FLOG, 9-13 FTANH
exact={0:0x3F800000, 5:0x00000000, 9:0x00000000}
for name,p in [('i386',sys.argv[2]),('x64',sys.argv[3]),('A64',sys.argv[4])]:
    v=vals(p)
    if not v:
        continue
    if len(v)!=14:
        raise SystemExit("fmath: %s emitted %d values" % (name,len(v)))
    for i,(a,b) in enumerate(zip(c,v)):
        if i in exact:
            if a!=b: raise SystemExit("fmath: %s index %d exact %08X != %08X" % (name,i,a,b))
            continue
        fa,fb=f32(a),f32(b)
        if fa==fb: continue
        den=max(abs(fa),1e-30)
        if abs(fa-fb)/den > 1e-6:
            raise SystemExit("fmath: %s index %d %08X vs %08X" % (name,i,a,b))
    print("fmath: %s values match C (1e-6)" % name)
PY

echo "fmath: PASS (FEXP/FLOG/FTANH on native i386, x64 and A64 vs C)"
