#!/bin/sh
# ncc_ucn_gate.sh - C++17/C17 universal character name (UCN) support:
#  - lex_ucn_digits parses \uXXXX / \UXXXXXXXX with strict hex digit counts
#    and lex_ucn_validate rejects >0x10FFFF, signed overflow and surrogates
#    (ncc_err 100 = !C0064);
#  - lex_esc handles u/U escapes for string/char literals and lex_ucn_store
#    encodes UTF-8 into W_UCN_BYTES/W_UCN_LEN; scan_string emits all UTF-8
#    bytes via txt_put_ucn, while wide strings decode UTF-8 in
#    str_add_cur_wide into 4-byte wchar_t code units;
#  - scan_ident accepts leading/embedded UCN escapes (validated as non-basic
#    codepoints >=0xA0 via lex_ident_ucn, hashed/emitted as canonical UTF-8
#    bytes) and raw UTF-8 identifier bytes via ident0 >=128, so UCN and raw
#    UTF-8 spellings resolve to the same symbol;
#  - positive covers UCN/raw UTF-8 identifiers, narrow strings (UTF-8),
#    wide strings/chars (UTF-32), basic-char escapes, sizeof and mixed
#    spellings with host clang++/g++ C++17 parity and native x86-64; 12
#    negatives cover malformed hex/counts, surrogates, >0x10FFFF, basic/plus
#    identifier UCNs, non-UCN backslash identifiers and char escapes,
#    rejected by both host C++ compilers; new scratch W_UCN_LEN/W_UCN_BYTES
#    at 0xF0971..0xF0973.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_ucn.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_ucn: FAIL ($*)" >&2; exit 1; }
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
# bfrm_d/fne_done/nfe_d are pre-existing intentional duplicate labels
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
for name, val in re.findall(r'^\.equ\s+(W_UCN_[A-Za-z0-9_]+)\s+(0x[0-9A-Fa-f]+|[0-9]+)', s, re.M):
    v = int(val, 0)
    if not (0xF0971 <= v <= 0xF0973):
        sys.exit(f'{name}={hex(v)} outside W_UCN scratch range')
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_ucn_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1000000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_ucn.expected || {
  echo "ncc_ucn: FAIL"; diff -u src/tests/ncc_ucn.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_ucn: PASS positive (UCN identifiers/strings/wide literals)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_ucn_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_ucn: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_ucn: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0064" "n2 !C0064" "n3 !C0064" "n4 !C0064"
run_neg_batch "n5 !C0064" "n6 !C0064" "n7 !C0064" "n8 !C0064"
run_neg_batch "n9 !C0064" "n10 !C0064" "n11 !C0064" "n12 !C0064"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_ucn: PASS negatives (UCN diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_ucn_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_ucn.expected ||
      { echo "ncc_ucn: FAIL host $cxx output"; diff -u src/tests/ncc_ucn.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10 n11 n12; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_ucn_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_ucn: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_ucn.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_ucn.expected ||
    { echo "ncc_ucn: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_ucn: native x64 PASS"
fi
echo "ncc_ucn: PASS (universal character names)"
