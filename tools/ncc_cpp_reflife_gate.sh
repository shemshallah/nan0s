#!/bin/sh
# ncc_cpp_reflife_gate.sh - global/static reference temporary lifetime:
#  - file-scope references bound to class temporaries (functional/brace casts
#    and conversion-constructor scalar temporaries) now remove the newest
#    mode-1 pending NCC_TEMPS record and register it in the global teardown
#    list via gobj_reg_for_type instead of letting temp_flush destroy it at
#    the end of the declaration; destructors run in reverse declaration order
#    at program exit;
#  - static-local references initialize once under a guard_alloc word and
#    force initializer class temporaries into global storage via
#    W_REF_STATIC; after initialization the guard is set and later calls
#    branch over the initializer while popping the saved slot address, and
#    the global destructor entry uses the static guard so it runs only if
#    initialization occurred;
#  - scalar conversion-constructor temporaries for global/static class
#    references use try_conv_ctor's global storage path; scalar static
#    references now also initialize once;
#  - new scratch words W_REF_STATIC/GUARD/L1/L2/SKIP/DONE occupy
#    0xF0AE1-0xF0AE6.
# Positive covers global functional/brace/conversion-constructor/existing
# object refs, destructor ordering with globals, static-local functional/
# brace/conversion-constructor refs, once-initialization side effects,
# scalar static lvalue refs, implicit member destructors and conditionally
# skipped static initialization, matching clang++ and native x86-64.
# Negatives cover !C0054 non-const/unrelated temporary binding, !C0057
# uninitialized static refs, !C005D explicit constructors and !C0058 private
# constructors in global/static reference initialization.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_reflife.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_reflife: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_reflife_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_reflife.expected || {
  echo "ncc_cpp_reflife: FAIL"; diff -u src/tests/ncc_cpp_reflife.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_reflife: PASS positive (global/static reference lifetime)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_reflife_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_reflife: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_reflife: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0054" "n2 !C0054" "n3 !C0057" "n4 !C0054" "n5 !C0054"
run_neg_batch "n6 !C005D" "n7 !C005D" "n8 !C0058" "n9 !C0058"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_reflife: PASS negatives (global/static reference diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_reflife.expected ||
    { echo "ncc_cpp_reflife: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_reflife: native x64 PASS"
fi
echo "ncc_cpp_reflife: PASS (global/static reference lifetime)"
