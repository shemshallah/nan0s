# NaN-Awk

Status: engine + fixtures working (2026-12-07).  Gate: `tools/nawk_gate.sh`.

NaN-Awk removes host `awk` from the product path.  A program is a NaN16
payload stream; pattern matching is the certified literal scan, not a
userspace regex loop.

## Encoding

Current NaN16 payload (32 bits):

    [ op:6 | arg1:8 | arg2:8 | flags:10 ]

The 51-bit double-NaN layout is the outer/nanix stream form.  The engine can
widen the payload without changing the opcode table.

## Opcodes

| Op | Value | Awk | Semantics |
| --- | --- | --- | --- |
| `AWK_BEGIN` | 1 | BEGIN | initialize (registers are zeroed by the engine) |
| `AWK_SCAN` | 2 | main loop | next `[nf, fields...]`; EOF -> `arg2` |
| `AWK_MATCH` | 3 | `/pattern/` | flags 0 = always, 1 = literal; hit -> `arg2` |
| `AWK_FIELD` | 4 | `$n` | `flags` = 1-based field |
| `AWK_GET` | 5 | `a[key]` | payload-keyed table load |
| `AWK_SET` | 6 | `a[key]=v` | payload-keyed table store |
| `AWK_ADD` | 7 | `x += y` | `reg[arg1] += reg[arg2]` |
| `AWK_CONST` | 8 | literal | `reg[arg1] = flags` |
| `AWK_PRINT` | 9 | print | decimal + newline |
| `AWK_END` | 10 | END | no-op marker |
| `AWK_JMP` | 11 | control flow | `pc = arg1` |
| `AWK_HALT` | 12 | exit | stop with 0 |
| `AWK_RMATCH` | 13 | regex | run regex program `arg1`, hit -> `arg2` |
| `AWK_PRINTCAP` | 14 | `$n` print | print slice `save[2n]..save[2n+1]` |
| `AWK_EMIT32` | 15 | binary output | write `reg[arg1]` as 4 LE bytes |
| `AWK_ARG` | 16 | arguments | `reg[arg1] = args[flags]` |
| `AWK_EMIT8` | 17 | binary output | write `reg[arg1]` as one byte |
| `AWK_BSWAP` | 18 | endian | byte-swap `reg[arg2]` into `reg[arg1]` |
| `AWK_EMIT32BE` | 19 | binary output | write `reg[arg1]` as 4 BE bytes |
| `AWK_MUL` | 20 | arithmetic | `reg[arg1] = reg[arg2] * reg[flags]` |
| `AWK_DIV` | 21 | arithmetic | unsigned divide |
| `AWK_MOD` | 22 | arithmetic | unsigned modulo |
| `AWK_JLT` | 23 | control | jump `flags` if `reg[arg1] < reg[arg2]` |
| `AWK_JGT` | 24 | control | jump if greater |
| `AWK_JEQ` | 25 | control | jump if equal |
| `AWK_MOV` | 26 | data | `reg[arg1] = reg[arg2]` |
| `AWK_EMITBLK` | 27 | binary output | emit `count` words as 4 LE bytes each |
| `AWK_PEEK` | 28 | memory | `reg[arg1] = mem[reg[arg2]]` |
| `AWK_POKE` | 29 | memory | `mem[reg[arg1]] = reg[arg2]` |
| `AWK_EMITZ` | 30 | binary output | emit `reg[arg1]` zero bytes |

## Regex states (Thompson NFA)

A regex is another NaN payload array.  The same field split is used:

| Op | Value | Meaning |
| --- | --- | --- |
| `REG_CHAR` | `0x30` | literal payload in `flags`, next in `arg1` |
| `REG_ANY` | `0x31` | any one payload, next in `arg1` |
| `REG_CLASS` | `0x32` | class index in `flags`, next in `arg1` |
| `REG_SPLIT` | `0x33` | epsilon fork to `arg1` and `arg2` |
| `REG_JMP` | `0x34` | epsilon jump to `arg1` |
| `REG_SAVE` | `0x35` | save position in slot `arg1`, next `arg2` |
| `REG_MATCH` | `0x36` | accept |
| `REG_START` | `0x37` | `^`, next in `arg1` |
| `REG_END` | `0x38` | `$`, next in `arg1` |
| `REG_GREEDY` | `0x39` | priority hint, next in `arg1` |

The engine runs a parallel state set: epsilon closure (`SPLIT`/`JMP`/`SAVE`/
`START`/`END`/`MATCH`) followed by one consume step for `CHAR`/`ANY`/`CLASS`.
There is no backtracking and no exponential path.  Classes are range tables:

    clstab: .word @cls_digit, 1
    cls_digit: .word 48, 57

Captures use `REG_SAVE` slots; `$n` is a payload slice between two saved
positions.

`/error[0-9]+/` compiles to eight states:

    CHAR e -> 1
    CHAR r -> 2
    CHAR r -> 3
    CHAR o -> 4
    CHAR r -> 5
    CLASS 0 (0-9) -> 6
    SPLIT 5, 7
    MATCH

Capture groups are `REG_SAVE` markers.  `/(error)([0-9]+)/` uses slots
`0/1` for `$1` and `2/3` for `$2`:

    SAVE 0 -> CHAR e ... CHAR r -> SAVE 1 -> SAVE 2
    CLASS 0 -> SPLIT back to CLASS, exit -> SAVE 3 -> MATCH

`AWK_PRINTCAP` prints the payload slice between `save[2n]` and
`save[2n+1]`; no string copy.  The matcher keeps the **last** accept while
the state set still consumes, giving the longest match for `+`.

## Endianness

The NaN word payload is little-endian in memory, while the far face is the
byte-swapped view.  `AWK_BSWAP` stores the value in a scratch NaN word,
runs `BSWAPM`, and loads the payload back: that is the same word read from
the other face, with no separate byte buffer.  `AWK_EMIT32BE` uses that
swap before emitting.  A producer can emit LE and BE from one value by
calling `AWK_EMIT32` then `AWK_EMIT32BE`; consumers choose the face.

## Data model

- Record stream: `[nf, field1, ..., fieldnf]`; `nf = 0` is EOF.
- Literal table: `.word <payload array>, <length>`; `AWK_MATCH` with
  `flags = 1` selects `arg1` as the literal index.
- Associative table: up to 16 `(key,value)` payload pairs, linear search.
- Registers: 16 payload words.  `r0` is not special to the engine.
- Text ingest: `nawk_encode_text src dst` turns raw byte payloads into
  `[nf, fields...]`; lines end at LF, fields at space/tab/LF, ASCII digits
  accumulate numeric payloads.  The engine still sees only payload slices.
- Raw line ingest: `nawk_encode_lines src dst` emits `[len, bytes...]` per
  line with no field split or numeric conversion; the literal/NFA matcher
  scans the characters directly.

## Engine

`src/lib/nawk.nas`:

    nawk_run r1=program r2=program length r3=record stream
             r4=literal table r5=regex table r6=class table
             r7=byte output buffer r8=argument payloads -> 0/-1

The interpreter fetches one payload, decodes `op/arg1/arg2/flags`, and
dispatches.  The scan/match path is the same hit/miss shape certified in
`formal/utm/MinskyNaN16LiteralScan.v` (`scan_iter_safe`, `SG_hit_run`,
`SG_safe_twelve_mismatch`).

## Fixtures

`src/tests/nawk_test.nas`:

- `awk '{ sum += $2 } END { print sum }'` -> `120`
- `awk '/error/ { count++ } END { print count }'` -> `2`
- `awk '{ a[$1] += $2 } END { print a[10] }'` -> `4`
- `awk '/error[0-9]+/ { count++ } END { print count }'` -> `2`
- `awk '/(error)([0-9]+)/ { print $1; print $2 }'` -> `error`, `123`
- text ingest `"1 10\n2 20\n3 30\n"` then `sum += $2` -> `60`
- `AWK_EMIT32` writes `1+2` as four LE bytes -> word `3`
- `AWK_ARG 7,5` + `AWK_EMIT8` -> byte `12`
- `0x11223344` LE then `AWK_EMIT32BE` -> `287454020`, `1144201745`
- `(7*5)/5 + 7%5` -> `9`; loop sum 0..4 -> `10`
- `AWK_EMITBLK` from a word array -> `1`, `2`, `3`
- `AWK_POKE`/`AWK_PEEK` -> `4660`; `AWK_EMITZ` -> word `0`
- raw lines `error here / hello / error 42` + `/error/` -> `2`

All fourteen run in 35,209 guest steps on `nan_cli`.

## Native assembler self-host

`src/nan/nawk_selfhost.nan` embeds the flattened NaN-Awk source plus the
expected 131,341 words/classes.  The NaN-native `nasm0` runs two passes
entirely in-guest and compares every payload and class:

```text
nawk_selfhost: PASS (nasm0 assembles 131341 words/classes; 10097338 steps)
nawk_manifest_selfhost: PASS (nasm0 assembles 132795 words/classes; 11005183 steps)
```

`tools/nawk_selfhost_gate.sh` and
`tools/nawk_manifest_selfhost_gate.sh` use no gawk, nmk.awk, dd, or cmp.
This is the point where both NaN-Awk artifacts stopped needing a host
assembler at run time.

## Assemble-and-run in one guest

`src/nan/nawk_execself.nan` closes the loop: `nasm0` assembles the flattened
source at base 0, then the program jumps to word 0 and executes the engine.
No reference comparison and no host assembler are involved; the serial output
is the fixture output itself:

```text
nawk_execself: PASS (nasm0 assembles and runs the engine; 7508572 steps)
```

This exposed a real assembler bug: nasm0's scratch variables lived at words
6273–6299, so any program assembled at base 0 whose `.org` padding crossed
that range overwrote the assembler's own state.  The variables now live in
the reserved `LDS`/`STS` bank at `0xF0000`; both host `nmk.awk` and in-guest
`nasm0` rewrite `LD`/`ST` with such addresses to `LDS`/`STS`.

`src/nan/nasm0_selfhost.nan` validates that rewrite on the assembler's own
source: in-guest `nasm0` assembles the flattened `nasm.nas` and matches the
reference 3,920 words/classes:

```text
nasm0_selfhost: PASS (nasm0 assembles 3920 words/classes; 11448612 steps)
```

## Host-tool port: `manifest_mk`

`src/tests/nawk_manifest_test.nas` emits the full 4096-byte product manifest
from payload arguments (digests, key id, public key, root, tag, signature).
The expected manifest is embedded in guest memory and compared word-by-word
by NaN code.  The checked-in `src/nan/nawk_manifest.nan` artifact passes in
58,309 guest steps; `tools/nawk_manifest_gate.sh` needs no gawk, nmk.awk,
dd, or cmp.

`manifest_build.sh` now uses only native writers: `manifest_nan.sh` for the
4096-byte manifest, `hexbin_nan.sh` for field packing, `dd_nan.sh` for byte
slicing, and `ots_sign_nan.sh` for the Winternitz signature.  The OTS signer
(`src/nan/ots_cli_run.nan`) emits sig/pub/kid/anchor byte-identically to the
old gawk implementation (`ots_sign_nan_gate`).  gawk remains only in the
differential oracles and in the `.raw` fixture assembler paths.

## Replacement order

1. Engine + fixtures (done).
2. Port the small line-oriented gates; host shell only launches `nan_cli`.
3. Replace `mkimg.awk`, `nflat.awk`, `manifest_mk.awk`,
   `nnuma_import.awk`; byte-compare against the current fixtures.
4. Replace `nmk.awk`/`a64.awk` last, after the certified scan proof is
   wired to the full pattern engine.
5. Delete host awk from the product build path; CI keeps it only as a
   differential oracle until the NaN-Awk gates are green.

Per-tool line counts, references and stages: `spec/AWK_MIGRATION.md`.
