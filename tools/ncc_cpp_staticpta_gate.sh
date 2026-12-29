#!/bin/sh
# ncc_cpp_staticpta_gate.sh - static data members with parenthesized
# pointer-to-array declarators:
#   struct S { static int (*p)[3]; };
#   int (*S::p)[3] = gm;
#   inline static int (*p)[3] = gm;
#  - pssfp captures W_SCLASS in new kdata scratch W_FPM_STATIC (0xF0987); when
#    a parenthesized field declarator finishes, static members jump to the
#    existing pss_static_have_type path to allocate global storage, parse the
#    optional initializer, and append a 0x40000000 static member-table entry
#    without changing class layout;
#  - p_at_out_static_ptr detects out-of-line `(* qual Class::name ...)`
#    definitions before p_funcptr_decl, and pde_out_static_ptr resolves nested
#    class segments, looks up the existing static member, consumes the
#    optional inner array suffix plus the required trailing `[N]` suffix,
#    checks structural type/pointee-const compatibility via
#    ty_constcast_same + ty_ptr_is_const, and reuses pde_st_ok for the
#    initializer/store/semicolon path;
#  - pssfp covers inline static and out-of-line static pointer-to-array
#    members, const pointee and const pointer forms, nested classes, existing
#    qualified/obj/ptr->/bare access paths, and access enforcement.
# Positive covers declarations, out-of-line initialization and zero-init,
# inline static init, nested-class definitions, const pointee/pointer forms,
# valid non-const retargeting, reads/writes through pointer-to-const and
# mutable pointers, private friend access, sizeof, host clang++/g++ parity
# and native x86-64.  10 negatives cover private access (!C0058), const
# pointer/pointee/inline const mutation (!C000B), dimension/const mismatch,
# non-static member definition, wrong initializer type (!C0048), and missing
# trailing suffix/closing paren (!C000A), rejected by both hosts.  Limits:
# arrays of parenthesized static pointer-to-array members, out-of-line
# parenthesized static function-pointer/member-pointer definitions and
# pointer-to-member declarators remain open.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_cpp_staticpta.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_cpp_staticpta: FAIL ($*)" >&2; exit 1; }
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
                   ('W_FPM_OBJCONST', 0xF0986), ('W_FPM_STATIC', 0xF0987)):
    m = re.search(r'^\.equ\s+' + name + r'\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M)
    if not m or int(m.group(1), 0) != want:
        sys.exit(f'{name} moved outside {hex(want)}')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_cpp_staticpta_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_cpp_staticpta.expected || {
  echo "ncc_cpp_staticpta: FAIL"; diff -u src/tests/ncc_cpp_staticpta.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_cpp_staticpta: PASS positive (static PTA data members)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_cpp_staticpta_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_cpp_staticpta: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_cpp_staticpta: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0058" "n2 !C000B" "n3 !C000B" "n4 !C000B" "n5 !C0048"
run_neg_batch "n6 !C0048" "n7 !C000A" "n8 !C000A" "n9 !C0048" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_cpp_staticpta: PASS negatives (static PTA member diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_cpp_staticpta_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_cpp_staticpta.expected ||
      { echo "ncc_cpp_staticpta: FAIL host $cxx output"; diff -u src/tests/ncc_cpp_staticpta.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_cpp_staticpta_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_cpp_staticpta: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_cpp_staticpta.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_cpp_staticpta.expected ||
    { echo "ncc_cpp_staticpta: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_cpp_staticpta: native x64 PASS"
fi
echo "ncc_cpp_staticpta: PASS (static PTA data members)"
