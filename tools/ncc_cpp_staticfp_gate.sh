#!/bin/sh
# ncc_cpp_staticfp_gate.sh - static function-pointer data members with
# parenthesized declarators:
#   struct S { static int (*fp)(int); };
#   int (*S::fp)(int) = inc;
#   inline static int (*fp)(int) = inc;
#   static int (* const cfp)(int);
#  - pde_out_static_ptr now handles a trailing function-pointer parameter
#    list after the member grouping ')' by parsing it with
#    p_funcptr_param_list, building TY_FUNC + ty_func_set_params (+ variadic
#    flag) and wrapping it in ty_ptr before the existing structural/pointee
#    const check;
#  - the pointer-object const qualifier after the outer star is captured in
#    new kdata scratch W_FPM_OUTCONST (0xF0988) and compared (normalized)
#    against the declared member's W_MS_MCONST const marker, so omitted/
#    repeated const on out-of-line definitions is rejected;
#  - pssfp's existing static path covers in-class inline static function
#    pointer members, including const fields, and the existing qualified/
#    member/arrow access paths cover reads, retargeting and diagnostics.
# Positive covers out-of-line definitions with one/two parameters, const
# pointer fields, inline static initializers, zero-initialized definitions,
# nested-class definitions, private friend access, qualified/object/arrow/
# bare (*fp) calls, valid non-const retargeting, sizeof, host clang++/g++
# parity and native x86-64.  10 negatives cover private access (!C0058),
# const pointer mutation (!C000B), signature/initializer/non-static/missing
# member/const mismatch (!C0048), missing parameter list (!C000A) and missing
# closing paren (!C0017), rejected by both hosts.  Limits: member-function-
# pointer parenthesized static definitions, arrays of static function-pointer
# members, static function-pointer return-type cv matching and direct
# unparenthesized calls `S::fp(...)`/bare `fp(...)` inside methods remain open.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_staticfp.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_staticfp: FAIL ($*)" >&2; exit 1; }
dups=$(python3 - <<'DUP'
import re, collections, pathlib, sys
sys.path.insert(0, 'tools')
import ncc_gate_tool as g
files = g.include_closure(pathlib.Path('src/tests/ncc_shared_driver.nas'))
labs = collections.defaultdict(list)
for p, data in files.items():
    for i, ln in enumerate(data.decode(errors='ignore').splitlines(), 1):
        m = re.match(r'^([A-Za-z_.][A-Za-z0-9_.]*):', ln)
        if m:
            labs[m.group(1)].append(f'{p.name}:{i}')
known = {'bfrm_d', 'fne_done', 'nfe_d'}
print(' '.join(k for k, v in labs.items() if len(v) > 1 and k not in known))
DUP
)
[ -z "$dups" ] || fail "duplicate labels in include closure: $dups"
python3 - <<'SCRATCH' || fail "scratch words outside kdata window"
import re, sys
s = open('src/lib/ncc.nas').read()
for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
        sys.exit(f'{name}={hex(v)} outside kdata W window')
for name, want in (('W_FPM_DECMASK', 0xF0984), ('W_FPM_DECBIT', 0xF0985),
                   ('W_FPM_OBJCONST', 0xF0986), ('W_FPM_STATIC', 0xF0987),
                   ('W_FPM_OUTCONST', 0xF0988)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M)
    if not m or int(m.group(1), 0) != want:
        sys.exit(f'{name} moved outside {hex(want)}')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_staticfp_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_staticfp.expected || {
  echo "ncc_cpp_staticfp: FAIL"; diff -u src/tests/ncc_cpp_staticfp.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_staticfp: PASS positive (static function-pointer data members)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_staticfp_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_staticfp: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_staticfp: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C000B" "n3 !C000B" "n4 !C0048" "n5 !C0048"
run_neg_batch "n6 !C0048" "n7 !C0048" "n8 !C000A" "n9 !C0017" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_staticfp: PASS negatives (static function-pointer diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_staticfp_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_staticfp.expected ||
      { echo "ncc_cpp_staticfp: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_staticfp.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_staticfp_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_staticfp: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_staticfp.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_staticfp.expected ||
    { echo "ncc_cpp_staticfp: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_staticfp: native x64 PASS"
fi
echo "ncc_cpp_staticfp: PASS (static function-pointer data members)"
