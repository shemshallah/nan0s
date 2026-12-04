# 64-bit pointer ABI plan (P0.2)

Status: `[x]` phases 0-3 are implemented.  Pointer objects are eight
bytes / eight aligned; pointer values are low-first pairs through loads,
stores, assignment, arithmetic, comparisons, casts, arrays, structs,
function calls/returns and varargs.  `sizeof`/`_Alignof` and the size_t
surface are 64-bit.  `ADDRH` banks 1..4 are implemented in the portable C
core and gated by `addr_h_core_gate`; ncc far dereferences select the bank
from the pointer high word and are gated by `ncc_ptr_far` (banks 1/2 ints,
arrays, structs, compound assignment and `++`).  Builtins and callbacks
still exchange the low word only and therefore target bank 0; far function
pointer calls are not part of this phase.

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

## Phase 1 - pointer type layout (done)

- Change the ncc pointer type to 8 bytes / 8 alignment, low word first.
- Update `sizeof`, `_Alignof`, struct layout, arrays and `offsetof`.
- Update `ncc_abi_sizes.expected` deliberately: pointers, `size_t`,
  `ptrdiff_t`, `uintptr_t`, `intmax_t` and the representative structs.
- Gate: `ncc_ptr_sizes` (new) plus the existing `ncc_abi_sizes`.
- Rollback: one commit; the old expected file is the rollback point.
- This phase alone breaks pointer loads/stores and calls; it is not a
  shippable state.

## Phase 2 - pointer IR and expressions (done for pairs)

- Two-word loads/stores, `&`, `*`, `[]`, `.`/`->`, pointer `+`/`-`, pointer
  difference, pointer comparisons, casts to/from integers and other pointers.
- Address arithmetic uses the pointee size; the pointer value itself is a
  64-bit low-first pair.  A new `I_SWAP2` IR op swaps two pairs for
  `integer + pointer`; pointer differences yield `ptrdiff_t` pairs.
- Function arguments, returns and varargs carry two words; builtins truncate
  pointer arguments to the low word after their declared cast and widen
  pointer returns at the shared builtin exit.
- Gate: `ncc_ptr_abi` (layout, arithmetic, struct member, call/return,
  varargs, cast round-trips, high-word preservation through pointer objects
  and arrays).

## Phase 3 - 64-bit dereference (done for data pointers)

- The portable C core and the i386 native core implement `ADDRH` banks 1..4,
  selected by port 0x4E15; bank 0 is normal guest memory and bank >= 5 traps
  `!A`.  `addr_h_core_gate` exercises the C-core banks, isolation and trap.
- Implemented: `I_FARLOAD`/`I_FARSTORE` save/select/restore `ADDRH` with
  register-only helper code, because the ncc interpreter itself is guest
  code and must not touch bank 0 while the bank is selected.  Far lvalues
  carry `W_LVAL=2`; member/subscript offsets use pair addition; `p_assign`
  saves the lvalue width and compound assignment duplicates both words.
- Gate: `ncc_ptr_far` (bank 1/2 ints, array subscripts, struct members,
  compound assignment, `++`).  Far function-pointer calls remain bank-0
  only.

### Phase 3 compiler design (next branch)

The pointer value is now a low-first pair; the remaining work is to keep the
high word attached to **lvalue addresses** until the load/store:

- Mark far lvalues with `W_LVAL = 2` and leave `[low, high]` on the eval
  stack.  Normal `I_LADDR`/`I_GADDR` lvalues stay one word (`W_LVAL = 1`).
- `*p`, `p->m`, and `p[i]` produce two-word lvalues when the pointer is a
  pair; `&` on such an lvalue returns the pair unchanged.
- Member offsets and subscripts on a two-word lvalue use pair addition, so
  offsets carry into the bank high word instead of wrapping the low word.
- `p_assign` saves the lvalue width (1 or 2) beside the type/op/bitfield
  fields; compound assignment duplicates both address words before loading
  the old value.
- Add `I_FARLOAD`/`I_FARSTORE`: save `ADDRH` with `INL 0x4E15`, select the
  pointer high word, perform the access at the low word, then restore the
  saved bank.  Bank 0 uses the same path (or the existing fast path).
- `px_emit_load/store` dispatch on the lvalue width.  Scalar, 64-bit pair and
  struct/union accesses all use the far helper; builtin boundaries remain
  low-word only.
- Gate: `ncc_ptr_far` (bank 0 and bank 1 objects, high-word arrays/structs,
  far stores, and a call through a far function pointer).

## Phase 4 - libc and OS ABI (size_t half done)

- Migrate every pointer parameter/return in the product and gate libc:
  `char *`, `void *`, `FILE *`, `struct` pointers, `argv`, `environ`,
  `malloc`/`free`/`memcpy`, stdio, NANIX fs/syscalls and the GUI text ABI.
- `size_t`, `ptrdiff_t`, `uintptr_t`, `intmax_t` are 8; the size_t
  parameters of malloc/calloc/realloc/aligned_alloc, mem*/strn*/wcsn*/wmem*,
  printf `%zu`/snprintf/vsnprintf/swprintf/vswprintf, fread/fwrite, qsort,
  bsearch, strftime and the multibyte entry points are migrated.
- Size_t-returning builtins (strlen/strspn/strn*, wcs*, mem/mbr/stdio
  families) keep their 32-bit handler result and `ni_size_ret` appends a
  sign-extended high word at the shared builtin exit, so `(size_t)-1/-2/-3`
  sentinels compare correctly while user prototypes that declare a 32-bit
  return still work.
- Pointer arithmetic drops the high word of a size_t/long long offset before
  the 32-bit scale/add, and assignment expressions now report the lvalue's
  type for two-word lvalues.
- `sizeof` and `_Alignof` push a low-first `size_t` pair; compile-time
  `_Static_assert` pops the low word after executing the constant IR.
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

## Implemented

- `ty_ptr` size/alignment is 8.
- `ncc_abi_sizes.expected` now records `sizeof(void*) = 8`,
  `_Alignof(void*) = 8`, and `struct { char; void * } = 16/8`; the size
  gate passes.
- `ncc_ptr_abi_test.nas` + `ncc_ptr_abi.sh` cover pointer arrays, structs,
  arithmetic, casts, function parameters/returns and pointer-to-pointer
  arrays; the gate passes.
- `size_t`, `ptrdiff_t`, `intptr_t` and `uintptr_t` are 8 bytes;
  `ncc_abi_sizes.expected` records `8 8 8 8 8` for the pointer/size line.
- `ncc_size_t_test.nas` + `ncc_size_t.sh` cover 64-bit size arithmetic,
  malloc/calloc/realloc, mem*/strn*/strndup, `%zu`, snprintf, qsort and
  bsearch; the gate passes.
- `ncc_size_t` also covers `ptr += size_t`, the value of an assignment
  expression with a two-word lvalue, and `sizeof`/`_Alignof` as size_t.
- The full c-testsuite (57 cases) and the binary64/ABI/GUI/editor/fs gates
  still pass on the pointer-8 / size_t-8 image.

## Next commit

The high-word `ADDRH` dereference phase: map pointer high words to banks,
add a runtime dereference helper for LOAD/STORE/array/member paths, and gate
`ncc_ptr_far` (bank 0 and bank 1 objects, far function pointer).
