#!/bin/sh
# ncc_funcname_gate.sh - C11/C++17 predefined identifier __func__:
#  - p_func pushes a nesting frame derived from the current definition token:
#    free functions use the identifier spelling; methods strip the
#    M<type>_ mangling prefix; constructors/destructors resolve the class tag
#    name (constructors "C", destructors "~C"); local-class methods replay
#    inside enclosing functions with stacked name frames;
#  - p_primary/pp_ident lowers __func__ to a static lvalue of type const
#    char[N] (N = strlen(name)+1) stored lazily in C_RODATA; p_sizeof_name
#    reports N for sizeof(__func__)/sizeof __func__ and rejects it at file
#    scope (!C0006); pointer decay uses ty_ptr_const for const array lvalues,
#    and subscript lvalues inherit pointer-to-const constness so assignment,
#    increment and const-dropping initialization report !C000B.
# Positive covers free functions, sizeof both spellings, decay to const char*,
# argument passing, pointer equality/arithmetic, subscripting, each function's
# own string, in-class/out-of-line methods, static/const methods, constructors
# and destructors (in-class and out-of-line), local-class methods, overloads,
# host clang++/g++ parity and native x86-64.  Negatives cover !C0006 file-
# scope use (including sizeof) and !C000B assignment/subscript/variable-index/
# method/deref/increment/const-drop cases.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_funcname.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_funcname: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_funcname_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1200000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_funcname.expected || {
  echo "ncc_funcname: FAIL"; diff -u src/tests/ncc_funcname.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_funcname: PASS positive (predefined __func__)"
HOSTCXX=
if command -v clang++ >/dev/null 2>&1; then
  HOSTCXX=clang++
elif command -v g++ >/dev/null 2>&1; then
  HOSTCXX=g++
fi
if [ -n "$HOSTCXX" ]; then
  python3 - "$T/oracle.cpp" <<'SRC'
import sys, pathlib, importlib.util
spec = importlib.util.spec_from_file_location("ngt", "tools/ncc_gate_tool.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
src, mode = m.extract_standard(pathlib.Path("src/tests/ncc_funcname_test.nas"))
open(sys.argv[1], "wb").write(src)
SRC
  "$HOSTCXX" -std=c++17 "$T/oracle.cpp" -o "$T/oracle" 2> "$T/host.err" || {
    cat "$T/host.err" >&2; fail "host $HOSTCXX compile"; }
  "$T/oracle" > "$T/host.got" 2>/dev/null || true
  cmp -s "$T/host.got" src/tests/ncc_funcname.expected || {
    echo "ncc_funcname: FAIL (host $HOSTCXX parity)"
    diff -u src/tests/ncc_funcname.expected "$T/host.got" | head -40
    exit 1; }
  python3 - "$T" <<'SRC'
import sys, pathlib, importlib.util
spec = importlib.util.spec_from_file_location("ngt", "tools/ncc_gate_tool.py")
m = importlib.util.module_from_spec(spec)
spec.loader.exec_module(m)
base = pathlib.Path(sys.argv[1])
for n in ("n3", "n4", "n5", "n6", "n7", "n8"):
    src, mode = m.extract_standard(pathlib.Path(f"src/tests/ncc_funcname_{n}_test.nas"))
    (base / f"neg_{n}.cpp").write_bytes(src)
SRC
  for n in n3 n4 n5 n6 n7 n8; do
    if "$HOSTCXX" -std=c++17 -fsyntax-only "$T/neg_$n.cpp" >/dev/null 2>&1; then
      fail "host $HOSTCXX accepted negative $n"
    fi
  done
  echo "ncc_funcname: PASS host $HOSTCXX parity (positive + const/lvalue negatives)"
fi
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_funcname_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_funcname: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 600000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_funcname: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0006" "n2 !C0006" "n3 !C000B" "n4 !C000B"
run_neg_batch "n5 !C000B" "n6 !C000B" "n7 !C000B" "n8 !C000B"
for n in n1 n2 n3 n4 n5 n6 n7 n8; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_funcname: PASS negatives (file-scope/const/lvalue diagnostics)"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_funcname.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_funcname.expected ||
    { echo "ncc_funcname: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_funcname: native x64 PASS"
fi
echo "ncc_funcname: PASS (predefined __func__)"
