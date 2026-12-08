#!/bin/sh
# nasm0_nan_gate.sh - native nmk-compatible emitter (words + labels).
#
# nasm0_nan.sh flattens includes with sh, assembles in-guest, and dumps the
# canonical text plus the NPG1-style label table.  The boot-smoke source is
# compared word/class and label-for-label with the committed nmk reference.
# NASM0_NAN_FULL=1 also emits the full product guest (~1 min) and compares
# every canonical word with src/nan/nixsched.nan.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nasm0_nan: FAIL ($*)" >&2; exit 1; }

[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
[ -f src/nan/nasm0_cli_ref.nan ] || fail "missing reference"

sh tools/nasm0_nan.sh -v CMD=emit -v LABELS="$T/labels" \
  src/tests/nan0s_boot_smoke.nas > "$T/out.nan" 2> "$T/emit.err" ||
  { cat "$T/emit.err" >&2; fail "emit"; }

grep -oE '^[0-9A-F]{4}_[0-9A-F]{8}_[0-9A-F]{4}' "$T/out.nan" > "$T/words"
grep -oE '^[0-9A-F]{4}_[0-9A-F]{8}_[0-9A-F]{4}' src/nan/nasm0_cli_ref.nan > "$T/ref.words"
cmp -s "$T/words" "$T/ref.words" || fail "boot-smoke words differ from nmk"
printf 'loop 4\ndone 10\nmsg 11\n' | sort > "$T/want.labels"
sort "$T/labels" > "$T/got.labels"
cmp -s "$T/got.labels" "$T/want.labels" || fail "boot-smoke labels differ from nmk"

if [ "${NASM0_NAN_FULL:-0}" = 1 ]; then
  echo "nasm0_nan: emitting full product guest (NASM0_NAN_FULL=1)" >&2
  sh tools/nasm0_nan.sh -v CMD=emit src/gui/gui_sched_boot.nas \
    > "$T/gui.nan" 2> "$T/gui.err" ||
    { cat "$T/gui.err" >&2; fail "full guest emit"; }
  grep -oE '^[0-9A-F]{4}_[0-9A-F]{8}_[0-9A-F]{4}' "$T/gui.nan" > "$T/gui.words"
  grep -oE '^[0-9A-F]{4}_[0-9A-F]{8}_[0-9A-F]{4}' src/nan/nixsched.nan > "$T/gui.ref"
  cmp -s "$T/gui.words" "$T/gui.ref" || fail "full guest words differ from nmk"
  echo "nasm0_nan: full guest $(wc -l < "$T/gui.words") words match" >&2
fi

steps=$(grep -o '[0-9]* steps' "$T/emit.err" | tail -1 || true)
echo "nasm0_nan: PASS (native words+labels match nmk; ${steps:-})"
