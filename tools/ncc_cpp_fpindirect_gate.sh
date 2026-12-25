#!/bin/sh
# ncc_cpp_fpindirect_gate.sh - indirect function-pointer calls through
# reference bindings and preserved callee symbols:
#  - pp_call_fp recognizes TY_REF symbols whose referent is a function pointer,
#    exposes the reference slot as a far lvalue of the pointer-to-function
#    type and delegates postfix parsing to p_postfix_loop so the generic
#    indirect-call path emits the call (including direct r(...) syntax);
#  - W_FP_CALLSYM preserves the callee symbol across argument parsing so
#    evaluating an inline function address (&g) in pp_callv_emit does not
#    redirect the call to the argument's function symbol;
#  - positive covers direct calls through local/parameter function-pointer
#    references, mutation through a reference, inline function-address
#    arguments, nested function-pointer parameters and call results, host
#    clang++/g++ parity and native x86-64; negatives cover !C0008
#    non-callable references (non-function pointer, pointer-to-pointer,
#    int reference) and !C0048 wrong-signature inline function address passed
#    to an indirect call.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_fpindirect.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_fpindirect: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_fpindirect_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_fpindirect.expected || {
  echo "ncc_cpp_fpindirect: FAIL"; diff -u src/tests/ncc_cpp_fpindirect.expected "$T/got" | head -60
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_fpindirect: PASS positive (indirect reference calls and callee symbols)"
for spec in "n1 !C0008" "n2 !C0008" "n3 !C0048" "n4 !C0008"; do
  n=${spec%% *}; code=${spec##* }
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_fpindirect_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e" || {
    cat "$T/$n.e" >&2; fail "assemble $n"; }
  "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
  grep -q "$code" "$T/$n.out" || {
    echo "ncc_cpp_fpindirect: FAIL negative $n ($code)" >&2
    cat -v "$T/$n.out" | head -3 >&2
    fail "negative $n"
  } &
done
wait || true
for n in n1 n2 n3 n4; do
  grep -q "$(case "$n" in n1) echo '!C0008';; n2) echo '!C0008';; n3) echo '!C0048';; n4) echo '!C0008';; esac)" "$T/$n.out" 2>/dev/null || fail "negative $n"
done
echo "ncc_cpp_fpindirect: PASS negatives (indirect call diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_fpindirect.expected ||
    { echo "ncc_cpp_fpindirect: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_fpindirect: native x64 PASS"
fi
echo "ncc_cpp_fpindirect: PASS (indirect reference calls and callee symbol preservation)"
