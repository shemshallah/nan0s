#!/bin/sh
# acpi_nan.sh DUMP OUT - generate the checked-in ACPI .nas fixture text.
#
# The NaN generator reads the decoded dump at byte 0x200000 and writes .nas
# text at byte 0x800000.  AF_OLEN (word 0x400F) gives the exact byte count.
set -eu
cd "$(dirname "$0")/.."
[ $# -eq 2 ] || { echo "usage: acpi_nan.sh DUMP OUT" >&2; exit 2; }
DUMP=$1; OUT=$2
CLI=${NAN_CLI:-./aarch64/android/nan_cli}
IMG=${ACPI_FIXTURE_NAN:-src/nan/acpi_fixture_run.nan}
STEPS=${ACPI_FIXTURE_STEPS:-50000000}
[ -x "$CLI" ] || { echo "acpi_nan: missing $CLI" >&2; exit 1; }
[ -f "$IMG" ] || { echo "acpi_nan: missing $IMG" >&2; exit 1; }
[ -f "$DUMP" ] || { echo "acpi_nan: missing $DUMP" >&2; exit 1; }
T="${TMPDIR:-$PWD/tmp}/acpi_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT INT TERM

"$CLI" --img "$IMG" --mem 32 --load-bytes "0x200000:$DUMP" \
  --steps "$STEPS" --serial --peek 0x400F:1 > "$T/count.out" 2> "$T/count.err" || true
grep -qx 'P' "$T/count.out" || {
  echo "acpi_nan: generator failed" >&2
  tail -3 "$T/count.err" >&2
  exit 1
}
lhex=$(tail -n 1 "$T/count.out" | tr -d '\r')
case "$lhex" in
  [0-9A-Fa-f]*) ;;
  *) echo "acpi_nan: no output length ($lhex)" >&2; exit 1 ;;
esac
LEN=$((0x$lhex))
[ "$LEN" -gt 0 ] || { echo "acpi_nan: empty output" >&2; exit 1; }

"$CLI" --img "$IMG" --mem 32 --load-bytes "0x200000:$DUMP" \
  --steps "$STEPS" --dump-bytes "0x800000:$LEN:$T/out.nas" \
  > /dev/null 2> "$T/dump.err" || true
[ "$(wc -c < "$T/out.nas" 2>/dev/null || echo 0)" -eq "$LEN" ] || {
  echo "acpi_nan: dump failed" >&2
  tail -3 "$T/dump.err" >&2
  exit 1
}
cp "$T/out.nas" "$OUT"
