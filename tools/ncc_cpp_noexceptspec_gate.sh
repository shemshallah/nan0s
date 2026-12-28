#!/bin/sh
# ncc_cpp_noexceptspec_gate.sh - constant-expression noexcept specifications:
#  - new p_noexcept_spec parses plain `noexcept` (true) or
#    `noexcept ( constant-expression )` after consuming the noexcept token;
#    integer/char literals, true/false enum constants, unary signs and
#    + - * / % expressions are evaluated by the existing p_cexpr evaluator;
#    nonzero => noexcept flag set, zero => potentially throwing;
#  - pfu_spec_noexc (free/method/conversion-operator/ctor/dtor declarations),
#    p_funcptr_decl, p_funcptr_type and p_func_type_from_params all use the
#    helper so noexcept(false)/noexcept(true)/noexcept(expr) work on function
#    declarations, function/member-function pointer declarators, typedef and
#    using function-type aliases, parameters and cast type-ids;
#  - defer_skip_ctor skips an optional constructor noexcept(...) before the
#    mem-initializer colon, body brace or semicolon so inline constructor
#    definitions with parameterized noexcept defer correctly;
#  - positive covers true/false/integer-expression specs, free functions and
#    function pointers, typedef/using/parameter/cast type-ids, overload
#    selection, member pointers, ref-qualified function aliases, inline and
#    out-of-line constructors/destructors/methods/conversion operators,
#    clang++/g++ parity and native x86-64;
#  - negatives cover !C001F empty/nonconstant expressions in functions,
#    typedefs, constructors and destructors; !C000A missing ')' in a spec;
#    !C0048 adding noexcept(true) in pointer init/static_cast/call argument
#    and evaluated true/false mismatches; !C000B member-function-pointer
#    target noexcept mismatches including evaluated noexcept(false).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_noexceptspec.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_noexceptspec: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_noexceptspec_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 2200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_noexceptspec.expected || {
  echo "ncc_cpp_noexceptspec: FAIL"; diff -u src/tests/ncc_cpp_noexceptspec.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_noexceptspec: PASS positive (parameterized noexcept specs)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_noexceptspec_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_noexceptspec: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_noexceptspec: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C001F" "n2 !C001F" "n3 !C000A" "n4 !C001F"
run_neg_batch "n5 !C0048" "n6 !C000B" "n7 !C000B" "n8 !C0048"
run_neg_batch "n9 !C000B" "n10 !C001F" "n11 !C001F" "n12 !C0048"
run_neg_batch "n13 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_noexceptspec: PASS negatives (parameterized noexcept diagnostics)"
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
  timeout 120 qemu-system-x86_64 -m 512 \
    -drive format=raw,if=floppy,file="$T/floppy.img" \
    -drive format=raw,if=ide,file="$T/full.img" \
    -boot a -display none -serial file:"$T/x.ser" -no-reboot >/dev/null 2>&1 || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_noexceptspec.expected ||
    { echo "ncc_cpp_noexceptspec: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_noexceptspec: native x64 PASS"
fi
echo "ncc_cpp_noexceptspec: PASS (constant-expression noexcept specifications)"
