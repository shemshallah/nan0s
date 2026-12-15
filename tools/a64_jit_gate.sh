#!/bin/sh
# a64_jit_gate.sh - A64 CODELEN/EXECN substrate + NaN encoder -> native code.
# 1) a raw A64 block stored as data is copied and executed;
# 2) the NaN a64.nas encoder emits movz/str/ret and EXECN runs it.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
command -v qemu-system-aarch64 >/dev/null || {
  echo "a64_jit: SKIP (qemu-system-aarch64 not installed)"; exit 0; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}
mkdir -p "$TMPBASE" 2>/dev/null || TMPBASE="$PWD/build"
T="$TMPBASE/a64_jit.$$"
mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "a64_jit: FAIL ($*)" >&2; exit 1; }

for t in a64_execn_test a64_jit_test; do
  mkdir -p "$T/$t"
  sh tools/nasm0_nan.sh -v CMD=emit "src/tests/$t.nas" > "$T/$t/t.nan" 2> "$T/$t/e" || {
    cat "$T/$t/e" >&2; fail "$t nmk emit"; }
  grep -q '^words ' "$T/$t/e" || fail "$t no word count"
  TMPDIR="$T/$t" timeout 60 sh tools/a64_run.sh "$T/$t/t.nan" 20 > "$T/$t/out" 2> "$T/$t/err" || true
  got=$(head -1 "$T/$t/out" | tr -d '\r')
  [ "$got" = "O" ] || {
    echo "--- $t serial ---" >&2; cat -v "$T/$t/out" >&2
    tail -4 "$T/$t/err" >&2; fail "$t did not prove O"; }
done
printf 'O\n'
echo "a64_jit: PASS (CODELEN/EXECN; NaN encoder emits movz/str/ret; native block writes guest r1=42)"
