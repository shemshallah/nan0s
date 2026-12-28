#!/bin/sh
# nasm0_nan.sh - NaN-native .nas assembler front end (nmk.awk emit replacement).
#
#   sh tools/nasm0_nan.sh -v CMD=emit [-v LABELS=FILE] SRC.nas > OUT.nan
#
# The source is flattened (.include expanded with host sh), loaded as bytes
# into the in-guest assembler at 0x400000, assembled twice, and the emitted
# canonical .nan text plus the label table are dumped back out by nan_cli.
# No gawk/nmk.awk is used. LABELS receives nmk-compatible "name word" lines.
set -eu
cd "$(dirname "$0")/.."
export LC_ALL=C
TMPBASE=${NAN0S_TMP:-$PWD/tmp}; mkdir -p "$TMPBASE"
T="$TMPBASE/nasm0_nan.$$"; mkdir -p "$T"
trap 'rm -rf "$T"' EXIT
fail() { echo "nasm0_nan: $*" >&2; exit 1; }

CMD=emit
LABELS=
SRC=
while [ $# -gt 0 ]; do
  case $1 in
    -v)
      [ $# -ge 2 ] || fail "-v needs NAME=VALUE"
      case $2 in
        CMD=*) CMD=${2#CMD=} ;;
        LABELS=*) LABELS=${2#LABELS=} ;;
        *) fail "unsupported -v $2" ;;
      esac
      shift 2 ;;
    -vCMD=*) CMD=${1#-vCMD=}; shift ;;
    *) SRC=$1; shift ;;
  esac
done
[ -n "$SRC" ] || fail "usage: nasm0_nan.sh -v CMD=emit [-v LABELS=FILE] SRC.nas"
[ -f "$SRC" ] || fail "missing $SRC"
[ "$CMD" = emit ] || fail "only CMD=emit is native (got $CMD)"
[ -x ./aarch64/android/nan_cli ] || fail "missing aarch64/android/nan_cli"
[ -f src/nan/nasm0_text_run.nan ] || fail "missing src/nan/nasm0_text_run.nan"

flat() # $1 = source path
{
  _f=$1
  _d=$(dirname "$_f")
  while IFS= read -r _line || [ -n "$_line" ]; do
    _t=${_line#"${_line%%[! 	]*}"}
    case $_t in
      .include[!A-Za-z0-9_]*|.include)
        _p=${_t#.include}
        _p=${_p#*\"}
        _p=${_p%%\"*}
        [ -n "$_p" ] || fail "bad .include in $_f: $_t"
        case $_p in
          /*) ( flat "$_p" ) ;;
          *) ( flat "$_d/$_p" ) ;;
        esac ;;
      *) printf '%s\n' "$_line" ;;
    esac
  done < "$_f"
}

# Fast path for standard ncc test carts: reuse one shared, content-keyed
# compiler driver and inject the test's c_src string at the fixed source word instead
# of reassembling the full compiler for every source variant.
if [ -z "$LABELS" ] && [ "${NAN0S_NASM_CACHE_OFF:-0}" != 1 ] && [ "$CMD" = emit ]; then
  DCACHE=${NCC_GATE_DRIVER_CACHE:-$PWD/.gate-cache/ncc_driver}
  if WORDS=$(python3 tools/ncc_gate_tool.py fast-assemble "$SRC" "$T/fast.nan" "$DCACHE" 2> "$T/fast.err"); then
    cat "$T/fast.nan"
    printf 'words %s\n' "$WORDS" >&2
    exit 0
  else
    fastrc=$?
    if [ "$fastrc" -eq 3 ] || [ "$fastrc" -eq 5 ]; then
      if [ "$fastrc" -eq 5 ]; then DMODE=compile; else DMODE=run; fi
      sh tools/ncc_gate_driver.sh "$DMODE" >/dev/null || fail "shared driver unavailable"
      WORDS=$(python3 tools/ncc_gate_tool.py fast-assemble "$SRC" "$T/fast.nan" "$DCACHE") || fail "combined image"
      cat "$T/fast.nan"
      printf 'words %s\n' "$WORDS" >&2
      exit 0
    elif [ "$fastrc" -eq 4 ]; then
      cat "$T/fast.err" >&2
      fail "shared driver/source word address conflict"
    fi
  fi
fi

CACHE=${NAN0S_NASM_CACHE:-$PWD/build/nasm0_cache}
CACHE_ON=1
[ "${NAN0S_NASM_CACHE_OFF:-0}" = 1 ] && CACHE_ON=0
flush_cache_key() {
  { cat "$T/flat.nas"; sha256sum src/nan/nasm0_text_run.nan; } | sha256sum | cut -d' ' -f1
}

flat "$SRC" > "$T/flat.raw"
[ -s "$T/flat.raw" ] || fail "empty source after flattening"

# nmk let an exported environment variable with the same name override any
# ".equ".  Preserve that build-config behaviour (NFS_MAX, NFS_CAP, ...) by
# rewriting the flat text before it enters the assembler.  Consult the
# exported environment only, never this script's local variables.
env > "$T/env.txt"
while IFS= read -r _line || [ -n "$_line" ]; do
  case $_line in
    .equ[!A-Za-z0-9_]*|.equ)
      set -- $_line
      _name=${2:-}
      if [ -n "$_name" ] && grep -q "^$_name=" "$T/env.txt"; then
        _val=$(sed -n "s/^$_name=//p" "$T/env.txt" | head -1)
        printf '.equ %s %s\n' "$_name" "$_val"
        continue
      fi ;;
  esac
  # .raw HHHH_PPPPPPPP_FFFF: the native grammar has no literal-word
  # directive, so map the head pair to its class nibble and emit .wraw.
  _trim=${_line#"${_line%%[! 	]*}"}
  case $_trim in
    .raw[!A-Za-z0-9_]*|.raw)
      set -- $_trim
      _spec=${2:-}
      _h1=${_spec%%_*}; _r=${_spec#*_}; _pay=${_r%%_*}; _h2=${_r#*_}
      case $_h1 in
        7FF1|7ff1) _n=0;; FFF1|fff1) _n=1;; 7FF8|7ff8) _n=2;; FFF8|fff8) _n=3;;
        *) echo "nasm0_nan: bad .raw near head '$_h1'" >&2; exit 1;;
      esac
      # the far head is stored byte-reversed: 7FF1 -> F17F, FFF1 -> F1FF, ...
      case $_h2 in
        F17F|f17f) _f=0;; F1FF|f1ff) _f=1;; F87F|f87f) _f=2;; F8FF|f8ff) _f=3;;
        *) echo "nasm0_nan: bad .raw far head '$_h2'" >&2; exit 1;;
      esac
      case $_pay in
        ''|*[!0-9A-Fa-f]*) echo "nasm0_nan: bad .raw payload '$_pay'" >&2; exit 1;;
      esac
      printf '.wraw %d,0x%s\n' $((_n * 4 + _f)) "$_pay"
      continue;;
  esac
  printf '%s\n' "$_line"
done < "$T/flat.raw" > "$T/flat.nas"

KEY=$(flush_cache_key)
if [ "$CACHE_ON" = 1 ] && [ -s "$CACHE/$KEY.nan" ] && [ -f "$CACHE/$KEY.words" ]; then
  cat "$CACHE/$KEY.nan"
  [ -z "$LABELS" ] || cp "$CACHE/$KEY.lab" "$LABELS"
  printf 'words %s\n' "$(cat "$CACHE/$KEY.words")" >&2
  exit 0
fi

run_cli() # $1 = output tag, rest = extra args
{
  _tag=$1; shift
  timeout 900 ./aarch64/android/nan_cli --img src/nan/nasm0_text_run.nan --mem 128 \
    --load-bytes "0x400000:$T/flat.nas" --steps 8000000000 --serial "$@" \
    > "$T/$_tag.out" 2> "$T/$_tag.err" || true
}

run_cli count --peek 0x40E1:2
set -- $(cat "$T/count.out")
[ "${1:-}" = P ] || {
  echo '--- serial ---' >&2; cat -v "$T/count.out" >&2
  tail -2 "$T/count.err" >&2; fail "assembly failed"; }
TLEN=$((0x$2)); LLEN=$((0x$3))
[ "$TLEN" -gt 0 ] || fail "assembler emitted no words"

run_cli dump --dump-bytes "0x3000000:$((TLEN + LLEN)):$T/all.bin"
set -- $(cat "$T/dump.out")
[ "${1:-}" = P ] || fail "dump pass failed"
head -c "$TLEN" "$T/all.bin" > "$T/text.nan"
tail -c "+$((TLEN + 1))" "$T/all.bin" > "$T/labels.txt"

{
  printf '%s\n' '; NaN16 guest program, generated by scaffold from mnemonics; word index in comments'
  cat "$T/text.nan"
} > "$T/out.nan"
if [ "$CACHE_ON" = 1 ]; then
  mkdir -p "$CACHE"
  cp "$T/out.nan" "$CACHE/$KEY.nan"
  cp "$T/labels.txt" "$CACHE/$KEY.lab"
  printf '%d\n' "$((TLEN / 19))" > "$CACHE/$KEY.words"
fi
if [ -n "$LABELS" ]; then
  cp "$T/labels.txt" "$LABELS"
fi
cat "$T/out.nan"
printf 'words %d\n' "$((TLEN / 19))" >&2
