# Universality with the unified NaN0S image — attack plan

Status: planning document (no proof claims beyond what is already
kernel-checked; every "exists" below refers to lemmas cited in
`formal/utm/STEP_BRIDGE_STATUS.md`). Written 2026-12-15.

## 0. Target statement (what "done" means)

A *unified* image means: one fixed literal program (code block +
control/table data block + loader convention), parameterized only by
the initial tape-block contents (the encoded source) and by the
tape-block size `N`. Universality is therefore necessarily of the
form (a single finite image cannot have an unbounded tape):

```
forall rows c0 (halting source),
  exists N t,  -- tape size and halting time, both from the source
    nan16_vm_halted (vm_run t (literal_vm_of_image (image_of_source rows c0 N))
                          table_base tape_base)
```

together with the reflection direction (image halts ⇒ source halts),
and, at the x86_64 stage, the same statement with `vm_run` replaced
by execution of the assembled x86_64 binary built from the same
image. Output (the PASS/FAIL `puts` block) is a separate, weaker
claim and is not required for halting universality; it is already
closed concretely for the fixture.

## 1. Verified base (kernel-checked today)

The stack, bottom to top, with the 256-cell limitation marked `[256]`:

1. **Source level.** `left_infinite_eventually_halts rows c0` for
   well-formed wide rows. `lic_lifted_halting_equivalence` gives a
   window `K` and zipper `Config` run halting time with `t ≤ K`.
2. **Zipper machine.** `run`/`step` on `Config` (`MinskyTable`),
   faithfully mirroring the C++ `TuringMachine`.
3. **Address machine.** `address_step_indexed`, `config_bisim`,
   `zipper_address_step_bisim`, `every_zipper_run_has_address_refinement`.
   Fully unbounded (functional tape `Z -> nat`).
4. **Canonical VM.** `nan16_vm_of_addr`, `nstate_window_rep` (window
   `K`, unbounded in `K`), `nan16_addr_run_rep` (needs left slack
   `0 < a_head + K`).
5. **VM halting equivalence (done).**
   `nan16_run_halting_equivalence{,_canonical}`: source halts iff
   `exists K t vm, K ≥ t ∧ entry_ok ∧ window_rep K ∧ vm halts at t`.
   This is universality at the *canonical VM* level already.
6. **Literal executor.** One fixed literal program loaded in the
   4366-word image: code `0..98`, data `99..1575`, pad `1576..4095`,
   tape `4096..4351`, strings `4352..4365`
   (`tape_lo=4096, tape_hi=4352, str_lo=4352` in
   `MinskyNaN16LiteralMachine`). Concrete fixture closed end-to-end
   (setup, self-test, 73-cell loop, `cell_loop_all`,
   `fixture_lp_run_refines`, `literal_full_run_pass`).
7. **Literal↔native bridge.** `lp_nstate`, `nstate_window_rep_bounded`,
   `body_iters_run_bounded_rep`, `vm_of_lp_loop_init`,
   `vm_to_nstate_loop_init`, `bounded_window_halted_bridge`, all
   for windows `W ≤ 256` `[256]`.
8. **Embedded family conditional theorems** (for
   `lic_native_init rows c0 Kw`, embed at head 0):
   - `embed_both_vms_halted_of_head_bounds` — from actual
     head-position bounds `0 < head_of … ∧ head_of … + 1 < 256`;
   - `embed_both_vms_halted_of_numconds{,_uncond}` — from
     `m < Kw ∧ Kw + m + 1 < 256`;
   - `embed_both_vms_halted_of_lenbounds` — from zipper
     length/count conditions (corrected scaling
     `… ≤ 254 + len(left cfg)`);
   - existence forms of each (`…_lic_eventually_…`).
9. **Displacement theory.** `embed_head_displacement_formula`
   (exact, via `left_empty_count`), `embed_head_le_left_length`,
   `left_empty_count_le`, `address_run_head_{ge,le}`,
   `left_len_sub_count_bounds`, `left_length_run_bounds`,
   `head_of_bounds_to_Z`.
10. **Concrete witness.** always-right: minimal halting step 527 at
    `Kw=128`, discharged three ways (computed head bounds,
    `always_right_vm_halted_527_v2`, length/count path
    `always_right_both_vms_halted_lenbounds`).

## 2. Gap analysis — what is actually missing

### G1. The 256-cell tape block `[256]` (the hard wall)

`MemP_wf` fixes `mp_tape` length 256; `tape_hi − tape_lo = 256`;
`str_lo = tape_hi` (strings sit immediately after the tape).
`256` occurs ~240 times across the literal cone
(`MinskyNaN16LiteralLoopRep.v` alone: 98 lines), in four distinct
roles that must be separated:

- (a) **physical layout** constants (`tape_hi`, `str_lo`, image
  length 4366, `literal_image` in `LiteralImageData.v`);
- (b) **window proof bounds** (`head_of … + 1 < 256`, `head_ok`,
  ok_run bounds, `W ≤ 256` side conditions in `WindowTapeW`
  lemmas — proved for `W ≤ 256` only);
- (c) **address arithmetic** (`win_addr fixture_tape_base K z`,
  `tape_lo + …`, no-wrap facts);
- (d) **loader shape** (`lp_load_window`, `lp_load_tape`,
  `MemP_wf_lp_load_tape`, `reset_mem`).

Until (a)–(d) are parameterized by `N`, no source whose head
wander or window exceeds 256 cells can be loaded at all, however
good the proofs above it are.

### G2. Symbolic head bounds for the `lic_native_init` family

The three discharge paths (head / numeric / length-count) are all
*conditional* for a general source. Missing: a proof that the
conditions hold whenever the source halts *and the image is large
enough*. Concretely, with the displacement formula,
`head_of` bounds at every zipper step `i ≤ m` are equivalent to
`1 ≤ len_i − count_i + Kw − len_0 ≤ 254` (for window 256; `N−2` in
general), i.e. to a bound on the *actual wander* of the zipper run
of `lic_native_init rows c0 Kw`. Nothing yet relates that wander to
the source-level quantity `lic_head (left_infinite_run j rows c0)`.

Sub-gaps:

- **G2a. Clock-boundary simulation.** Is there an exact lemma
  `run (lic_forward_clock rows n lo c)
       (lic_q5_encode lo (lic_lift_cfg c) …)
   = lic_q5_encode lo (lic_lift_cfg (left_infinite_run n rows c)) …`
  under `lic_left_ok lo n c`? The clock lemmas in
  `MinskyLeftInfiniteClockRun` are used today only in
  halting-existence form. If the exact form is absent it must be
  proved (the per-step `lic_left_ok_left/right` lemmas exist).
- **G2b. Intermediate-step excursion.** Between clock boundaries
  the book machine (q5 dispatch) moves the head around its program
  area. The head bounds are needed at *every* zipper step, so we
  need: during one simulated source step, `head_of` stays within
  `±E` of its clock-boundary value, for an explicit constant `E`
  read off the `book_q5_raw` geometry (left part
  `rev(buf ++ [5] ++ state bits) ++ 6 :: … :: rev(ptape_prefix)`,
  right part `match_mark :: 4 :: book_raw_desc rows ++ 5 :: tail`).
  This is a geometry lemma about `run` on `lic_q5_encode` images,
  in the style of `MinskyLeftInfiniteBoundaryBook`.
- **G2c. Wander choice of `N`.** Given G2a+G2b, choose
  `N = Kw + (max lic_head excursion over the halting left-infinite
  run) + E + margin`. The excursion is finite because the source
  halts (finite run `left_infinite_run m`); taking `N` larger than
  `Kw + m + E` already suffices instead of computing the excursion
  — but then `N` grows with halting time, which is fine for the
  `exists N` target statement. The clean discharge is therefore:
  **for every `Kw, m` and every halting source with minimal time
  `m ≤ Kw`, the head bounds hold in a tape of size `N > Kw + m + E`**,
  i.e. the numeric path with `256` replaced by `N`. This unifies
  G1+G2: parameterize by `N` first, then the numeric/length-count
  discharges go through verbatim with `256 ↦ N`.

### G3. Image builder parameterization

`literal_image` is a literal 4366-word list with sha256 constants.
Needed: `literal_image_of (tape : list N)` (same code/data/pad/str,
tape = the `N` cells, strings shifted to `tape_lo + N`), with
`MemP` of the image = builder output, `mem_get` correctness for
all `< tape_lo + N + 14`, and the sha/gate story updated (the
`Coq 8.20 cone and certificates` and `Independent source and image
gates` jobs must accept a parameterized image; the concrete
4366-word image becomes the `N=256` instance, byte-identical).

### G4. x86_64 stage (deferred until G1–G3 land)

The literal executor is an abstract step machine over `MemP`.
The x86_64 binary must be shown to refine it step-for-step:
instruction semantics for the small subset the literal program
uses, flat-image loading at the fixed virtual addresses implicit
in the image, register/cell conventions already fixed by
`lp_reg`/`payload_word`, and halting observation. This is a
self-contained refinement proof and does not depend on `N`
except through the image builder (G3). It is also the largest
unknown-size item; budget it last and separately.

### G5. Soundness audit (reflection direction)

`nan16_run_halting_equivalence` already has the `←` direction at
VM level. The literal/x86 layers are bisimulation-shaped
(`Rlp`, `nstate_window_rep_bounded`), but each bridge must be
audited for hidden window/slack hypotheses that become
`N`-conditions after G1 (e.g. `nan16_addr_run_rep` slack,
`entry_ok` bounds, `WindowTapeW` `W ≤ 256`).

## 3. Parallel tracks

Tracks A–D are independent until integration; E is the assembly.

### Track A — Parameterize the literal image by tape size `N` (unblocks everything)

Files: `MinskyNaN16LiteralMachine.v`, `MinskyNaN16LiteralImage.v`,
`LiteralImageData.v`, `MinskyNaN16LiteralLoader.v`,
`MinskyNaN16LiteralTapeFrame.v`, `MinskyNaN16LiteralTapeWindow.v`,
then the `256` occurrences in the loop cone.

1. Add `tapeN` parameter: `tape_hi_of N := tape_lo + N`,
   `str_lo_of N := tape_hi_of N`, `image_len_of N := tape_hi_of N + 14`.
   Keep the current constants as the `N=256` instances
   (`tape_hi = tape_hi_of 256` by `reflexivity`/`vm_compute`).
2. `MemP_wf` → `MemP_wfN N`: `length mp_tape = N`, other blocks
   unchanged. Prove `MemP_wfN 256 ↔ MemP_wf` (compat) so the
   existing cone keeps compiling during the migration.
3. `WindowTapeW` lemmas: drop `W ≤ 256` to `W ≤ N` with the
   `MemP_wfN N` hypothesis; the existing `W ≤ 256` versions become
   corollaries. Audit each of the 15 `256`s in TapeFrame: layout
   vs bound.
4. Loader: `lp_load_windowN (N) (c) (K)`, requires `K ≤ N`;
   `Rlp_lp_load_window` analog; `bounded_window_halted_bridge`
   re-proved with `N` in place of the literal 256 in its
   conclusions (the 381/390-step corollaries stay as `N=256`
   instances).
5. Head-bound constants: replace `256` by `N` in `head_ok`,
   ok_run bounds, `embed_*_of_head_bounds` hypotheses
   (`head_of + 1 < N`). The numeric path becomes
   `m < Kw ∧ Kw + m + 1 < N`; length/count path becomes
   `… ≤ N − 2 + len(left cfg)`.
6. Image builder (with Track C): `image_of_tape tape` +
   `mem_get_image_of_tape` for `a < image_len_of (length tape)`;
   check `image_of_tape (nth 4096 literal_image …) = literal_image`
   for `N=256` so gates/sha constants stay valid.

Exit criteria: full cone green with `N` a variable in
LoopRep/Loader/TapeFrame; `grep 256` in those files only inside
`N=256` instances and compat lemmas; always-right certificates
unchanged.

**Findings so far (2026-12-16):**

- Landed: `tape_hi_of`/`str_lo_of`/`image_len_of` with `N=256`
  compatibility, and `MemP_wfN` with `MemP_wfN_256 <-> MemP_wf`
  (`MinskyNaN16LiteralMachine`, `MinskyNaN16LiteralMemory`).
- Deeper than expected: `mem_get`/`mem_set` themselves hard-code the
  layout. `mem_set` selects the tape branch by `a <? tape_hi` and the
  string block is the fallthrough branch indexed by
  `a - str_lo`; for `N > 256` a tape address would fall through into
  the string block. So `N`-parameterization must reach the executor
  semantics (`mem_get`, `mem_set`) and every lemma stated over them,
  not only the loader. This makes Track A a semantics-wide migration:
  do it as `mem_getN`/`mem_setN` with `mem_getN 256 = mem_get`
  compatibility lemmas, migrate the literal cone bottom-up, and keep
  the concrete certificates instantiated at `N = 256`.
- Confirmed at the loop-cone level: `body_mem0` (and the rest of the
  literal body) is defined over the concrete `mem_set`, so
  `body_mem0_windowW`-style lemmas cannot be generalized to
  `W > 256` until the body definitions themselves are
  `N`-parameterized (`body_mem0N tn` etc.). Do that before migrating
  the bounded representation in `MinskyNaN16LiteralLoopRep.v`.
- Scoped the executor: `lp_step` reads the instruction with
  `mem_get` at the pc (always below the tape block) and `lp_exec` has
  exactly two memory-touching sites (the load and store instruction
  branches). So the executor parameterization is `lp_execN tn` with
  `mem_getN`/`mem_setN` at those two sites; the size of the job is
  the lemma layer over `lp_exec`/`lp_run` (`MinskyNaN16LiteralValue`,
  `MinskyNaN16LiteralStepBridge`, the body/loop safety files), not
  the executor itself.
- Memory interface N-complete: `mem_getN_mem_setN_{eq,neq}`,
  `mem_getN_mem_setN_neq_all`, `mem_getN_high`,
  `mem_getN_below` (`MinskyNaN16LiteralMemory.v`) and the
  `body_mem0` N read/payload lemmas
  (`MinskyNaN16LiteralTapeWindow.v`). The next layer is the
  invariant set (`CodeOKmN`, `TableRowInvN`, `StepInvN`,
  `ScanGInvN`, ...) and then the scan/action macro tower over it;
  every macro proof must be replayed at `N` because the tape branch
  and the string offsets change with `tn`.
- Executor N layer landed: `lp_execN`/`lp_stepN`/`lp_runN` with the
  register and memory projections (`MinskyNaN16LiteralExecN.v`), and
  `StepInvN` with the full `SP1N`..`SP11N` prelude tower plus
  `step_prelude_runN` (`MinskyNaN16LiteralStepPreludeN.v`). The `N`
  mirror files are appended to `_CoqProject` and import the concrete
  cone, so each migration step stays additive; both files are green.

Risk: blast radius. Mitigation: compat-lemma strategy (keep old
names as specialized corollaries), module-by-module migration in
dependency order (Machine → TapeFrame/TapeWindow → Loader →
LoopFrame/LoopIter → LoopRep), debug lane per module.

### Track B — Symbolic head bounds via lic_head wander (the mathematical core)

Files: `MinskyLeftInfiniteClockRun.v`, `MinskyLeftInfiniteEncode.v`,
`MinskyBookRawBuffer.v` (geometry), `MinskyNaN16LiteralLoopRep.v`.

1. **B1 clock-boundary equality** (G2a): prove or extract
   `run_clock_encode` as above, under `lic_left_ok`.
2. **B2 excursion bound** (G2b): for `0 ≤ j ≤ clock 1 step`,
   `len(left(run j (lic_q5_encode …))) − count_j` stays within
   `E` of its initial value; `E` explicit from the q5 geometry.
   Approach: unfold one book cycle (`MinskyBookCycle` lemmas),
   bound head movement per literal step by the maximum
   `|e_move|` path... the book machine is itself a zipper
   machine, so `address_run_head_{ge,le}` gives `±j` for free;
   the real content is that `j` (steps per source step) is
   bounded by a constant `E` — i.e. bound
   `lic_forward_clock rows 1 lo c ≤ E` when the lookup hits, plus
   the miss/halt cases. If the clock can be unbounded in `rows`,
   split into hit/miss cases as in `MinskyLeftInfiniteClockRun`.
3. **B3 wander transfer**: for the halting source, at every
   zipper step `i ≤ m` (with `N` chosen per G2c),
   `1 ≤ head_of … ≤ N−2`, by combining B1 (boundary values
   `= lic_head(left_infinite_run ·) − lo − 2 + const`),
   B2 (interior), and `|lic_head_j − lic_head_0| ≤ j ≤ m < N`.
   Output form: discharge of the `embed_both_vms_halted_of_head_bounds`
   hypothesis with `256 ↦ N`, i.e.
   `lic_native_init_head_bounds_of_wander`.
4. **B4 assemble**: `embed_both_vms_halted_of_wander` +
   existence form, mirroring the numconds/lenbounds theorems.

Exit criteria: for every halting source, `exists N`, head bounds
hold in the `N`-image (statement-level, no computation).

Risk: B2 may be the single hardest lemma in the project to date.
Fallback if B2 resists: prove head bounds only at clock
boundaries and strengthen the native-rep bridge to need bounds
only there (changes Track A bridge hypotheses — more invasive).

**Findings so far (2026-12-16):**

- Closed: the exact clock-boundary equality
  (`lic_forward_clock_encode_run_running`), the encoding left-length
  formula (`lic_q5_encode_left_length_Z`), and the full per-step
  excursion constant `E` (`lic_q5_{right,left}_hit_cost_le`,
  `book_steady_locate_q12_clock_gen_le`).
- `ok_run (m-1)` checks head bounds at address steps `1..m-1`; the
  new-head check after a left move at `i = m-1` needs
  `head_i + Kw >= 2`, so the minimal witness (`m <= Kw`) is one short
  of the strict condition `m < Kw`. Closing it needs either a
  strict-window witness or the `E`-based wander bound
  `i <= clock <= m*E` (which would also let `N = 2*m*E + 2`).
- Probed the strict-window witness: dead end as-is. The halting
  equivalence only produces `K >= t`, not `K > t`, and changing `Kw`
  changes the encoded configuration, so a strict witness cannot be
  obtained without window-agreement machinery. The lower-bound
  strictness issue therefore remains tied to the `E`-based wander
  bound: prove `clock_total(m) <= m * E` (summing the closed per-step
  hit-cost bounds), then `head_i >= head_0 - m*E` and the `N` choice
  `N = 2*m*E + 2` discharges the head bounds.

### Track C — Unified image builder and gates

Files: `LiteralImageData.v` (generated data), `MinskyNaN16LiteralImage.v`,
workflow `nan0s-formal-utm.yml` (image gates), any image
generation scripts outside `formal/` that the gates invoke.

1. Parameterized builder per A6; regenerate `LiteralImageData`
   with `N=256` instance byte-identical (sha constants unchanged).
2. Gate story: image gates recompute sha over builder output for
   the concrete instance; add a gate case for a second size
   (e.g. `N=512` synthetic tape) to prevent regression to 256.
3. Loader convention document: which cells hold the encoded
   source (`lp_load_window` window at `tape_lo`), entry state
   (`lp_load_window` pc/regs), halt observation cell.

Exit criteria: gates green for `N=256` and one larger `N`;
builder lemma in cone.

### Track D — x86_64 refinement (deferred, self-contained)

No formal files exist yet; start only after A+C merge.

1. Instruction semantics for the literal program's subset
   (loads/stores of words, arithmetic on `N` cells,
   branches, the `puts` syscall block) over a flat memory model
   whose initial memory is `image_of_tape`.
2. Step refinement: each literal step is simulated by a fixed
   x86 instruction block; prove by induction on literal steps
   (same shape as `body_iters_run_bounded_rep`).
3. Halting: literal halted flag ⇔ x86 halt/exit state; then the
   final theorem replays Track E with `x86_run` in place of
   `vm_run`.
4. Byte-level gate: assembled binary bytes = image words
   (endianness/packing of `N` cells fixed here for the first
   time — decide packing in this track, feed back into C).

Exit criteria: `x86_run_halting_equivalence` mirroring
`nan16_run_halting_equivalence_canonical`.

Risk: largest unknown. Mitigation: keep the literal program
instruction subset frozen (Track A must not add new literal
instructions); prove D against the `N=256` image semantics first
with `N` abstract only in image layout lemmas.

### Track E — Final assembly and soundness audit

1. Parameterize (on paper, then in Coq) the target theorem:

```coq
Theorem nan0s_unified_image_universality :
  forall p rows c0,
    Forall (wide_row_wellformed p) rows -> rows <> [] ->
    Datatypes.length (lic_state c0) = p -> left_infinite_ok c0 ->
    (left_infinite_eventually_halts rows c0 <->
     exists N t,
       (N = 256 \/ True) (* size is existentially quantified *) /\
       nan16_vm_halted
         (vm_run t (literal_vm (image_of_tape (tape_cells_of rows c0 N)))
                   fixture_table fixture_tape_base)).
```

   (`tape_cells_of` = the `lic_native_init` tape cells;
   exact predicate to be fixed once A3 lands.)
2. Audit every bridge for `N`-hypotheses (G5); each becomes an
   arithmetic side goal discharged by the `N` choice from B3.
3. `Print Assumptions` clean on the final theorem; full cone +
   `coqchk` + gates.

## 4. Sequencing

| Milestone | Content | Depends on | Exit check |
|---|---|---|---|
| M0 | This plan; freeze literal instruction subset | — | doc merged |
| M1 | Track A steps 1–3 (layout params, `MemP_wfN`, WindowTapeW) | M0 | cone green, compat lemmas |
| M2 | Track A steps 4–6 + Track C builder/gates | M1 | cone + gates green at `N=256` and `N=512` |
| M3 | Track B1+B2 (clock equality, excursion) | — (parallel with M1/M2) | lemmas in cone |
| M4 | Track B3+B4 + Track E assembly at literal level | M2, M3 | `nan0s_unified_image_universality` (literal/VM form) |
| M5 | Track D (x86_64) | M2 (image builder), frozen subset | x86 equivalence |

## 5. First tickets (in order)

1. (A1) `tape_hi_of`/`str_lo_of`/`image_len_of` + `N=256` compat
   by computation. Small, de-risks the refactor shape.
2. (A2) `MemP_wfN` + iff with `MemP_wf`. Small–medium.
3. (B1) Locate or prove `run_clock_encode` exact form; if it
   already exists under another name, just record it in
   `STEP_BRIDGE_STATUS.md`.
4. (B2-probe) Bound `lic_forward_clock rows 1 lo c` on hit/miss;
   this decides whether B2 is a constant bound or needs the
   boundary-only fallback. Probe before committing to B2's shape.
5. (A3) One `WindowTapeW` lemma generalized as a pilot; measure
   proof churn before mass migration.

## 6. Decisions to lock before M4

- **D1.** Is `N` allowed to depend on the halting time `m`
  (recommended: yes; `N = Kw + m + E + 2`)? This is the only form
  compatible with a finite image.
- **D2.** Halting observation at each layer (VM halt flag cell /
  literal `lp_halted` / x86 exit) — fix one observable and prove
  the chain of equivalences once, in E.
- **D3.** Cell packing in the byte image (Track D4) feeds back
  into C's builder: decide packing when D starts, not before.
- **D4.** If B2 fails: boundary-only head bounds (fallback in
  Track B risks) vs. per-source computation (does not scale to
  the `forall source` statement). Decide at M3 exit review.
