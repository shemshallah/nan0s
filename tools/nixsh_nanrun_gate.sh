#!/bin/sh
# nixsh_nanrun_gate.sh - NANIX shell loads a checked-in .nan tool and runs it.
#
# The committed nanfs/mkprog_test.nan is seeded into / at boot.  The Terminal
# enters `nanrun /mkprog_test.nan`; the shell reads the .nan text, parses it
# to canonical words, and n16i executes the store test.  Serial must show the
# guest P followed by the scheduler halt marker, like the in-shell asm path.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPDIR="${TMPDIR:-$PWD/tmp}"
mkdir -p "$TMPDIR"
T="$TMPDIR/nixsh_nanrun.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

awk -f tools/nmk.awk -v CMD=emit src/gui/gui_sched_boot.nas \
  > "$T/gui.nan" 2> "$T/emit.err"
awk -f tools/nmk.awk -v CMD=check "$T/gui.nan" 2> "$T/check.err"
grep -q 'check: 0 mismatches' "$T/check.err" || {
  echo "nixsh_nanrun: FAIL (assembler round-trip)"; cat "$T/check.err"; exit 1; }

python3 - "$T/keys.bin" <<'PY'
import sys
plain = {
    ' ': 0x39, '\n': 0x1c, '/': 0x35, '.': 0x34, ',': 0x33, '-': 0x0c,
    '=': 0x0d, ';': 0x27, "'": 0x28, '[': 0x1a, ']': 0x1b, '\\': 0x2b,
    '`': 0x29,
}
for i, c in enumerate("1234567890"):
    plain[c] = 0x02 + i
for c, sc in zip("qwertyuiop", range(0x10, 0x1a)):
    plain[c] = sc
for c, sc in zip("asdfghjkl", range(0x1e, 0x27)):
    plain[c] = sc
for c, sc in zip("zxcvbnm", range(0x2c, 0x33)):
    plain[c] = sc
shifted = {'_': 0x0c}
SHIFT_MAKE, SHIFT_BREAK = 0x2a, 0xaa
text = "nanrun /mkprog_test.nan\n"
out = bytearray()
for ch in text:
    if ch in shifted:
        out += bytes((SHIFT_MAKE, shifted[ch], SHIFT_BREAK))
    else:
        out.append(plain[ch.lower()])
open(sys.argv[1], "wb").write(out)
PY

sh tools/s1_runner.sh --img "$T/gui.nan" --mem 128 --steps 6000000000 \
    --serial --key-delay 5000000 --guest-input "$T/keys.bin" \
    > "$T/run.out" 2> "$T/run.err" || true
grep -q 'P!S' "$T/run.out" || {
  echo "nixsh_nanrun: FAIL (no guest P + halt marker)"
  tail -10 "$T/run.out"
  tail -5 "$T/run.err"
  exit 1; }
grep -q 'nanrun: no file\|nanrun: error' "$T/run.out" && {
  echo "nixsh_nanrun: FAIL (shell reported an error)"; tail -8 "$T/run.out"; exit 1; }
echo "nixsh_nanrun: PASS (nixsh /mkprog_test.nan -> nanrun -> n16i -> P)"
