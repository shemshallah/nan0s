#!/bin/sh
# ncc_cpp_ptrarray_gate.sh - pointer-to-array and array-of-function-pointer
# function parameter declarators:
#  - p_funcptr_decl/p_funcptr_type parse parenthesized pointer declarators
#    `(*name)[N]` / `(*)[N]` (pointer to array, multi-dimensional arrays via
#    p_array_suffix) after the closing ')' and wrap the array with the parsed
#    pointer layers; pfu/fpof parameter mode 4 accepts unnamed abstract
#    declarators and applies ty_param_adj (decays array-of-fp parameters);
#  - inner array suffixes `(*name[N])(params)` / `(*[N])(params)` before the
#    closing ')' build array-of-function-pointer declarators (W_PAD_N/W_PAD_DIM
#    in kdata; p_funcptr_type uses stack locals) and parameter adjustment
#    decays them to pointer-to-function-pointer;
#  - p_funcptr_param_list applies ty_param_adj to parenthesized parameter
#    types, p_param_suffix dispatches `(*` declarators to p_funcptr_type so
#    struct field function/member-function pointer parameter lists also accept
#    pointer-to-array and array-of-fp parameters; local first declarators
#    `int (*p)[N]` now parse through p_funcptr_decl;
#  - p_array_suffix rejects empty inner bounds (only the outermost dimension
#    may be omitted); ptr_array_conv_check enforces structural pointer-to-array
#    element/count compatibility in px_cast_stack (implicit/static; C-style and
#    reinterpret casts may retype) and ty_match_score (overload/argument
#    matching), reporting !C0048 on inner-dimension mismatches;
#  - new scratch W_PAD_N 0xF0955 and W_PAD_DIM 0xF0956..0xF095D.
# Positive covers free/member/out-of-line methods and constructors with named
# and abstract pointer-to-array parameters, 2D array decay, body indexing,
# pointer-to-array typedef/using declarations, function typedef/using aliases
# with pointer-to-array and array-of-fp params, function/member-function
# pointer variables and struct fields whose parameter is int (*)[3],
# array-of-function-pointer parameters (named/abstract), local function-pointer
# arrays, clang++/g++ parity and native x86-64.
# Negatives cover !C0048 inner-dimension mismatches in function pointers,
# direct calls, pointer-to-array initializers/assignments, function aliases,
# member pointers, struct fields and array-of-fp calls/elements, !C0048
# unsized inner array bounds, and !C000A missing ')' syntax.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ptrarray.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ptrarray: FAIL ($*)" >&2; exit 1; }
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
for name, val in re.findall(r'^\.equ\s+(W_PAD_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0955 <= v <= 0xF095D):
        sys.exit(f'{name}={hex(v)} outside W_PAD scratch range')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ptrarray_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2400000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ptrarray.expected || {
  echo "ncc_cpp_ptrarray: FAIL"; diff -u src/tests/ncc_cpp_ptrarray.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ptrarray: PASS positive (pointer-to-array / array-of-fp params)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ptrarray_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ptrarray: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ptrarray: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048"
run_neg_batch "n5 !C0048" "n6 !C0048" "n7 !C0048" "n8 !C0048"
run_neg_batch "n9 !C0048" "n10 !C000A" "n11 !C0048" "n12 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ptrarray: PASS negatives (inner-dimension / syntax diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_ptrarray_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_ptrarray.expected ||
      { echo "ncc_cpp_ptrarray: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_ptrarray.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_ptrarray_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_ptrarray: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_ptrarray.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_ptrarray.expected ||
    { echo "ncc_cpp_ptrarray: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ptrarray: native x64 PASS"
fi
echo "ncc_cpp_ptrarray: PASS (pointer-to-array and array-of-function-pointer parameters)"
