#!/bin/sh
# ncc_cpp_lookstate_gate.sh - typed lookup scratch preservation across
# conversion-operator scoring:
#  - ty_convop_score synthesizes cv<type> lookup tokens in NCC_TSAVE and
#    calls mt_lookup/mangle_to_buf, which rewrite NCC_TSAVE and L_HASH.  It
#    already saved/restored the current parser token W_TKA, but not the
#    shared token scratch NCC_TSAVE or current token hash L_HASH.  Typed
#    method/constructor resolvers scan candidates using a token in NCC_TSAVE
#    (and L_HASH for constructor matching), so scoring a class-argument
#    candidate through ty_convop_score discarded the lookup token for every
#    remaining candidate;
#  - the fix saves NCC_TSAVE and L_HASH in NCC_CVQTSAVE/W_CVQ_HASH around
#    conversion-operator ranking and restores them alongside W_TKA, so
#    candidate scans see an intact token/hash after non-matching class,
#    scalar or converted candidates;
#  - positive covers member operator overload sets where class-valued
#    by-value/ref/scalar candidates are declared after the selected overload
#    (both declaration orders), derived-to-base and conversion-operator
#    arguments, scalar RHS ranking, and constructor overload sets mixing
#    class, scalar and other-class parameters with exact, derived, and
#    conversion-operator arguments, matching clang++ and native x86-64;
#  - negatives cover unmatched member operators (!C0045), unmatched
#    constructors (!C0029), ambiguous multiple-base candidates for operators
#    and constructors (!C0061), explicit-only copy-initialization (!C005D),
#    private base slicing in operator/constructor contexts (!C0058), and
#    ambiguous conversion-operator candidates (!C0061).
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_lookstate.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_lookstate: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_lookstate_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_lookstate.expected || {
  echo "ncc_cpp_lookstate: FAIL"; diff -u src/tests/ncc_cpp_lookstate.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_lookstate: PASS positive (typed lookup scratch preservation)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_lookstate_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_lookstate: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_lookstate: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0045" "n2 !C0029" "n3 !C0061" "n4 !C0061"
run_neg_batch "n5 !C005D" "n6 !C0058" "n7 !C0058" "n8 !C0061" "n9 !C0061"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_lookstate: PASS negatives (member/constructor overload diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_lookstate.expected ||
    { echo "ncc_cpp_lookstate: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_lookstate: native x64 PASS"
fi
echo "ncc_cpp_lookstate: PASS (typed lookup scratch preservation)"
