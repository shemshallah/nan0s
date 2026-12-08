#!/bin/sh
# tools/ncc_abi_double.sh - 8-byte f32-pair double ABI runtime gate.
# Covers struct layout/alignment, double arrays and stride, globals, a double
# argument/return, va_arg(ap,double), printf %f, union representation,
# compound assignment, if(double) and prefix/postfix ++/--.
set -e; cd "$(dirname "$0")/.."; export LC_ALL=C
T="${TMPDIR:-/tmp}/nccabidouble.$$"; mkdir -p "$T"; trap 'rm -rf "$T"' EXIT
CLI=aarch64/android/nan_cli; [ -x $CLI ] || (cd aarch64/android && make -s nan_cli)
sh tools/nasm0_nan.sh -v CMD=emit src/tests/ncc_abi_double_test.nas > "$T/a.nan" 2>"$T/e" || {
  echo "ncc_abi_double: FAIL (assemble)"; cat "$T/e"; exit 1; }
"$CLI" --img "$T/a.nan" --mem 128 --steps 200000000 --serial > "$T/out" 2>"$T/err" || true
sed -e 's/^\[nan_cli\].*$//' -e '/^$/d' "$T/out" > "$T/got"
if cmp -s "$T/got" src/tests/ncc_abi_double.expected; then
  echo "ncc_abi_double: PASS (struct/array layout, call/return, varargs, union, ++/--)"
else
  echo "ncc_abi_double: FAIL"; diff -u src/tests/ncc_abi_double.expected "$T/got" | head -20
  tail -2 "$T/err"; exit 1
fi
