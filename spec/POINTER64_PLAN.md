# 64-bit pointer ABI plan (P0.2)

Status: `[~]` phase 0 (plan + baseline) complete; phase 1 is the first atomic
change.  This is deliberately separate from the binary64 work: pointer width
touches every address expression, every libc/OS prototype and every struct.

## Current baseline

`ncc_abi_sizes` records the pre-64-bit ABI:

```
char short int long llong float double ldouble ptr
1    2     4   4    8     4     8      8       4
size_t ptrdiff_t uintptr_t intmax_t = 4 4 4 8
```

The VM has four 64 MiB `ADDRH` banks selected through port 0x4E15; the guest
word index is still 32-bit.  A 64-bit pointer must therefore carry both a
word index and a bank/high word, not just a larger `sizeof`.

## Phase 1 - pointer type layout

- Change the ncc pointer type to 8 bytes / 8 alignment, low word first.
- Update `sizeof`, `_Alignof`, struct layout, arrays and `offsetof`.
- Update `ncc_abi_sizes.expected` deliberately: pointers, `size_t`,
  `ptrdiff_t`, `uintptr_t`, `intmax_t` and the representative structs.
- Gate: `ncc_ptr_sizes` (new) plus the existing `ncc_abi_sizes`.
- Rollback: one commit; the old expected file is the rollback point.
- This phase alone breaks pointer loads/stores and calls; it is not a
  shippable state.

## Phase 2 - pointer IR and expressions

- Two-word loads/stores, `&`, `*`, `[]`, `.`/`->`, pointer `+`/`-`, pointer
  difference, pointer comparisons, casts to/from integers and other pointers.
- Address arithmetic uses the pointee size; the pointer value itself is a
  64-bit low-first pair.
- Function arguments, returns and varargs carry two words; update the IR
  signature/type vectors and the ABI copy paths.
- Gate: `ncc_ptr_abi` (layout, arithmetic, struct member, call/return,
  varargs, cast round-trips).

## Phase 3 - 64-bit dereference

- Map the pointer high word to an `ADDRH` bank plus the low word index.
- Add a runtime dereference helper used by LOAD/STORE/array/member paths;
  direct guest loads still use the low word when the bank is zero.
- Function pointers carry the same pair; far calls use the high word.
- Gate: `ncc_ptr_far` (bank 0 and bank 1 objects, high-address model view,
  call through a far function pointer).

## Phase 4 - libc and OS ABI

- Migrate every pointer parameter/return in the product and gate libc:
  `char *`, `void *`, `FILE *`, `struct` pointers, `argv`, `environ`,
  `malloc`/`free`/`memcpy`, stdio, NANIX fs/syscalls and the GUI text ABI.
- Update `size_t`, `ptrdiff_t`, `uintptr_t`, `intmax_t` to 8.
- Re-run `ncc_ctests`, `ncc_iso_c`, `ncc_gui`, `ncc_editor`, `ncc_fs`,
  `ncc_double_*`, `ncc_abi_*` and the full Android suite.
- Gate: `ptr_abi_suite` plus the existing full battery.

## Rules

- Do not mix phase 1 with a partial phase 2; the tree must build at each
  committed phase even if a gate is intentionally updated.
- Keep pointers low-first like `double`; do not reuse the double pair helpers
  directly because pointer arithmetic and bank selection are different.
- Do not change `int`/`long` width or the 32-bit guest word size.
- The pointer migration is an ABI break: every expected file that observes
  `sizeof`, offsets, varargs or struct copies must be reviewed deliberately.

## First next commit

`ptr64: pointer type is eight bytes` on a dedicated branch:
1. ncc type table size/align for `TY_PTR`.
2. `ncc_abi_sizes.expected` updated to the 64-bit target.
3. `ncc_ptr_sizes` gate added, expected to pass only after phase 2/3.
4. No merge to main until the pointer battery and the full suite are green.
