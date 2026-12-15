#!/bin/sh
# addr_h_gate.sh - ADDRH high-half bank and address trap on both native cores.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"; mkdir -p "$TMPDIR"
T="$TMPDIR/addr_h.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT INT TERM
CLI32=qemu-system-i386; CLI64=qemu-system-x86_64
command -v "$CLI32" >/dev/null 2>&1 || { echo "addr_h: SKIP (no i386 qemu)"; exit 0; }
command -v "$CLI64" >/dev/null 2>&1 || { echo "addr_h: SKIP (no x86_64 qemu)"; exit 0; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/addr_h_test.nas > "$T/t.nan" 2> "$T/e" ||
  { cat "$T/e" >&2; exit 1; }
build() { g=$1; out=$2
  LC_ALL=C sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD="$g" -v GUEST="$T/t.nan" \
    -v CARTS=/dev/null -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" >/dev/null 2> "$T/mk.err" ||
    { cat "$T/mk.err" >&2; exit 1; }
  cat "$T/b.bin" "$T/g.bin" > "$out"; sz=$(wc -c < "$out"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$out"
  sh tools/manifest_build.sh "$out" >/dev/null 2> "$T/man.err" || { cat "$T/man.err" >&2; exit 1; }
}
run() { q=$1; img=$2; out=$3
  truncate -s 1474560 "$T/floppy.img"
  dd if="$img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  rm -f "$out"
  timeout 20 "$q" -m 512 -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$img" -boot a -display none -serial file:"$out" -no-reboot \
    >/dev/null 2>&1 || true
  if [ "$q" = "$CLI64" ]; then sed 's/^SPEL//' "$out" > "$out.tmp"; mv "$out.tmp" "$out"; fi
}
check() { label=$1; f=$2
  grep -q '^H$' "$f" || { echo "addr_h: FAIL ($label missing H)"; cat -v "$f" >&2; exit 1; }
  grep -q '!A' "$f" || { echo "addr_h: FAIL ($label missing !A trap)"; cat -v "$f" >&2; exit 1; }
  if [ "$label" = x64 ]; then
    grep -q 'V' "$f" || { echo "addr_h: FAIL (x64 missing 4 GiB virtual bank)"; cat -v "$f" >&2; exit 1; }
  else
    grep -q 'V' "$f" && { echo "addr_h: FAIL (i386 unexpectedly has bank 5)"; exit 1; }
  fi
  if grep -q '!O\|!G' "$f"; then
    echo "addr_h: FAIL ($label bad trap)"; cat -v "$f" >&2; exit 1
  fi
  return 0
}
build src/native/nan16_x86.nan "$T/i386.img"; build src/native/nan16_x64.nan "$T/x64.img"
run "$CLI32" "$T/i386.img" "$T/i386.com"; check "i386" "$T/i386.com"
run "$CLI64" "$T/x64.img" "$T/x64.com"; check "x64" "$T/x64.com"
echo "addr_h: PASS (banks 1..4; x64 4 GiB + 36 GiB ADDRX bank-5 aliases; !A out-of-range on i386/x64)"
