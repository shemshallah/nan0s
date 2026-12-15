# The NaN lattice vs NaN16: analysis and refactor options

Source studied: `NaN Lattice_ a computer made of not-a-numbers.html` and
`NaN Bare Metal — 16 Operand Test.html` (both in Download).  This note is the
comparison and the resulting design position.

## 1. What the lattice actually is

Every cell is a **real 64-bit IEEE-754 NaN double** held as two u32 halves.
Four header bits are lifted out of it:

| bit | meaning |
|---|---|
| 63 | sign of the near face |
| 51 | quiet bit of the near face |
| 11 | quiet bit of the far face |
| 7  | sign of the far face |

`m = q_near*8 + s_near*4 + q_far*2 + s_far`, then `n = PERM[m]` with
`PERM = [0,1,2,3,8,9,10,11,4,5,6,7,12,13,14,15]` — a bit-swap, not a hash.
`n` is the **truth table** of a 2-input boolean function: bit `k = 2a+b` is
`f(a,b)`.  So **the word is its own boolean function**, selected by its own
header.

The whole CPU is 13 branchless instructions (`pext` on mask
`0x8008000000000880`, `shl 2`, `shrx` into `0xFEDC7654BA983210`, then
`a = bit51(A)`, `b = bit51(B)`, `shrx rax, rax, 2a+b`, `and 1`).  No opcode
switch, no table jump.

State is payload bit 0.  Payload bit 1 is a **guard** so that an all-zero
header is not Infinity.  Firing may **bswap** the header bits: `f(a,b)`
becomes `f(¬a,b)`, which is the same operation as negating input `a`; it
partitions the 16 functions into 4 diagonal (ignore `a`: FALSE, b, ¬b, TRUE)
and 6 mirror pairs.  Adding a signalling NaN quiets it (bit 51), so only 8 of
the 16 words survive an accidental `addsd` unchanged — the lattice is honest
about FP destroying its opcodes.

The bare-metal test page enumerates the 16 functions with their truth tables,
the bswap partner map, and the diagonal set, and reproduces the pext/bswap
decode in JS.

## 2. Our word, and the "51 bits" question

8 bytes *is* 64 bits.  An IEEE double spends 1 sign + 11 exponent + 52
mantissa = 64; "51" is the explicit mantissa field (52 with the implicit
lead).  There is no >8-byte value.

NaN16 does not use IEEE semantics.  Our word is:

| bits | field |
|---|---|
| 48..63 | far head: one of `7FF1 FFF1 7FF8 FFF8` (2 class bits + fixed pattern) |
| 16..47 | **32-bit payload** |
| 0..15 | near head: the same four patterns |

The class nibble is `near*4 + far`, i.e. **16 values — the same 4-bit opcode
space as the lattice's header**, and our predicate test is exactly the
lattice's evaluation:

```
n = (word >> 48) class * 4 + (word >> 0) class     ; the nibble
pred = (n >> flags) & 1                            ; flags = 2Z + L
```

`h_bool` computes all four truth-table terms with masks, and `h_bool`'s
`n` is a 4-bit boolean function of two bits.  In the native cores the test is
`lsr x, nibble, flags` + `and 1` — the same shape as the lattice's
`shrx rax, rax, 2a+b`.  The predicate constants
(`ALWAYS=15 NEVER=0 EQ=4 NE=3 LT=2 GE=5 GT=1 LE=6`) are truth tables of
`(Z,L)` — the same 16-function space, differently indexed.

So: **NaN16 already is a lattice machine at the instruction level.**  The
difference is where the function lives and how the core reaches it.

## 3. Differences that matter

| | lattice | NaN16 |
|---|---|---|
| carrier | IEEE double, opcode inside the mantissa | custom NaN, 16-bit heads |
| function bits | 4 header bits | class nibble (4 bits) |
| payload | ~48 bits, unguarded | 32 bits, guarded by the head pattern |
| opcode vs function | the header *is* the opcode | opcode is a separate payload byte; class nibble is the predicate |
| dispatch | 13 branchless instructions | class gate + 64-bit table index + indirect jump |
| per-word execution | one boolean function of two neighbours | one of 100+ ops on registers/memory |
| flip | bswap header bits = negate `a` | `BSWAPM` exists but is not an execution mode |

Two consequences:

1. We pay for the separate opcode byte: fetch → class → gate → table jump.
   The lattice pays for nothing: the word *is* the op.
2. Our payload is 32 bits where the double gives ~48–50.  Widening to 48 would
   require moving the 4 function bits into the payload (mantissa-style) and
   weakening the class gate — a full image/ABI break for 16 more bits.

## 4. Options

**A. Keep the layout, adopt the semantics (recommended).**
- Publish all 16 predicates as first-class, indexed exactly like the lattice
  (`n = 2a+b`), including the four diagonal ones; keep the existing mnemonics
  as aliases.
- Make predicate evaluation a single branchless `shrx`-equivalent in both
  native cores (the A64 core already does `lsr w13,w15,w22`; the i386 blob
  still has compare chains and must be rebuilt from source).
- Add `FLIP` (header bswap) as a first-class op, so the lattice's execution
  mode needs no host trick.
- Add one native **lattice step** op: `LSTEP d,a,b` = evaluate the word's own
  truth table on the low bits of two operands and write the result into the
  low payload bit.  That is the entire HTML loop in one instruction.
- Keep 16/32/16.  Capacity/parity work is untouched.

**B. Payload widening to 48 bits.**
Move the 4 function bits into the payload, keep only the exponent/sign as the
class gate, and use bit 0 as guard.  Gains ~16 bits of state per word; costs
a new word format, image version, and re-gating every native core and the
C oracle.  Only worth it if frontier tensor/KV packing needs >32 bits per
word, which the `(lo,hi)` ABI already covers.

**C. Opcode-in-header unification.**
Make the class nibble select *the instruction* as well as the predicate, so
the word needs no opcode byte.  This is the lattice's model taken to the ISA.
It eliminates the dispatch jump (one table lookup), but collapses our 100+
ops into 16 and destroys the operand fields.  Not viable for the OS.

## 5. Position

NaN16 is already the lattice's *machine*: a 64-bit word whose four header
bits are a boolean function of two bits, evaluated branchlessly.  What the
lattice has that we lack is not capacity but **the discipline of using it**:
every word self-describes its function, and the step is one instruction.

Recommended refactor: **A** — formalize the 16-function predicate table,
add `FLIP` and `LSTEP`, and make the native cores evaluate predicates with
the same 13-instruction shape as the HTML computer (no branches, no loads).
This keeps the 16/32/16 word (8 bytes, 32-bit payload, guarded heads),
preserves all frontier capacity and cross-arch parity, and gives NANIX a
bare-metal lattice path at native speed.

Open question for the owner: whether any frontier workload needs >32 payload
bits per word (option B).  If not, A is the whole answer.

## 6. Are our words IEEE NaNs? Yes — verified

Every one of the 16 class words is a genuine IEEE-754 double NaN.  With the
word laid out as `near_head | payload<<16 | far_head`:

```
class 0  7FF1_01100001_F17F  exp=7FF sign=0 quiet=0  isnan=true
class 8  7FF8_01100001_F17F  exp=7FF sign=0 quiet=1  isnan=true
class 4  FFF1_01100001_F17F  exp=7FF sign=1 quiet=0  isnan=true
class 12 FFF8_01100001_F17F  exp=7FF sign=1 quiet=1  isnan=true
```

The near head *is* the double header: its high nibble 7/F is bit 63 (sign)
and its low nibble 1/8 is bit 51 (quiet).  The exponent is always 0x7FF.  The
far head and payload live in mantissa bits 0..51, so the far face is
payload-space, not header-space.  Consequences:

- classes 0..7 (near head 7FF1/FFF1) are **signalling** NaNs; classes 8..15
  (7FF8/FFF8) are **quiet** NaNs.
- our own FADD/FSUB/FMUL/FDIV/FSQRT operate on the 32-bit *payload* as an
  f32 and quiet payload bit 22; they never touch the heads, so NaN16 words
  pass through our FP pipeline with their class intact.
- handing a word to a real double unit (`movsd`/`addsd`) can quiet bit 51 on
  signalling classes, turning class c into c+8.  Use quiet classes for any
  word that crosses a hardware FP boundary.

So no conversion layer is needed: our words are already IEEE NaNs.  What is
worth adding is a gate (`nan_ieee_gate`) that asserts (a) all 16 patterns are
NaNs, (b) our FP ops leave the heads untouched, and (c) a double arithmetic
op on a signalling class quiets exactly bit 51.  If a future interface ever
needs to hand a word to native double code, restrict it to classes 8..15.

## 7. What already exists in the ISA (option A, part 2)

- **`BOOL.n d,a,b` is `LSTEP`.**  `h_bool` evaluates the instruction's own
  4-bit class nibble as a truth table applied bitwise across all 32 bits of
  two operands.  The lattice evaluates one bit per cell; `BOOL` evaluates 32
  lanes at once with the same table.
- **`BSWAPM` is the endian flip.**  It byte-swaps the whole 64-bit word, so
  the two heads exchange places (near face becomes far face), which is the
  lattice's `f(a,b) -> f(not a,b)`.  Unlike the lattice's header-only flip it
  also reverses the payload bytes, so a header-only `FLIP` remains a small
  dedicated op if a workload needs it.
- Predicate evaluation is already the lattice's `shrx`: the A64 core does
  `lsr w13, w15, w22` and the C oracle selects the truth-table bit the same
  way.  The i386 blob still uses compare chains and has no source.

## 8. Data-word lattice ops (landed)

The lattice's two data-word operations cannot be expressed by guest code
alone, because a NaN16 word's class lives in the heads while guest registers
hold only the 32-bit payload.  They are now native ops in every core, with
the same contract:

- **`FLIP a,imm` — opcode 0x62, form `ai`.**  `addr = (r[a] + imm) & mask`.
  If both heads are legal NaN16 heads, swap the two face classes while
  keeping the 32-bit payload: new near class = old far class, new far class
  = old near class.  Heads are rewritten canonically.  If either head is
  illegal the word is left unchanged.  No register write, no flags.
  `class' = ((class & 3) << 2) | (class >> 2)` — the same rot2 as BSWAPM,
  but without touching payload bytes.
- **`LSTEP d,a,b` — opcode 0x63, form `dab`.**  `addr = r[a] & mask` (no
  immediate; b supplies the index in `imm[3:0]`).  Read the data word at
  `addr`; if both heads are legal, `n = (near_class << 2) | far_class`,
  `k = r[b] & 3`, and `r[d] = (n >> k) & 1`.  An illegal word yields 0.
  Flags are `Z = (result == 0)`, `L = 0` (same tail as BOOL).  This is the
  lattice step `f(a,b)` with the two input bits packed in the low two bits
  of `r[b]`.
- `BOOL.n d,a,b` remains the vectorised 32-lane form with `n` taken from the
  instruction word.

The i386 and x86-64 bodies, the A64 core, the portable C core, the
NaN-coded `n16i` interpreter, the NANDBG step core, the assembler table and
the disassembler all implement this contract.  `nan_lattice_gate` exercises
all 16 classes through both ops on the C core, and
`lattice_ops_test.nas` is the cross-architecture differential guest
(`nan_lattice_native_gate.sh` runs it on i386, x86-64 and A64, plus n16i).
