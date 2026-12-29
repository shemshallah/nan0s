#!/bin/sh
# ncc_cpp_ptafqual_gate.sh - pointer cv-qualifiers in pointer-to-array,
# function-pointer and member-function-pointer struct/class fields:
#   int (* const p)[3];  const int (* const cp)[3];
#   int (* const *pp)[3];  int (** const qq)[3];
#   int (* const * const both)[3];  int (* const a[2])[3];
#   int (* const f)(int);  int (* const *fp2)(int);
#   int (M::* const mp)() const;
#  - pssfp_qual_note consumes optional const/volatile/restrict qualifiers
#    after each pointer star in parenthesized field declarators via
#    p_fp_ptr_quals, records per-layer const bits in
#    W_FPM_DECMASK/W_FPM_DECBIT (0xF0984/0xF0985), and leaves the last
#    star's const as the top-level object flag in W_FPM_OBJCONST (0xF0986);
#  - pssfp_nm marks the member symbol const (SY_USED 0x80000000) when the
#    top-level pointer object is const, so existing member const checks
#    reject reassigning const PTA/function/member-function pointer fields,
#    including through inheritance and array elements;
#  - plain PTA, function-pointer and member-function-pointer field paths
#    build the first parsed star as the base pointer then wrap remaining
#    layers using ty_ptr_const when the inner pointer layer is const; inner
#    const pointer layers integrate with ptr_const_check and dereference
#    lvalue constness.
# Positive covers top-level object const and base-element const combinations,
# inner pointer const layers, pointers to const function pointers, const
# member-function pointer fields, array-of-const-pointer fields, default
# initializers, constructor/aggregate/copy initialization, reads and valid
# inner-pointer/pointee writes, sizeof, host clang++/g++ parity and native
# x86-64.  10 negatives cover const field reassignment, inherited const
# fields, writes through pointer-to-const-pointer and pointer-to-const-
# function-pointer fields, implicit inner-const conversion drops, const
# function/member-function pointer reassignment and const array elements,
# all rejected by both hosts with !C000B.  Limits: nested member-function-
# pointer PTA forms, qualifiers inside nested direct function-pointer PTA
# fields, static data members with parenthesized pointer-to-array
# declarators and non-const-aware volatile/restrict semantics remain open.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ptafqual.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ptafqual: FAIL ($*)" >&2; exit 1; }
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
for name, want in (('W_FPM_DECMASK', 0xF0984), ('W_FPM_DECBIT', 0xF0985),
                   ('W_FPM_OBJCONST', 0xF0986)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M)
    if not m or int(m.group(1), 0) != want:
        sys.exit(f'{name} moved outside {hex(want)}')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ptafqual_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ptafqual.expected || {
  echo "ncc_cpp_ptafqual: FAIL"; diff -u src/tests/ncc_cpp_ptafqual.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ptafqual: PASS positive (PTA/function/member-pointer field qualifiers)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ptafqual_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ptafqual: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ptafqual: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C000B" "n2 !C000B" "n3 !C000B" "n4 !C000B" "n5 !C000B"
run_neg_batch "n6 !C000B" "n7 !C000B" "n8 !C000B" "n9 !C000B" "n10 !C000B"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ptafqual: PASS negatives (field pointer cv diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_ptafqual_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_ptafqual.expected ||
      { echo "ncc_cpp_ptafqual: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_ptafqual.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_ptafqual_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_ptafqual: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_ptafqual.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_ptafqual.expected ||
    { echo "ncc_cpp_ptafqual: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ptafqual: native x64 PASS"
fi
echo "ncc_cpp_ptafqual: PASS (pointer qualifiers in PTA/function-pointer fields)"
