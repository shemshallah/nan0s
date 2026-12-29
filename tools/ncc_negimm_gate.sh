#!/bin/sh
# ncc_negimm_gate.sh - eliminate direct negative LD/ST immediates from the
# compiler/runtime include closure:
#  - direct negative LD/ST/LDB/STB/LDN/STW immediates are zero-extended by the
#    NaN16 core, so legacy save/restore frames using `ST rX,r14,-N` / `LD
#    rX,r14,-N` silently addressed a far scratch area instead of their frame.
#    Rewritten sites:
#      * ncc_putc npc_fd full register save/restore (positive locals under a
#        bumped r14 around st_fd_putc);
#      * std_type_info_ahead / peek_std_type_info result slot via ADDI+LD;
#      * ni_malloc_aligned header stores (raw pointer/magic before aligned
#        payload) via ADDI+ST;
#      * stdio st_fd_write/st_fd_putc/st_fd_puts/st_fd_read rewritten with
#        proper positive-offset local frames and call-frame bump/restore.
#  - gate source audit scans the full include closure and fails if any direct
#    negative LD/ST/LDB/STB/LDN/STW immediate reappears.
# Positive covers printf/puts/putchar/fputs/fwrite/fprintf(stdout) routing
# through npc_fd + stdio, file fopen/fputs/fputc/fgets/remove, std::type_info
# lookahead + typeid comparisons/name access, malloc/free, host clang++/g++
# parity and native x86-64.  10 negatives cover malformed typeid/type_info and
# qualified std lookahead syntax rejected by both hosts.  Limits: none beyond
# the audited include closure; aligned_alloc call parsing and ni_malloc_aligned
# runtime coverage live in ncc_builtinids_gate; no new scratch words.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/ncc_negimm.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x "$CLI" ] || (cd aarch64/android && make -s nan_cli)
fail() { echo "ncc_negimm: FAIL ($*)" >&2; exit 1; }
python3 - <<'AUDIT' || fail "negative direct LD/ST immediate in include closure"
import pathlib, re, sys
sys.path.insert(0, 'tools')
import ncc_gate_tool as g
files = g.include_closure(pathlib.Path('src/tests/ncc_shared_driver.nas'))
pat = re.compile(r'^\s*(LD|ST|LDB|STB|LDN|STW)\s+r\d+\s*,\s*r\d+\s*,\s*-\d+', re.I)
bad = []
for p, data in files.items():
    for i, ln in enumerate(data.decode(errors='ignore').splitlines(), 1):
        if pat.search(ln):
            bad.append(f'{p.relative_to(pathlib.Path(".").resolve())}:{i}: {ln.strip()}')
if bad:
    print('\n'.join(bad[:20]), file=sys.stderr)
    sys.exit(1)
AUDIT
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
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_negimm_test.nas > "$T/a.nan" 2> "$T/e" || {
  cat "$T/e" >&2; fail "assemble"; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 1300000000 --serial > "$T/out" 2> "$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
cmp -s "$T/got" src/tests/ncc_negimm.expected || {
  echo "ncc_negimm: FAIL"; diff -u src/tests/ncc_negimm.expected "$T/got" | head -80
  tail -2 "$T/err"; exit 1; }
echo "ncc_negimm: PASS positive (stdio/type_info/heap frame paths)"
run_neg_batch() {
  for spec in "$@"; do
    n=${spec%% *}; code=${spec##* }
    (
      if ! sh tools/nasm0_nan.sh -v CMD=emit "src/tests/ncc_negimm_${n}_test.nas" > "$T/$n.nan" 2> "$T/$n.e"; then
        cat "$T/$n.e" >&2
        echo "ncc_negimm: FAIL assemble $n" >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
      "$CLI" --img "$T/$n.nan" --mem 128 --steps 700000000 --serial > "$T/$n.out" 2> "$T/$n.err" || true
      if grep -q "$code" "$T/$n.out"; then
        echo 0 > "$T/$n.rc"
      else
        echo "ncc_negimm: FAIL negative $n ($code)" >&2
        cat -v "$T/$n.out" | head -3 >&2
        echo 1 > "$T/$n.rc"
        exit 1
      fi
    ) &
  done
  wait || true
}
run_neg_batch "n1 !C0007" "n2 !C0009" "n3 !C0007" "n4 !C0007" "n5 !C0006"
run_neg_batch "n6 !C0006" "n7 !C0006" "n8 !C0048" "n9 !C0009" "n10 !C0048"
for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
  [ "$(cat "$T/$n.rc" 2>/dev/null)" = 0 ] || fail "negative $n"
done
echo "ncc_negimm: PASS negatives (type_info/lookahead diagnostics)"
if command -v clang++ >/dev/null 2>&1 && command -v g++ >/dev/null 2>&1; then
  python3 tools/ncc_gate_tool.py extract-standard src/tests/ncc_negimm_test.nas "$T/pos.bin"
  tr -d '\000' < "$T/pos.bin" > "$T/pos.cpp"
  for cxx in clang++ g++; do
    "$cxx" -std=c++17 -w "$T/pos.cpp" -o "$T/pos.$cxx"
    (cd "$T" && "./pos.$cxx" > "pos.$cxx.out")
    cmp -s "$T/pos.$cxx.out" src/tests/ncc_negimm.expected ||
      { echo "ncc_negimm: FAIL host $cxx output"; diff -u src/tests/ncc_negimm.expected "$T/pos.$cxx.out" | head -30; exit 1; }
  done
  for n in n1 n2 n3 n4 n5 n6 n7 n8 n9 n10; do
    python3 tools/ncc_gate_tool.py extract-standard "src/tests/ncc_negimm_${n}_test.nas" "$T/$n.bin"
    tr -d '\000' < "$T/$n.bin" > "$T/$n.cpp"
    for cxx in clang++ g++; do
      if "$cxx" -std=c++17 -fsyntax-only "$T/$n.cpp" >/dev/null 2>&1; then
        fail "host $cxx accepted negative $n"
      fi
    done
  done
  echo "ncc_negimm: host clang++/g++ PASS"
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
  sh tools/ncc_gate_qemu.sh "$T/floppy.img" "$T/full.img" "$T/x.ser" src/tests/ncc_negimm.expected || true
  sed 's/^SPEL//' "$T/x.ser" | tr -d '\r' | sed '/^$/d' > "$T/x.got"
  cmp -s "$T/x.got" src/tests/ncc_negimm.expected ||
    { echo "ncc_negimm: FAIL (native x64)"; cat -v "$T/x.ser" | head -5; exit 1; }
  echo "ncc_negimm: native x64 PASS"
fi
echo "ncc_negimm: PASS (negative immediate audit + stdio/type_info/heap paths)"
