#!/bin/sh
# ncc_cpp_ctor_gate.sh - C++ constructors and destructors: declaration, out-of-line, automatic calls, new/delete:
#  - class defaults to private, struct to public; public:/private:/protected:
#    labels recorded per member and per method (in-class and out-of-line)
#  - private/protected data and methods rejected with error 88 (!C0058)
#    outside their own class (main, free functions, other classes)
#  - same-class access through another object allowed (o->b)
#  - bare/member/global lookup precedence: local/parameter > class member >
#    global variable; class method > global function
#  - out-of-line private method callable from own class
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_ctor.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_ctor: FAIL ($*)" >&2; exit 1; }

# guard: duplicate labels in ncc.nas are resolved silently by the assembler
# (a colliding helper label like pct_d corrupts constant expressions)
dups=$(python3 - <<'DUP'
import re, collections
s = open('src/lib/ncc.nas').read()
labs = collections.Counter(m.group(1) for m in
    (re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln) for ln in s.splitlines()) if m)
print(' '.join(k for k, v in labs.items() if v > 1 and k != 'nfe_d'))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in ncc.nas: $dups"

# positive program: output must match the host C++ oracle
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_ctor_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_ctor.expected || {
  echo "ncc_cpp_ctor: FAIL positive"; diff -u src/tests/ncc_cpp_ctor.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_ctor: PASS positive (ctors/dtors, scopes, return, new/delete)"

# negative programs: each must be rejected with error 88 = !C0058
for i in 1 2 3; do
  src="src/tests/ncc_cpp_ctor_n${i}_test.nas"
  [ -f "$src" ] || fail "missing $src"
  sh tools/nasm0_nan.sh -v CMD=emit "$src" > "$T/n$i.nan" 2> "$T/e" || {
    cat "$T/e" >&2; fail "assemble n$i"; }
  "$CLI" --img "$T/n$i.nan" --mem 128 --steps 200000000 --serial > "$T/n$i.out" 2> "$T/n$i.err" || true
  grep -q '!C0058' "$T/n$i.out" || {
    echo "ncc_cpp_ctor: FAIL negative $i (no access error)"; cat -v "$T/n$i.out" | head -3; exit 1; }
done
echo "ncc_cpp_ctor: PASS 3 negative cases (!C0058)"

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
  cmp -s "$T/x.got" src/tests/ncc_cpp_ctor.expected ||
    { echo "ncc_cpp_ctor: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_ctor: native x64 PASS"
fi
echo "ncc_cpp_ctor: PASS (constructors/destructors, automatic calls, new/delete, access)"
