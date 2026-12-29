#!/bin/sh
# ncc_fpclass_gate.sh - C17 math.h classification functions/macros:
#  - builtins isnan/isinf/isfinite/isnormal/signbit/fpclassify registered with
#    typed argument handling: pp_arg_norm_emit recognizes classification
#    builtin ids (B_ISNAN..B_FPCLASSIFY), preserves binary64 argument pairs,
#    promotes float to double, and rejects non-floating arguments (!C0048);
#  - fp_classify_arg inspects W_CALLWORDS to pop either a binary64 hi/lo pair
#    or binary32 word and classifies NaN/infinity/zero/subnormal/normal plus
#    sign bit; handlers return 1/0 or FP_* enum values;
#  - positive covers all classes for positive/negative double and float bit
#    patterns, literals, expressions/conditionals, fpclassify enum comparisons,
#    host clang/gcc parity and native x86-64;
#  - 12 negatives cover missing ')'/args, extra args, integer/pointer/undeclared
#    arguments and malformed expression syntax, rejected by host C compilers.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_fpclass.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_fpclass: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
python3 - <<'SCRATCH' || fail "scratch words outside kdata window"
import re, sys
s = open('src/lib/ncc.nas').read()
for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
        sys.exit(f'{name}={hex(v)} outside kdata W window')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_fpclass_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_fpclass.expected || {
  echo "ncc_fpclass: FAIL"; diff -u src/tests/ncc_fpclass.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_fpclass: PASS positive (binary32/binary64 classification)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_fpclass_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_fpclass: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_fpclass: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C000A" "n2 !C0028" "n3 !C0028" "n4 !C0048"
run_neg_batch "n5 !C0048" "n6 !C0006" "n7 !C0028" "n8 !C0007"
run_neg_batch "n9 !C0018" "n10 !C0007" "n11 !C0028" "n12 !C000A"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_fpclass: PASS negatives (classification diagnostics)"
if command -v clang >/dev/null 2>&1 && command -v gcc >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_fpclass_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.c"
  for cc in clang gcc; do
    "$cc" -std=c17 -w "$T/pos.c" -o "$T/pos.$cc"
    "$T/pos.$cc" > "$T/pos.$cc.out"
    cmp -s "$T/pos.$cc.out" src/tests/ncc_fpclass.expected ||
      { echo "ncc_fpclass: FAIL host $cc output"; diff -u src/tests/ncc_fpclass.expected "$T/pos.$cc.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_fpclass_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.c"
    for cc in clang gcc; do
      if "$cc" -std=c17 -fsyntax-only "$T/$n.c" >/dev/null 2>&1; then
        fail "host $cc accepted negative $n"
      fi
    done
  done
  echo "ncc_fpclass: host clang/gcc PASS"
fi
if command -v qemu-system-x86_64 >/dev/null 2>&1; then
  sh tools/mkimg_nan_compat.sh -v NOTOC=1 -v GOLD=src/native/nan16_x64.nan \
    -v GUEST="$T/a.nan" -v CARTS=/dev/null -v OUTB="$T/b" -v OUTG="$T/g" \
    > "$T/mk.log" 2>&1 || { cat "$T/mk.log"; exit 1; }
  cat "$T/b" "$T/g" > "$T/full.img"
  sz=$(wc -c < "$T/full.img"); rem=$((sz % 512))
  [ "$rem" -eq 0 ] || dd if=/dev/zero bs=1 count=$((512 - rem)) >> "$T/full.img" 2>/dev/null
  sh tools/manifest_build.sh "$T/full.img" >/dev/null 2>&1
  truncate -s 1474560 "$T/floppy.img"
  dd if="$T/full.img" of="$T/floppy.img" conv=notrunc bs=512 count=2880 status=none
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_fpclass.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_fpclass.expected ||
    { echo "ncc_fpclass: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_fpclass: native x64 PASS"
fi
echo "ncc_fpclass: PASS (math classification functions)"
