# ncc_cpp_defscalar0_gate.sh - declaration-time validation of style-0 scalar
# default member initializers:
#  - validate_default_ptr_inits scalar branch now validates style-0
#    expressions always by trial-replaying emit_definit_store at class
#    completion; style-1 braced scalar fields keep their existing nested-brace
#    and identifier-first skip rules;
#  - catches invalid pointer-to-arithmetic initializers, undeclared
#    identifiers/calls, malformed expressions, unconvertible class values,
#    invalid assignment/sizeof operands and pointer arithmetic even for unused
#    classes at declaration time;
#  - positive covers valid style-0 scalar expressions: arithmetic, narrowing
#    copy-init double->int, pointer-to-bool, earlier-member reference, global
#    reference, C-style pointer-to-long-long cast, sizeof, class conversion
#    construction with explicit constructor/operator int, runtime output with
#    host clang++/g++ C++17 parity and native x86-64;
#  - 12 negatives cover string/address/function-pointer to int, double from
#    string, static_cast<int>, pointer addition (!C0048), undeclared
#    identifier (!C0006), malformed expression (!C0007), unconvertible class
#    value (!C0029), undeclared call (!C0008), invalid assignment and sizeof
#    type (!C000A), all rejected by both hosts.  Limits: pointer-size-dependent
#    reinterpret_cast<int>, nullptr-to-integer, narrowing list-init diagnostics
#    and functional-cast class temporaries without user-declared constructors
#    remain open; no new scratch words.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_defscalar0.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_defscalar0: FAIL ($*)" >&2; exit 1; }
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
for fn in ('src/lib/ncc.nas', 'src/lib/mpp.nas'):
    s = open(fn).read()
    for name, val in re.findall(r'^\.equ\s+(W_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
        v = int(val, 0)
        if not (0xF0000 <= v <= 0xF0FFF) and name != 'W_SCOPEPAR':
            sys.exit(f'{fn}: {name}={hex(v)} outside kdata W window')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_defscalar0_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_defscalar0.expected || {
  echo "ncc_cpp_defscalar0: FAIL"; diff -u src/tests/ncc_cpp_defscalar0.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_defscalar0: PASS positive (style-0 scalar default initializer validation)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_defscalar0_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_defscalar0: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_defscalar0: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0048" "n2 !C0048" "n3 !C0006" "n4 !C0007"
run_neg_batch "n5 !C0029" "n6 !C0048" "n7 !C0048" "n8 !C0008"
run_neg_batch "n9 !C000A" "n10 !C000A" "n11 !C0048" "n12 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_defscalar0: PASS negatives (style-0 scalar default initializer diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_defscalar0_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_defscalar0.expected ||
      { echo "ncc_cpp_defscalar0: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_defscalar0.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_defscalar0_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_defscalar0: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_defscalar0.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_defscalar0.expected ||
    { echo "ncc_cpp_defscalar0: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_defscalar0: native x64 PASS"
fi
echo "ncc_cpp_defscalar0: PASS (style-0 scalar default initializer diagnostics)"
