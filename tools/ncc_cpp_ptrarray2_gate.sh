#!/bin/sh
# ncc_cpp_ptrarray2_gate.sh - pointer-to-array declarator follow-up slice:
#  - mixed array-of-pointer-to-array declarators `int (*a[2])[3]`:
#    p_funcptr_decl/p_funcptr_type accept a trailing `[N]` after the closing
#    ')' even when inner array dimensions were parsed before ')', wrap the
#    pointer-to-array type and then wrap the inner dimensions with ty_array;
#    parameter mode 4 applies ty_param_adj so such parameters decay to
#    pointer-to-pointer-to-array (`int (**)[3]`), including typedef/using
#    array aliases (`typedef int (*AP3[2])[3]`, `using UAP3 = int (*[2])[3]`);
#  - function returning pointer-to-array `int (*f())[3]` declarations,
#    prototypes and definitions: p_funcptr_decl's outer-function path checks
#    for a trailing array suffix after the declarator ')', builds the
#    pointer-to-array return type, and pfpd_outer_final installs SK_FUNC or
#    builds a TY_FUNC alias for typedef/using forms; p_funcptr_type parses
#    abstract function-type type-ids `int (*())[3]` (using aliases and casts)
#    by parsing the parameter list inside the declarator parens and wrapping
#    the pointer-to-array return type in TY_FUNC with its parameter arena;
#  - pointer-level cv/const tracking on parenthesized pointer-to-array
#    declarators: base element const (`const int (*p)[3]`, `const int
#    (*a[2])[3]`, typedef/using aliases) builds ty_ptr_const for the initial
#    pointer-to-array layer, so indexing preserves constness and implicit
#    conversions reject const dropping; pointer-object const (`int (* const
#    p)[3]`) marks the symbol const and using aliases propagate top-level
#    pointer const via p_funcptr_type -> W_TCONST; extra pointer layers keep
#    using the existing per-layer DECMASK/TCMASK cv bits;
#  - new kdata scratch W_PA_BCONST/W_PA_OBCONST/W_PA_OUTERFN/W_PA_TMP at
#    0xF0969..0xF096C.
# Positive covers free-function pointer-to-array declarations/prototypes/
# definitions and calls/indexing, typedef/using function types returning
# pointer-to-array, pointer-to-array return aliases, mixed array-of-pointer-
# to-array locals/parameters/decay/aliases, const element and const pointer
# objects (local, parameter, typedef/using, call and function-pointer
# conversions), clang++/g++ parity and native x86-64.  Negatives cover
# !C0048 mixed parameter decay/dimension and function typedef return
# mismatches, !C000B const-element mutation/const-drop init/call/return and
# const-pointer assignment (including using alias), and !C000A missing ')'
# syntax, with host clang++/g++ rejecting every negative.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ptrarray2.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ptrarray2: FAIL ($*)" >&2; exit 1; }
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
    if not (0xF095B <= v <= 0xF0963):
        sys.exit(f'{name}={hex(v)} outside W_PAD scratch range')
for name, val in re.findall(r'^\.equ\s+(W_PA_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0969 <= v <= 0xF096C):
        sys.exit(f'{name}={hex(v)} outside W_PA scratch range')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ptrarray2_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ptrarray2.expected || {
  echo "ncc_cpp_ptrarray2: FAIL"; diff -u src/tests/ncc_cpp_ptrarray2.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ptrarray2: PASS positive (mixed/function-return/cv pointer-to-array)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_ptrarray2_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_ptrarray2: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_ptrarray2: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0048" "n4 !C0048"
run_neg_batch "n5 !C000B" "n6 !C000B" "n7 !C000B" "n8 !C000B"
run_neg_batch "n9 !C000B" "n10 !C000B" "n11 !C000B" "n12 !C000A"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_ptrarray2: PASS negatives (mixed/return/const diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_ptrarray2_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_ptrarray2.expected ||
      { echo "ncc_cpp_ptrarray2: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_ptrarray2.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_ptrarray2_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_ptrarray2: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_ptrarray2.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_ptrarray2.expected ||
    { echo "ncc_cpp_ptrarray2: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ptrarray2: native x64 PASS"
fi
echo "ncc_cpp_ptrarray2: PASS (mixed/function-return/cv pointer-to-array declarators)"
