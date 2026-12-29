#!/bin/sh
# ncc_cpp_nestedpta_gate.sh - direct nested function-pointer declarators
# returning pointer-to-array: int (*(*pf)(int))[3] (global/local/static/
# typedef/array/parameter forms):
#  - p_funcptr_decl detects the inner parenthesized `(*name)` opening after
#    the first outer star (single pointer layer, non-member/non-reference),
#    records base-element const in W_NPTA_C, consumes the inner star and lets
#    the normal name/parameter path run;
#  - after parameter list parsing, the W_NPTA hook consumes the outer grouping
#    ')', parses the trailing '[N]' suffix with p_array_suffix, wraps W_FPRET
#    with ty_ptr/ty_ptr_const (base const) and then builds TY_FUNC once;
#  - p_funcptr_init preserves W_FPTR_TYPE on the stack across initializer
#    expression parsing so indirect calls in initializers (int (*r)[3] =
#    gpf(1)) do not clobber the declared type;
#  - new kdata scratch W_NPTA/W_NPTA_C at 0xF0975..0xF0976.
# Positive covers global/static/local declarations, typedef alias, address
# init, const-return functions, parameters/prototypes, arrays of nested
# function pointers, direct calls/indexing/sizeof/assignment and initializer
# calls, with host clang++/g++ parity and native x86-64.  10 negatives cover
# return-dimension/const-drop/parameter/cast/pointer conversions and missing
# outer ')' or ']' diagnostics rejected by both hosts.  Limits: struct field
# members use the separate pssfp parser; abstract type-id aliases/casts use
# p_funcptr_type; inner pointer const/qualifiers and member-function-pointer
# nested forms are not covered.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_nestedpta.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_nestedpta: FAIL ($*)" >&2; exit 1; }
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
python3 - <<'SCRATCH' || fail "scratch words outside kdata window"
import re, sys
s = open('src/lib/ncc.nas').read()
for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
        sys.exit(f'{name}={hex(v)} outside kdata W window')
for name, want in (('W_NPTA', 0xF0975), ('W_NPTA_C', 0xF0976)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M)
    if not m or int(m.group(1), 0) != want:
        sys.exit(f'{name} moved outside {hex(want)}')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_nestedpta_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_nestedpta.expected || {
  echo "ncc_cpp_nestedpta: FAIL"; diff -u src/tests/ncc_cpp_nestedpta.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_nestedpta: PASS positive (direct nested function-pointer PTA declarators)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_nestedpta_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_nestedpta: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_nestedpta: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048" "n5 !C000A"
run_neg_batch "n6 !C0048" "n7 !C0048" "n8 !C0048" "n9 !C0048" "n10 !C0021"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_nestedpta: PASS negatives (nested PTA diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_nestedpta_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_nestedpta.expected ||
      { echo "ncc_cpp_nestedpta: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_nestedpta.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_nestedpta_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_nestedpta: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_nestedpta.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_nestedpta.expected ||
    { echo "ncc_cpp_nestedpta: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_nestedpta: native x64 PASS"
fi
echo "ncc_cpp_nestedpta: PASS (direct nested function-pointer PTA declarators)"
