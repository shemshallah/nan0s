#!/bin/sh
# ncc_gate_qemu.sh - boot the native x86-64 image and stop as soon as the
# expected serial transcript is complete.  The guest HALT does not make QEMU
# exit, so polling the serial file avoids waiting for a fixed 120s timeout.
set -eu
[ $# -eq 4 ] || { echo "usage: ncc_gate_qemu.sh FLOPPY FULL SERIAL EXPECTED" >&2; exit 2; }
FLOPPY=$1
FULL=$2
SER=$3
EXPECTED=$4
TMP="${SER}.poll.$$"
QPID=
cleanup() {
  [ -n "$QPID" ] && kill "$QPID" 2>/dev/null || true
  wait "$QPID" 2>/dev/null || true
  rm -f "$TMP"
}
trap cleanup EXIT INT TERM
qemu-system-x86_64 -m 512 \
  -drive format=raw,if=floppy,file="$FLOPPY" \
  -drive format=raw,if=ide,file="$FULL" \
  -boot a -display none -serial file:"$SER" -no-reboot >/dev/null 2>&1 &
QPID=$!
MAX=${NCC_GATE_X64_TIMEOUT:-120}
LIMIT=$((MAX * 5))
i=0
matched=0
while [ "$i" -lt "$LIMIT" ]; do
  if [ -f "$SER" ]; then
    sed 's/^SPEL//' "$SER" 2>/dev/null | tr -d '\r' | sed '/^$/d' > "$TMP"
    if cmp -s "$TMP" "$EXPECTED"; then
      sleep 0.5
      sed 's/^SPEL//' "$SER" 2>/dev/null | tr -d '\r' | sed '/^$/d' > "$TMP"
      if cmp -s "$TMP" "$EXPECTED"; then
        matched=1
        break
      fi
    fi
  fi
  if ! kill -0 "$QPID" 2>/dev/null; then
    if [ -f "$SER" ]; then
      sed 's/^SPEL//' "$SER" 2>/dev/null | tr -d '\r' | sed '/^$/d' > "$TMP"
      cmp -s "$TMP" "$EXPECTED" && matched=1
    fi
    break
  fi
  sleep 0.2
  i=$((i + 1))
done
cleanup
trap - EXIT INT TERM
[ "$matched" -eq 1 ] || exit 1
exit 0
