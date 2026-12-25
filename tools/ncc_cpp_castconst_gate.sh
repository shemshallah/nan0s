#!/bin/sh
# ncc_cpp_castconst_gate.sh - explicit cast const-qualification enforcement:
#  - W_CAST_KIND records the explicit cast form (1 C-style, 2 static_cast,
#    3 reinterpret_cast, 4 const_cast, 5 dynamic_cast), saved/restored with
#    the target type across nested casts in pu_cpp_cast/pu_dynamic_cast;
#  - px_cast_stack enforces ptr_const_check for implicit conversions and
#    static_cast/reinterpret_cast/dynamic_cast while C-style casts and
#    const_cast may add or remove const; reinterpret_cast may change
#    member-function-pointer constness (matching the host compiler) while
#    static_cast rejects both mfp const directions;
#  - ref_cast_const_check rejects static_cast/reinterpret_cast/dynamic_cast
#    binding a non-const reference to a const lvalue; emit_ref_cast_result and
#    the dynamic reference cast path update W_LCONST from the target referent
#    so const_cast/C-style reference results regain mutation while const
#    reference results stay read-only;
#  - dynamic_cast pointer paths enforce ptr_const_check before the runtime
#    hierarchy check.
# Positive covers static_cast/reinterpret_cast const addition, const_cast and
# C-style pointer/reference const removal and mutation, static_cast const
# reference, reinterpret_cast member-function-pointer const changes, C-style
# mfp const changes, dynamic_cast const pointer/reference, nested casts,
# clang++ parity and native x86-64.  Negatives cover !C000B static_cast/
# reinterpret_cast/dynamic_cast const drops and illegal deeper const addition,
# reference const drops, static_cast mfp const mismatches, const reference
# cast mutation, and nested static_cast const drops.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_castconst.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_castconst: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_castconst_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_castconst.expected || {
  echo "ncc_cpp_castconst: FAIL"; diff -u src/tests/ncc_cpp_castconst.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_castconst: PASS positive (explicit cast const enforcement)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_castconst_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_castconst: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 500000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_castconst: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C000B" "n2 !C000B" "n3 !C000B" "n4 !C000B"
run_neg_batch "n5 !C000B" "n6 !C000B" "n7 !C000B" "n8 !C000B"
run_neg_batch "n9 !C000B" "n10 !C000B" "n11 !C000B" "n12 !C000B"
run_neg_batch "n13 !C000B"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12 n13; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_castconst: PASS negatives (explicit cast const diagnostics)"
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
  cmp -s "$T/x.got" src/tests/ncc_cpp_castconst.expected ||
    { echo "ncc_cpp_castconst: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_castconst: native x64 PASS"
fi
echo "ncc_cpp_castconst: PASS (explicit cast const enforcement)"
