#!/bin/sh
# ncc_prefstr_gate.sh - C17/C++17 u8/u/U encoding prefixes for string and
# character literals:
#  - lx_lex recognizes u8"...", u"...", U"..." (and character forms) only when
#    the quote immediately follows the prefix; identifiers such as u8, u8x,
#    L1 and u/U remain identifiers;
#  - scan_string records decoded codepoint counts and UTF-16 code-unit counts
#    (surrogate pairs for >U+FFFF) in token values; str_add_cur_wide encodes
#    L/U strings as 4-byte code units and u strings as UTF-16LE code units
#    including the matching NUL terminator; append helpers compute actual
#    encoded byte lengths from W_STRP deltas;
#  - parser types: u8 string/u8 char -> char, u string/u char -> char16_t
#    (unsigned short), U string/U char -> char32_t (unsigned int), L as
#    wchar_t/int; unsized arrays infer counts including NUL, wrong array base
#    prefixes report !C0061, and sizeof handles narrow/wide/prefixed literals
#    and adjacent same-prefix literals;
#  - utf-8 raw source characters decode in u/U/L char literals; u8/ordinary
#    chars reject non-basic UCNs/multibyte source chars (!C0064); u chars
#    reject values above 0xFFFF (!C0064); unterminated literals report
#    !C0005;
#  - mpp recognizes encoding prefixes before quotes in mp_scan/mp_xscan so
#    macro names named u8/u/U/L are not expanded inside prefixed literals;
#  - positive covers #define u8/u/U macro uses plus prefixed literals, raw
#    and UCN UTF-8/UTF-16/UTF-32 encoding, surrogate pairs, unsized/global/
#    local/compound array initialization, adjacent same-prefix literals,
#    sizeof and char16_t/char32_t/u8 char literals with host clang++/g++
#    C++17 parity and native x86-64; 10 negatives cover unrepresentable u8
#    chars, too-large u16 chars, unterminated prefix strings/chars and wrong
#    array base prefixes, all rejected by both hosts and reporting the code
#    above.  Limits: raw string literals (R/u8R/etc), mixed-prefix adjacency,
#    and adjacent literals in declaration initializers remain open/unchanged.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_prefstr.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_prefstr: FAIL ($*)" >&2; exit 1; }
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
SCRATCH
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_prefstr_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_prefstr.expected || {
  echo "ncc_prefstr: FAIL"; diff -u src/tests/ncc_prefstr.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_prefstr: PASS positive (u8/u/U prefixed literals)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_prefstr_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_prefstr: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_prefstr: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0064" "n2 !C0064" "n3 !C0064" "n4 !C0064" "n5 !C0005"
run_neg_batch "n6 !C0005" "n7 !C0061" "n8 !C0061" "n9 !C0061" "n10 !C0061"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_prefstr: PASS negatives (prefix literal diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_prefstr_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_prefstr.expected ||
      { echo "ncc_prefstr: FAIL host $cxx output"; diff -u src/tests/ncc_prefstr.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_prefstr_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_prefstr: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_prefstr.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_prefstr.expected ||
    { echo "ncc_prefstr: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_prefstr: native x64 PASS"
fi
echo "ncc_prefstr: PASS (u8/u/U prefix literals)"
