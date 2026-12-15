#!/bin/sh
# npg1_pack.sh - emit an NPG1 program store as canonical .nan text.
#
#   sh tools/npg1_pack.sh --base 0x400000 [--out STORE.nan] NAME FILE.nan .nas...
#
# The output starts with ".org BASE" and lays out the mkprog.nas NPG1 format:
# 16-word header, 16-word directory entries, then payload words.  Program
# payload words keep their original near/far class, so an image that contains
# this store can execute them directly with n16i after mkprog_find/get.
#
# Layout (word addresses, all absolute):
#   base+0  magic "NPG1" (0x3147504E)   base+1  entry count
#   base+2  capacity                    base+3  next free word
#   base+4  payload base                base+5..15 zero
#   base+16+i*16 entry i:
#     0 name length  1 payload count  2 payload address  3 entry pc
#     4..7 packed name (4 bytes/word LE)  8..15 zero
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
BASE=0x400000
OUT=
while [ $# -gt 0 ]; do
  case $1 in
    --base) [ $# -ge 2 ] || { echo "npg1_pack: --base needs a value" >&2; exit 2; }; BASE=$2; shift 2 ;;
    --out) [ $# -ge 2 ] || { echo "npg1_pack: --out needs a file" >&2; exit 2; }; OUT=$2; shift 2 ;;
    --) shift; break ;;
    -*) echo "npg1_pack: unknown option $1" >&2; exit 2 ;;
    *) break ;;
  esac
done
[ $# -ge 2 ] || { echo "usage: npg1_pack.sh [--base N] [--out FILE] NAME FILE [NAME FILE ...]" >&2; exit 2; }
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/npg1.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
B=$((BASE))
N=$(( $# / 2 ))
[ "$N" -ge 1 ] && [ "$N" -le 4096 ] || { echo "npg1_pack: entry count $N out of range" >&2; exit 1; }

# First pass: assemble every program into word columns and sizes.
i=0
total=0
args="$*"
while [ $# -gt 0 ]; do
  name=$1; src=$2; shift 2
  [ -n "$name" ] && [ "${#name}" -le 16 ] || { echo "npg1_pack: bad name '$name'" >&2; exit 1; }
  [ -f "$src" ] || { echo "npg1_pack: missing $src" >&2; exit 1; }
  case $src in
    *.nas) sh tools/nasm0_nan.sh -v CMD=emit "$src" > "$T/p$i.nan" 2>"$T/p$i.err" || {
             echo "npg1_pack: assemble failed: $src" >&2; tail -2 "$T/p$i.err" >&2; exit 1; } ;;
    *.nan) cp "$src" "$T/p$i.nan" ;;
    *) echo "npg1_pack: $src must be .nas or .nan" >&2; exit 1 ;;
  esac
  grep -E '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/p$i.nan" > "$T/w$i.nan" || true
  cnt=$(wc -l < "$T/w$i.nan")
  [ "$cnt" -ge 1 ] || { echo "npg1_pack: $src has no words" >&2; exit 1; }
  eval "cnt$i=$cnt"
  total=$((total + cnt))
  i=$((i + 1))
done

paybase=$((B + 16 + 16 * N))
next=$((paybase + total))
{
  printf '.org 0x%X\n' "$B"
  w() { printf '7FF8_%08X_F87F\n' "$(($1 & 0xFFFFFFFF))"; }
  w 0x3147504E; w "$N"; w "$N"; w "$next"; w "$paybase"
  j=5; while [ "$j" -lt 16 ]; do w 0; j=$((j + 1)); done
  i=0; off=0
  set -- $args
  while [ $# -gt 0 ]; do
    name=$1; shift 2
    eval "cnt=\$cnt$i"
    entry=$((B + 16 + 16 * i))
    w "${#name}"; w "$cnt"; w $((paybase + off)); w 0
    # pack the name four bytes per word, little end first
    s=$name; k=0
    while [ "$k" -lt 4 ]; do
      v=0; b=0
      while [ "$b" -lt 4 ]; do
        if [ -n "$s" ]; then
          c=${s%"${s#?}"}; s=${s#?}
          code=$(printf '%d' "'$c")
          v=$((v | (code << (8 * b))))
        fi
        b=$((b + 1))
      done
      w "$v"
      k=$((k + 1))
    done
    j=8; while [ "$j" -lt 16 ]; do w 0; j=$((j + 1)); done
    off=$((off + cnt))
    i=$((i + 1))
  done
  i=0
  while [ $# -eq 0 ] && [ "$i" -lt "$N" ]; do
    grep -E '^[0-9A-Fa-f]{4}_[0-9A-Fa-f]{8}_[0-9A-Fa-f]{4}' "$T/w$i.nan"
    i=$((i + 1))
  done
} > "$T/store.nan"

if [ -n "$OUT" ]; then
  cp "$T/store.nan" "$OUT"
else
  cat "$T/store.nan"
fi
printf 'npg1: %d entries, %d payload words at base 0x%X\n' "$N" "$total" "$B" >&2
