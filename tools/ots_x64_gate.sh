#!/bin/sh
# ots_x64_gate.sh - in-core verification of a signed x64 product image.
#
# Builds the product image with the x64 GOLD, verifies the manifest/region/
# root/OTS/HMAC/anchor independently, boots it on qemu-system-x86_64, and
# requires the core itself to reject byte-level mutations before the guest is
# entered (kernel/manifest/boot: before the fetch; guest: after the fetch).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ots_x64_gate.$$"
rm -rf "$T"; mkdir -p "$T"
trap 'rm -rf "$T"; pkill -f "qemu-system-x86_64.*ots_x64_gate" 2>/dev/null || true' EXIT INT TERM

fail() { echo "ots_x64_gate: FAIL: $*" >&2; exit 1; }
QEMU=${QEMU_X64:-qemu-system-x86_64}
command -v "$QEMU" >/dev/null 2>&1 || { echo "ots_x64_gate: SKIP (no $QEMU)"; exit 0; }
[ -f src/native/nan16_x64.nan ] || { echo "ots_x64_gate: SKIP (no x64 GOLD)"; exit 0; }
[ -f src/nan/nixsched.nan ] || fail "missing product guest"

sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST=src/nan/nixsched.nan -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg"; }
cat "$T/b.bin" "$T/g.bin" > "$T/base.img"
sz=$(wc -c < "$T/base.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/base.img"
OTS_MASTER=tools/ots_dev_seed.hex sh tools/manifest_build.sh "$T/base.img" \
  > "$T/man.out" 2> "$T/man.err" || { cat "$T/man.err" >&2; fail "manifest_build"; }
sh tools/manifest_verify.sh "$T/base.img" > "$T/verify.out" 2> "$T/verify.err" ||
  { cat "$T/verify.err" >&2; fail "base manifest verification"; }
cat "$T/verify.out"

# Clean boot on x64 with in-core manifest/OTS enforcement.
truncate -s 1474560 "$T/floppy.img"
dd if="$T/base.img" of="$T/floppy.img" bs=512 count=2880 conv=notrunc status=none
cp "$T/base.img" "$T/ide.img"
rm -f "$T/clean.ser"
"$QEMU" -m 512 -boot order=a \
  -drive format=raw,if=floppy,file="$T/floppy.img",readonly=on \
  -drive format=raw,if=ide,file="$T/ide.img" \
  -display none -serial file:"$T/clean.ser" -no-reboot >/dev/null 2>&1 &
qp=$!
i=0
while [ "$i" -lt 60 ]; do
  grep -aq 'NANIX SHELL READY' "$T/clean.ser" 2>/dev/null && break
  kill -0 "$qp" 2>/dev/null || break
  sleep 1; i=$((i+1))
done
kill "$qp" 2>/dev/null || true
wait "$qp" 2>/dev/null || true
grep -aq 'NANIX SHELL READY' "$T/clean.ser" || {
  cat -v "$T/clean.ser" >&2; fail "clean x64 boot did not reach NANIX SHELL READY"; }
grep -aq 'N64 OK' "$T/clean.ser" || fail "clean x64 boot missing N64 OK"
echo "clean x64 boot: NANIX SHELL READY + N64 OK"

flip() { # img off
  old=$(od -An -tu1 -j "$2" -N1 "$1" | tr -d ' ')
  new=$((old ^ 1))
  LC_ALL=C awk -v v="$new" 'BEGIN { printf "%c", v }' |
    dd of="$1" bs=1 seek="$2" conv=notrunc status=none
}
boot_mut() { # name off
  name=$1; off=$2
  cp "$T/floppy.img" "$T/f_$name.img"
  cp "$T/ide.img" "$T/i_$name.img"
  # The boot sector loads image offsets 512..66047 from the floppy; the guest
  # starts at LBA 129 (66048) on the IDE disk.
  if [ "$off" -lt 66048 ]; then
    flip "$T/f_$name.img" "$off"
  else
    flip "$T/i_$name.img" "$off"
  fi
  rm -f "$T/$name.ser"
  "$QEMU" -m 512 -boot order=a     -drive format=raw,if=floppy,file="$T/f_$name.img",readonly=on     -drive format=raw,if=ide,file="$T/i_$name.img"     -display none -serial file:"$T/$name.ser" -no-reboot >/dev/null 2>&1 &
  qp=$!
  i=0
  while [ "$i" -lt 20 ]; do
    grep -aq '!MAN\|!OTS\|!SIG' "$T/$name.ser" 2>/dev/null && break
    grep -aq 'NANIX SHELL READY' "$T/$name.ser" 2>/dev/null && break
    kill -0 "$qp" 2>/dev/null || break
    sleep 1; i=$((i+1))
  done
  kill "$qp" 2>/dev/null || true
  wait "$qp" 2>/dev/null || true
  grep -aq 'NANIX SHELL READY' "$T/$name.ser" && fail "$name booted despite mutation"
  grep -aq '!MAN\|!OTS\|!SIG' "$T/$name.ser" || {
    cat -v "$T/$name.ser" >&2
    fail "$name was not rejected in-core"
  }
}

mut() { # name off
  name=$1; off=$2
  cp "$T/base.img" "$T/$name.img"
  flip "$T/$name.img" "$off"
  if sh tools/manifest_verify.sh "$T/$name.img" > "$T/$name.out" 2> "$T/$name.err"; then
    echo "manifest_verify unexpectedly accepted $name at $off" >&2
    fail "mutation $name accepted"
  fi
  boot_mut "$name" "$off"
  echo "$name: rejected (host + in-core)"
}
mut boot-lmax 504
mut kernel 13312
mut guest 66148
mut man-magic 61440
mut boot-digest $((61440 + 0x58))
mut root $((61440 + 0x128))
mut keyid $((61440 + 0xE8))
mut pubkey $((61440 + 0xF8))
mut signature $((61440 + 0x200))
mut hmac $((61440 + 0x148))
mut anchor-magic 65536
mut anchor-key $((65536 + 8))

echo "ots_x64_gate: PASS (in-core signed x64 image; clean boot; 12 mutations rejected)"
