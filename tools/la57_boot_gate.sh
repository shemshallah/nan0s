#!/bin/sh
# la57_boot_gate.sh - the x64 core must boot under both page-table roots.
#
# Builds a signed x64 product image and boots it twice: default QEMU CPU
# (4-level fallback, CR4.LA57 clear) and -cpu max,la57=on (5-level root,
# CR4.LA57 set).  Both must reach NANIX SHELL READY and N64 OK.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/la57_boot.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

QEMU=${QEMU_X64:-qemu-system-x86_64}
command -v "$QEMU" >/dev/null 2>&1 || { echo "la57_boot_gate: SKIP (no $QEMU)"; exit 0; }
[ -f src/native/nan16_x64.nan ] || { echo "la57_boot_gate: SKIP (no x64 GOLD)"; exit 0; }
[ -f src/nan/nixsched.nan ] || { echo "la57_boot_gate: FAIL (missing guest)"; exit 1; }

fail() { echo "la57_boot_gate: FAIL: $*" >&2; exit 1; }

sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
  -v GUEST=src/nan/nixsched.nan -v CARTS=/dev/null \
  -v OUTB="$T/b.bin" -v OUTG="$T/g.bin" 2> "$T/mk.err" ||
  { cat "$T/mk.err" >&2; fail "mkimg"; }
cat "$T/b.bin" "$T/g.bin" > "$T/base.img"
sz=$(wc -c < "$T/base.img"); rem=$((sz % 512))
[ "$rem" -eq 0 ] || truncate -s $((sz + 512 - rem)) "$T/base.img"
OTS_MASTER=tools/ots_dev_seed.hex sh tools/manifest_build.sh "$T/base.img" \
  > "$T/man.out" 2> "$T/man.err" || { cat "$T/man.err" >&2; fail "manifest"; }
truncate -s 1474560 "$T/floppy.img"
dd if="$T/base.img" of="$T/floppy.img" bs=512 count=2880 conv=notrunc status=none
cp "$T/base.img" "$T/ide.img"

check_mode() { # name cpu-bit cpu-args
  name=$1; want=$2; cpu=$3
  rm -f "$T/$name.ser" "$T/$name.mon"
  # shellcheck disable=SC2086
  "$QEMU" -m 512 $cpu -boot order=a \
    -drive format=raw,if=floppy,file="$T/floppy.img",readonly=on \
    -drive format=raw,if=ide,file="$T/ide.img" \
    -display none -serial file:"$T/$name.ser" \
    -monitor unix:"$T/$name.mon",server=on,wait=off -no-reboot \
    >/dev/null 2>&1 &
  qp=$!
  i=0
  while [ "$i" -lt 60 ]; do
    grep -aq 'NANIX SHELL READY' "$T/$name.ser" 2>/dev/null && break
    grep -aq '!MAN\|!OTS\|!SIG' "$T/$name.ser" 2>/dev/null && break
    kill -0 "$qp" 2>/dev/null || break
    sleep 1; i=$((i+1))
  done
  grep -aq 'NANIX SHELL READY' "$T/$name.ser" ||
    { kill "$qp" 2>/dev/null || true; wait "$qp" 2>/dev/null || true;
      cat -v "$T/$name.ser" >&2; fail "$name did not reach NANIX SHELL READY"; }
  grep -aq 'N64 OK' "$T/$name.ser" || fail "$name missing N64 OK"
  python3 - "$T/$name.mon" "$want" "$name" <<'PY'
import re, socket, sys, time
path, want, name = sys.argv[1], int(sys.argv[2], 16), sys.argv[3]
s = socket.socket(socket.AF_UNIX); s.settimeout(3)
s.connect(path); time.sleep(0.2)
try: s.recv(8192)
except Exception: pass
s.sendall(b'info registers\n'); time.sleep(0.3)
out = b''
for _ in range(8):
    try: out += s.recv(8192)
    except Exception: break
s.close()
m = re.search(rb'CR4=([0-9a-fA-F]+)', out)
if not m:
    print('la57_boot_gate: no CR4 in monitor output', file=sys.stderr)
    print(out.decode(errors='replace'), file=sys.stderr)
    sys.exit(1)
cr4 = int(m.group(1), 16)
if bool(cr4 & 0x1000) != bool(want):
    print(f'la57_boot_gate: {name}: CR4=0x{cr4:x}, want LA57={bool(want)}', file=sys.stderr)
    sys.exit(1)
print(f'{name}: CR4=0x{cr4:x} LA57={bool(cr4 & 0x1000)}')
PY
  kill "$qp" 2>/dev/null || true
  wait "$qp" 2>/dev/null || true
}

check_mode pg4 0x0 ""
check_mode pg5 0x1000 "-cpu max,la57=on"
echo "la57_boot_gate: PASS (4-level fallback and 5-level LA57 boots)"
