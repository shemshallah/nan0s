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

## Data model

- Record stream: `[nf, field1, ..., fieldnf]`; `nf = 0` is EOF.
- Literal table: `.word <payload array>, <length>`; `AWK_MATCH` with
  `flags = 1` selects `arg1` as the literal index.
- Associative table: up to 16 `(key,value)` payload pairs, linear search.
- Registers: 16 payload words.  `r0` is not special to the engine.

## Engine

`src/lib/nawk.nas`:

    nawk_run r1=program r2=program length r3=record stream
             r4=literal table -> 0/-1

The interpreter fetches one payload, decodes `op/arg1/arg2/flags`, and
dispatches.  The scan/match path is the same hit/miss shape certified in
`formal/utm/MinskyNaN16LiteralScan.v` (`scan_iter_safe`, `SG_hit_run`,
`SG_safe_twelve_mismatch`).

## Fixtures

`src/tests/nawk_test.nas`:

- `awk '{ sum += $2 } END { print sum }'` -> `120`
- `awk '/error/ { count++ } END { print count }'` -> `2`
- `awk '{ a[$1] += $2 } END { print a[10] }'` -> `4`

All three run in 4,671 guest steps on `nan_cli`.

## Replacement order

1. Engine + fixtures (done).
2. Port the small line-oriented gates; host shell only launches `nan_cli`.
3. Replace `mkimg.awk`, `nflat.awk`, `manifest_mk.awk`,
   `nnuma_import.awk`; byte-compare against the current fixtures.
4. Replace `nmk.awk`/`a64.awk` last, after the certified scan proof is
   wired to the full pattern engine.
5. Delete host awk from the product build path; CI keeps it only as a
   differential oracle until the NaN-Awk gates are green.
