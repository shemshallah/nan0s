#!/bin/sh
# ncc_cpp_opfnname_gate.sh - human-readable __func__ for operators/conversions:
#  - fn_operator_name recognizes synthetic method-name suffixes emitted by
#    op_token_set ("op"+0x80+id), p_opasgn_name ("asgn") and conv_tok_set
#    ("cv"+4 hex type id) from both free functions and methods;
#  - it writes "operator" + suffix spelling via a 36-entry suffix table
#    (asgn "=", binary/unary/compound/inc/dec/arrow/logical/subscript/call)
#    or "operator " + a canonical type spelling for conversion operators
#    (builtin names via tinfo_builtin_name, class/enum tags via
#    fn_class_tag_name, pointers/references with the same " *"/" &" spacing
#    as host compilers);
#  - frame appends use fn_append_packed/bytes/cstr/byte with explicit
#    W_FN_OFF offsets and ADDI-based negative stack addressing (direct
#    negative LD/ST immediates are zero-extended by the NaN16 core); new
#    scratch W_FN_OFF at 0xF0970;
#  - positive covers all 16 binary operators, 10 compound assignments,
#    unary/inc/dec/arrow/logical/subscript/call/assignment operators, builtin/
#    pointer/reference/class conversion operators, free operators and
#    out-of-line operators/conversions with host clang++/g++ parity and
#    native x86-64; 10 negatives cover invalid operator name/free conversion/
#    wrong-class out-of-line conversion/static operator/invalid conversion
#    array target/const __func__ assignment/missing conversion call/default
#    operator[] parameter/__func__ used as member, rejected by both hosts.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_opfnname.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_opfnname: FAIL ($*)" >&2; exit 1; }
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
for m in re.finditer(r'^\.equ\s+W_FN_OFF\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    if int(m.group(1), 0) != 0xF0970:
        sys.exit('W_FN_OFF moved outside 0xF0970')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_opfnname_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1800000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_opfnname.expected || {
  echo "ncc_cpp_opfnname: FAIL"; diff -u src/tests/ncc_cpp_opfnname.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_opfnname: PASS positive (operator/conversion __func__ names)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_opfnname_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_opfnname: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_opfnname: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0018" "n2 !C001E" "n3 !C0048" "n4 !C0018"
run_neg_batch "n5 !C0017" "n6 !C000B" "n7 !C000B" "n8 !C0048"
run_neg_batch "n9 !C000A" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_opfnname: PASS negatives (operator/conversion diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_opfnname_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_opfnname.expected ||
      { echo "ncc_cpp_opfnname: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_opfnname.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_opfnname_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_opfnname: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_opfnname.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_opfnname.expected ||
    { echo "ncc_cpp_opfnname: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_opfnname: native x64 PASS"
fi
echo "ncc_cpp_opfnname: PASS (operator and conversion __func__ names)"
