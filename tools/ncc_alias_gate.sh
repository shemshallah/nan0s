#!/bin/sh
# ncc_alias_gate.sh - C11 aliasing/effective-type behaviour on ncc.
#
# Compiles a C source that accesses objects through a union, char pointers and
# memcpy, plus a struct-to-int pointer view.  ncc has no optimizer, so this is
# a runtime-semantics gate, not a strict-aliasing optimizer proof.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-$PWD/tmp}/nccalias.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_alias_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_alias: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 64 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_alias.expected; then
  echo "ncc_alias: PASS (union/char/memcpy views, little-endian bytes, struct view)"
else
  echo "ncc_alias: FAIL"; diff -u src/tests/ncc_alias.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
