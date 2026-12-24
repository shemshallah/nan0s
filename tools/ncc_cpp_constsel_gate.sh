#!/bin/sh
# ncc_cpp_constsel_gate.sh - const-qualified member function overload
# selection and virtual override matching:
#  - p_func records trailing const in W_M_CONST and stamps SY_USED bit
#    0x01000000 on the method symbol; deferred replay keeps its Phase-1
#    symbol/slot (W_PF_PRESET skips prototype-copy blocks), and out-of-line
#    virtual definitions inherit virtual markers/slots in link_proto_entry
#    after matching the full signature including const;
#  - sym_method_lookup_typed filters non-const candidates for const receivers
#    (W_MT_RCCONST, W_MLT_CONSTMIS) and prefers non-const overloads for
#    non-const receivers on score ties (W_MLT_CVQ/W_MLT_BCVQ); mt_args_emit
#    saves/restores receiver constness per nesting depth (NCC_METHRC) and
#    reports !C0048 when only non-const overloads exist for a const receiver;
#  - named method calls capture receiver constness from W_LCONST, functor
#    calls preserve the object/reference symbol const bit, and bare calls
#    inside methods use the current method's W_M_CONST; sym_same_sig and
#    method_sig_match_sym include const qualification so overloads are
#    distinct and virtual overrides require matching constness;
#  - new scratch words W_M_CONST/W_MT_RCCONST/W_MLT_CVQ/W_MLT_BCVQ/
#    W_MLT_CONSTMIS/W_PF_PRESET occupy 0xF0AEE-0xF0AF3, and NCC_METHRC is
#    at 2073720.
# Positive covers const/non-const overloads with and without arguments,
# const references/direct const objects/non-const references, bare calls
# inside const/non-const methods, explicit member operator+ and call-operator
# overloads, out-of-line methods, virtual const/non-const overloads and
# overrides, out-of-line virtual overloads, and static methods called through
# const objects/references, matching clang++ and native x86-64.  Negatives cover !C0048 non-const method on const receivers
# (named/bare/functor) and missing methods, !C0059 const-mismatched virtual
# overrides in both directions, and !C0058 private const methods.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_constsel.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_constsel: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_constsel_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_constsel.expected || {
  echo "ncc_cpp_constsel: FAIL"; diff -u src/tests/ncc_cpp_constsel.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_constsel: PASS positive (const member overload selection)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_constsel_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_constsel: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_constsel: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0059" "n4 !C0059"
run_neg_batch "n5 !C0048" "n6 !C0058" "n7 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_constsel: PASS negatives (const overload/override diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_constsel.expected ||
    { echo "ncc_cpp_constsel: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_constsel: native x64 PASS"
fi
echo "ncc_cpp_constsel: PASS (const member overload selection)"
