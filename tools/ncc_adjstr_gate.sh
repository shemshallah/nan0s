#!/bin/sh
# ncc_adjstr_gate.sh - C17/C++17 adjacent string literal concatenation across
# encodings and in declaration/struct initializers:
#  - lexer distinguishes u8 string literals (K_U8STRING) from ordinary narrow
#    strings (K_STRING), both 1-byte char sequences;
#  - p_str_seq_target scans adjacent string tokens and validates C++17
#    compatibility: ordinary strings concatenate with any prefix (either
#    order), same non-ordinary prefixes concatenate, conflicting non-ordinary
#    prefixes (u8/u/U/L pairs) report !C0061; result kind is stored in
#    W_STR_KIND (0xF09CA);
#  - p_str_seq_encode/p_str_seq_count consume/measure mixed sequences by
#    re-encoding each token into the selected result width (1, 2, or 4) using
#    str_add_cur_wide with explicit width, or str_text_units to count decoded
#    units (including UTF-16 surrogate pairs for 4-byte UTF-8 sequences);
#  - expressions (pp_string), sizeof (p_strlit_len), unsized array inference
#    (p_infer_str_array), global/local declarations (p_str_init/p_wstr_init)
#    and struct/braced array element initialization (p_str_init_stack) all
#    consume and validate concatenated mixed-prefix sequences, rejecting
#    array element type mismatches with !C0061;
#  - positive covers ordinary/u8/u/U/L concatenation in expressions, sizeof,
#    global/local/unsized/struct arrays, mixed ordinary+wide orders, UTF-16
#    surrogate encoding across pieces, host clang++/g++ C++17 parity and
#    native x86-64; 10 negatives cover incompatible prefix pairs/chains,
#    invalid char/u16/u32/short array base initializers and mixed-prefix
#    conflicts, all reporting !C0061 and rejected by both hosts.
#  Limits: mixed concatenation with character literal prefixes, raw string
#  literals, and initializer sequences inside nested designated arrays beyond
#  existing brace handling remain unchanged; no other new scratch words.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_adjstr.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_adjstr: FAIL ($*)" >&2; exit 1; }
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_adjstr_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_adjstr.expected || {
  echo "ncc_adjstr: FAIL"; diff -u src/tests/ncc_adjstr.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_adjstr: PASS positive (adjacent mixed-prefix strings)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_adjstr_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_adjstr: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_adjstr: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0061" "n2 !C0061" "n3 !C0061" "n4 !C0061" "n5 !C0061"
run_neg_batch "n6 !C0061" "n7 !C0061" "n8 !C0061" "n9 !C0061" "n10 !C0061"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_adjstr: PASS negatives (adjacent string diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_adjstr_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    "$T/pos.$cxx" > "$T/pos.$cxx.out"
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_adjstr.expected ||
      { echo "ncc_adjstr: FAIL host $cxx output"; diff -u src/tests/ncc_adjstr.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_adjstr_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_adjstr: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_adjstr.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_adjstr.expected ||
    { echo "ncc_adjstr: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_adjstr: native x64 PASS"
fi
echo "ncc_adjstr: PASS (adjacent string literals)"
