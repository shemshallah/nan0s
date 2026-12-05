# ncc_alias — C11 aliasing/effective-type runtime gate

Status: implemented and gated (2026-12-04).

Files:

- `src/tests/ncc_alias_test.nas` — C source compiled and run by ncc.
- `src/tests/ncc_alias.expected` — exact stdout.
- `tools/ncc_alias_gate.sh`.

## What it proves

- union member punning (`int` -> `unsigned char[4]`) reads the little-endian
  object bytes;
- `unsigned char *` may inspect and modify an `unsigned int` object;
- `memcpy` preserves the exact binary32 bit pattern of `1.0f`;
- a `struct S *` viewed as `int *` sees the two member words;
- `malloc`/`free` round-trip an `int` object.

Exact output:

```
D A 4
44 33 22 11
1122aa44
3f800000
7
1 2
ncc_alias: PASS (union/char/memcpy views, little-endian bytes, struct view)
```

## Scope

ncc has no optimizer, so this is a **runtime semantics** gate, not a proof
that an optimizing compiler would preserve strict-aliasing rules.  The open
part is an optimizer/alias-analysis gate if ncc ever gains one.

## Frontier ideas

1. Add an `-O` alias-analysis mode and re-run this source under it; fail if
   any observation changes.
2. Add `restrict`-qualified cases and a negative gate for overlapping
   `memcpy` (undefined; must be rejected or documented).
3. Add effective-type tests for allocated objects written through one type
   and read through another compatible type.
