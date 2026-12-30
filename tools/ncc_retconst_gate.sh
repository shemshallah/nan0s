#!/bin/sh
# ncc_retconst_gate.sh - top-level return-type cv on functions and
# function/member-function-pointer types:
#  - TY_FUNC TY_SIGN bit 5 records top-level const on a function return type
#    via ty_func_is_retconst/ty_func_set_retconst; ty_func_same compares it;
#  - p_func captures return const in W_FUN_RETCONST (except ctors/dtors),
#    stamps SY_USED bit 0x00080000, and ty_func_from_sym/ty_func_from_method
#    propagate it; deferred method/conversion records save it in word 158 and
#    friend records in W_FR_RETCONST/word 158 for replay;
#  - p_funcptr_decl (W_FP_RETCONST), p_funcptr_type (W_FPT_RETCONST, saved
#    across recursive parameter type parsing), p_func_type_from_params
#    (W_FT_RETCONST), pssfp (W_FPM_BCONST cleared when nested PTA consumes
#    base const) and pde_out_static_ptr (W_FPM_DEFCONST) stamp return const
#    on constructed function types;
#  - ptr_const_check validates complete member-function-pointer signatures
#    through ty_func_same/ty_func_noexc_rel (allowing noexcept removal);
#  - positive covers const/non-const scalar and noexcept returns, typedef and
#    using function aliases, static member function pointers and out-of-line
#    definitions, struct function-pointer fields, const member-function
#    pointers, inline/out-of-line/friend/static methods and conversion
#    operators with host clang++/g++ C++17 parity and native x86-64;
#  - 10 negatives cover function-pointer init/assignment/argument/pointer-
#    variable return-const drops and additions, static member out-of-line
#    definition mismatches, function typedef mismatch and member-function-
#    pointer signature mismatches (!C0048/!C000B), rejected by both hosts.
#    Limits: declaration-vs-definition conflicts differing only in return cv,
#    pointer-return top-level const syntax and volatile return cv remain
#    pre-existing limitations; new scratch W_FUN_RETCONST 0xF09E4,
#    W_FP_RETCONST 0xF09E5, W_FPT_RETCONST 0xF09E6, W_FT_RETCONST 0xF09E7,
#    W_FPM_DEFCONST 0xF09E8, W_FR_RETCONST 0xF09E9.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_retconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_retconst: FAIL ($*)" >&2; exit 1; }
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
for fn in ('src/lib/ncc.nas', 'src/lib/mpp.nas'):
    s = open(fn).read()
    for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
        v = int(val, 0)
        if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
            sys.exit(f'{fn}: {name}={hex(v)} outside kdata W window')
for name, want in (('W_FUN_RETCONST', 0xF09E4), ('W_FP_RETCONST', 0xF09E5),
                   ('W_FPT_RETCONST', 0xF09E6), ('W_FT_RETCONST', 0xF09E7),
                   ('W_FPM_DEFCONST', 0xF09E8), ('W_FR_RETCONST', 0xF09E9)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(0x[0-9A-Fa-f]+|[0-9]+)', open('src/lib/ncc.nas').read(), re.M)
    if not m or int(m.group(1), 0) != want:
        sys.exit(f'{name} moved outside {hex(want)}')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_retconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_retconst.expected || {
  echo "ncc_retconst: FAIL"; diff -u src/tests/ncc_retconst.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_retconst: PASS positive (return-type cv matching)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_retconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_retconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_retconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048" "n5 !C0048"
run_neg_batch "n6 !C000B" "n7 !C000B" "n8 !C0048" "n9 !C0048" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_retconst: PASS negatives (return-type cv mismatches)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_retconst_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_retconst.expected ||
      { echo "ncc_retconst: FAIL host $cxx output"; diff -u src/tests/ncc_retconst.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_retconst_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_retconst: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_retconst.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_retconst.expected ||
    { echo "ncc_retconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_retconst: native x64 PASS"
fi
echo "ncc_retconst: PASS (top-level function return const)"
