#!/bin/sh
# ncc_builtinids_gate.sh - unique builtin ids and aligned_alloc/dp4b dispatch:
#  - B_DP4B (310) collided with B_ISNAN (310) and B_ALIGNED_ALLOC (311)
#    collided with B_ISINF (311); the parser's classification-builtin argument
#    check (B_ISNAN..B_FPCLASSIFY range) then treated aligned_alloc(64,100)
#    as a one-float classification call and rejected its comma/argument, and
#    runtime dispatch could route dp4b to isnan.  Renumbered B_DP4B=316 and
#    B_ALIGNED_ALLOC=317 after the classification range 310..315.
#  - gate audits all `.equ B_*` ids in src/lib/ncc.nas for duplicates.
# Positive covers C11 aligned_alloc(16/32/64) alignment/writes/free/realloc
# plus math classification macros with host clang/gcc C17 parity and native
# x86-64, and runs the DP4B builtin vector test against expected output.
# 10 negatives cover invalid classification call arity/argument types and
# non-callable aligned_alloc uses rejected by both host C compilers.
# Limits: none for this slice; no new scratch words.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_builtinids.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_builtinids: FAIL ($*)" >&2; exit 1; }
python3 - <<'AUDIT' || fail "duplicate builtin ids"
import re, collections, sys
s = open('src/lib/ncc.nas').read()
vals = collections.defaultdict(list)
for m in re.finditer(r'^\.equ\s+(B_[A-Za-z0-9_]+)\s+(\d+)', s, re.M):
    vals[int(m.group(2))].append(m.group(1))
bad = {v: names for v, names in vals.items() if len(names) > 1}
if bad:
    for v, names in sorted(bad.items()):
        print(f'B id {v}: {", ".join(names)}', file=sys.stderr)
    sys.exit(1)
for name, want in (('B_DP4B', 316), ('B_ALIGNED_ALLOC', 317)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(\d+)', s, re.M)
    if not m or int(m.group(1)) != want:
        sys.exit(f'{name} moved from {want}')
AUDIT
dups=$(python3 - <<'DUP'
import re, collections, pathlib, sys
sys.path.insert(0, 'tools')
import ncc_gate_tool as g
files = g.include_closure(pathlib.Path('src/tests/ncc_shared_driver.nas'))
labs = collections.defaultdict(list)
for p, data in files.items():
    for i, ln in enumerate(data.decode(errors='ignore').splitlines(), 1):
        m = re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln)
        if m:
            labs[m.group(1)].append(f'{p.name}:{i}')
known = {'bfrm_d', 'fne_done', 'nfe_d'}
print(' '.join(k for k, v in labs.items() if len(v) > 1 and k not in known))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in include closure: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_builtinids_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_builtinids.expected || {
  echo "ncc_builtinids: FAIL"; diff -u src/tests/ncc_builtinids.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_dp4b_test.nas > "$T/dp.nan" 2> "$T/dp.e" || {
  cat "$T/dp.e" >&2; fail "assemble dp4b"; }
"$CLI" --img "$T/dp.nan" --mem 128 --steps 400000000 --serial > "$T/dp.out" 2> "$T/dp.err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/dp.out" > "$T/dp.got"
cmp -s "$T/dp.got" src/tests/dp4b.expected || {
  echo "ncc_builtinids: FAIL dp4b"; diff -u src/tests/dp4b.expected "$T/dp.got" | head -30
  tail -2 "$T/dp.err"; exit 1; }
echo "ncc_builtinids: PASS positive (aligned_alloc/classification/dp4b)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_builtinids_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_builtinids: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_builtinids: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0008" "n2 !C0028" "n3 !C0028" "n4 !C0048" "n5 !C0028"
run_neg_batch "n6 !C0028" "n7 !C0028" "n8 !C0048" "n9 !C0048" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_builtinids: PASS negatives (builtin/classification diagnostics)"
if command -v clang >/dev/null 2>&1 && command -v gcc >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_builtinids_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.c"
  for cc in clang gcc; do
    "$cc" -std=c17 -w "$T/pos.c" -o "$T/pos.$cc"
    "$T/pos.$cc" > "$T/pos.$cc.out"
    cmp -s "$T/pos.$cc.out" src/tests/ncc_builtinids.expected ||
      { echo "ncc_builtinids: FAIL host $cc output"; diff -u src/tests/ncc_builtinids.expected "$T/pos.$cc.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_builtinids_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.c"
    for cc in clang gcc; do
      if "$cc" -std=c17 -fsyntax-only "$T/$n.c" >/dev/null 2>&1; then
        fail "host $cc accepted negative $n"
      fi
    done
  done
  echo "ncc_builtinids: host clang/gcc PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_builtinids.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_builtinids.expected ||
    { echo "ncc_builtinids: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_builtinids: native x64 PASS"
fi
echo "ncc_builtinids: PASS (unique builtin ids; aligned_alloc/dp4b)"
