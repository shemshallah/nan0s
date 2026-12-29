#!/bin/sh
# ncc_cpp_mfqual_gate.sh - qualified class names and multi-star member-pointer
# declarators:
#  - p_memptr_pending recognizes qualified chains A::B::...::*; p_memptr_parse
#    consumes the chain (qual_first_sym_lookup + class_type_lookup), validates
#    each segment is a class/union, and returns the resolved class type;
#  - p_at_funcptr_decl lookahead recognizes parenthesized qualified member
#    pointer declarators `(Outer::Inner::*name)(...)`;
#  - p_ptr_suffix, pssfp, p_funcptr_type and p_funcptr_decl all use
#    p_memptr_parse, so qualified member pointers work in data/member-function
#    fields, local/global variables, typedef/using aliases and casts;
#  - pssfp counts every pointer star in W_FPM_STARS and wraps the resulting
#    TY_MFUNC/TY_FUNC type with ty_ptr for extra stars, so `int (C::**p)()`
#    and `int (**fp)()` fields build pointer-to-member-pointer/pointer-to-fp
#    types (previously extra stars were ignored); pointer/data member-pointer
#    field and nested variable expressions use .*/->* with `*` dereference;
#  - pp_addr (`&Outer::Inner::member`) walks intermediate qualified class
#    prefixes with class_type_lookup before member/method lookup.
# Positive covers qualified nested-class member data/function pointer fields,
# double-star member-function/data member pointer fields, local variables,
# typedef/using aliases, const member calls, host clang++/g++ parity and native
# x86-64.  Twelve negatives cover unknown/non-class/private qualified classes,
# missing syntax, invalid pointer-to-member-pointer calls and type mismatches,
# all rejected by host compilers.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_mfqual.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_mfqual: FAIL ($*)" >&2; exit 1; }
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
for name, val in re.findall(r'^\.equ\s+(W_FPM_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not ((0xF0950 <= v <= 0xF096D) or (0xF0977 <= v <= 0xF0981)):
        sys.exit(f'{name}={hex(v)} outside W_FPM scratch range')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_mfqual_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_mfqual.expected || {
  echo "ncc_cpp_mfqual: FAIL"; diff -u src/tests/ncc_cpp_mfqual.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_mfqual: PASS positive (qualified/multi-star member pointers)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_mfqual_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_mfqual: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_mfqual: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0017" "n2 !C0017" "n3 !C0017" "n4 !C0017"
run_neg_batch "n5 !C0017" "n6 !C0058" "n7 !C0017" "n8 !C0017"
run_neg_batch "n9 !C000A" "n10 !C0048" "n11 !C0044" "n12 !C0017"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_mfqual: PASS negatives (qualified/member-pointer diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_mfqual_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_mfqual.expected ||
      { echo "ncc_cpp_mfqual: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_mfqual.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_mfqual_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_mfqual: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_mfqual.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_mfqual.expected ||
    { echo "ncc_cpp_mfqual: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_mfqual: native x64 PASS"
fi
echo "ncc_cpp_mfqual: PASS (qualified and multi-star member pointers)"
