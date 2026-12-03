# NaNLMind Minsky chart refinement: exact scope

This directory separates three different verification claims.  A successful
GitHub Actions run does not make them interchangeable.

1. **Certified fixed binary UTM:** `UTMEquivalence.v` exposes the existing
   fixed-machine halting equivalence from the pinned Coq Undecidability
   Library. This is a theorem about that library's fixed UTM, not automatically
   about the concrete 23-state/8-symbol machine below.
2. **Concrete Minsky table:** `MinskyTableData.v` matches all 184 entries in
   `tests/minsky_table.inc`, checked by `check_minsky_table.py`.
   `MinskyTable.v` proves completeness, guards against out-of-domain
   index aliasing, proves indexed/linear-scan lookup equivalence **for all
   states and symbols**, and lifts this to every fuel-bounded formal run.
   Halting transitions first write/move/update the state, then set the halted
   flag. The published 100-step trace is checked by the Coq kernel.
3. **Executable C++ conformance:** `tests/test_minsky_chart_refinement.cpp`
   runs all 184 state-symbol entries through the chart-backed
   `UniversalTuringMachine` and the direct `TuringMachine`, comparing
   write/move/state/halt effects and subsequent short runs. It also checks
   invalid states/symbols, negative tape positions and repeated halting.
   The existing 100-step native trace gate provides another concrete check.
4. **Signed-address Coq semantics:** `MinskyAddressRefinement.v` models a
   symbolic tape as `Z -> nat`, a signed head coordinate and an observable
   halted flag. It proves that indexed and scanning transition lookup yield
   identical states for every fuel-bounded address-space execution, including
   final writes on halting transitions, and independently checks the published
   100-step tape in this representation. Its `tape_bisim` representation
   invariant relates **every** cell of a zipper tape to a signed address,
   not just cells visited by a short trace. `zipper_address_step_bisim` and
   `zipper_address_run_bisim` are the corresponding one-step and arbitrary
   finite-execution proof obligations; `embed_config` constructs the
   corresponding address representation for any zipper and signed head.
   `address_run_cpp_counted` additionally models C++ `run(max_steps)`'s
   return convention: a final halting transition is executed but is not
   counted, and `address_cpp_counted_final_agree` proves that the final
   machine configuration is unchanged by this counting convention.
5. **Six-byte description refinement:** `MinskyChartEncoding.v` models
   the actual C++ description encoding (count at byte 0, transition records
   beginning at byte 2, six byte values per record, movement stored as
   `move+1`). A separate Coq kernel certificate compares every decoded
   transition against the canonical table. It lifts lookup agreement to
   single address-space steps, arbitrary finite runs, and the zipper-tape
   simulation. A general row encoder/decoder roundtrip theorem also covers
   all representable movement directions.

   **Historical address-space precondition:** the former C++ runtime used the
   same `TuringTape` instance for description and working tape, offset by
   1,048,576 cells. A working head in
   `[-1048576, -1047470)` aliases the 1,106-byte description region.
   `working_address_hits_description_iff` proves that interval exactly.
   Consequently, this earlier flat byte-layout theorem alone was **not a
   proof of unrestricted runtime equivalence**.
   **Native correction (commit `c5b13eb`):** the executable runtime now uses
   independent `description_` and working `TuringTape` stores, so the old
   alias interval is removed.  Signed head addition is checked and fails
   closed on `int64_t` overflow.  `MinskyNativePages.v` adds a value-level
   model with separate immutable description and mutable work stores,
   signed 4096-cell page/slot indexing and matching overflow ordering.
   Under an explicit signed-64-bit fuel margin, its page-run refinement
   relates the full symbolic working tape to the existing address model.
   This is not a proof of C++ allocation, object ownership or compilation.
6. **Sequential C++ chart scan:** `MinskyChartScan.v` decodes each six-byte
   block in order and checks the first matching transition, modeling the
   actual linear search rather than only direct row indexing. Its generic
   refinement theorem permits repeated state/symbol keys (first match wins)
   for any finite input list with encodable movement directions. Applied to
   all 184 Minsky rows, it lifts byte-list scan equivalence to individual
   steps, every fuel-bounded run, and zipper/address bisimulation. Both Coq
   workflows compile it and independently run `coqchk` on the certificate.
   This scan proof concerns the flattened byte list; the new page model
   separately treats functional page indexing and bounded head arithmetic.
7. **NaN16 literal full-fixture run (ISA-OBL-3d), cached split:** the
   21,025-instruction literal program's full run was originally a single
   monolithic `vm_compute` proof in `MinskyNaN16LiteralRun.v` (still
   tracked, advisory). The split proves the same final postconditions in
   two halves that each stay inside a hosted runner's memory:
   - `MinskyNaN16LiteralMachine.v` holds the literal `LPState` machine
     (five-block memory, 32-bit masked word arithmetic, `lp_exec`/
     `lp_step`/`lp_run`) as **definitions only**; no proof in it reduces
     a concrete run.
   - `MinskyNaN16LiteralPrefix.v` caches the already-certified
     20,247-instruction prefix as a transparent `vm_compute` value
     (`literal_run100_valu`) and re-derives the published run100 trace
     agreement from that cache.
   - `MinskyNaN16LiteralTail01.v` ... `MinskyNaN16LiteralTail11.v`
     execute the remaining 778 instructions over the cached prefix
     state in eleven checked chunks (100 steps for the first five, 50
     for the next five, 28 for the last), each caching its result;
   - `MinskyNaN16LiteralTail.v` composes the eleven chunk equalities
     and proves the full-run postconditions:
     halted, `pc = 28`, payload words `2/166/0` at the action cells,
     output `"MTH MINSKY NATIVE PASS"`, register 1 = 4357, and the code
     image preserved (`code_preserved_bool`). This is the split
     equivalent of the monolithic `literal_final` claims; fuel
     composition (`20247 + 778 = 21025`) matches `lp_run_add`.
   The CI split step (`nan16-full-tests.yml`, "Compile the literal
   prefix/tail split") is **required**: a failure there means the split
   proof is wrong, not that resources ran out. The monolithic
   `MinskyNaN16LiteralRun` leaf now imports the split and composes
   `literal_tail_compose` with `literal_tail_pass`; it no longer reduces
   the 21,025-instruction run in one VM call, and it compiles in the
   same CI job.
8. **Literal executor static memory bridge:** `MinskyNaN16LiteralBridge.v`
   proves that the literal executor's actual reset memory, read through
   `mem_get`, realizes the Coq VM's 184x8 table for every K-window and
   source configuration (`literal_table_matches_nan16_addr_mem`), and
   that the tape-base and control cells agree. This is the
   input-independent half of the literal-image -> Coq-VM bridge.
   `MinskyNaN16LiteralStepBridge.v` now supplies the general executor
   simulation: all fifteen opcode one-step refinements, the
   `LPInstrSide` dispatcher, and the inductive `lp_run_refines` theorem
   under the LP-only certificate `lp_run_safe`.  `lp_run_check` is a
   computable, per-opcode reflected checker; it certifies the full
   21,025-step fixture (`fixture_run_check_true`), yielding
   `fixture_lp_run_refines`.  `MinskyNaN16LiteralCapstone.v` packages
   that relation with the published final literal state in
   `fixture_bridge_and_final`.  The native `r15` / `vm_link` calling
   convention is reconciled on CALL and on `LD 15`.
   `MinskyNaN16LiteralLoader.v` starts the universality lift: it loads
   an arbitrary 256-cell source window, proves the loaded memory and
   `Rlp` invariants, and derives `bounded_window_bridge` conditionally
   on the loader's safety certificate.  `MinskyNaN16LiteralValue.v`
   carries the named-state value analysis through two complete scan
   iterations and proves `lp_run_safe_thirty_nine`, i.e. the first 39
   fixture instructions for every loaded window, returning to `pc = 47`
   with scan index `r8 = 2`.  The halt/head/tape-base values, the
   state-cell value, both scan-row comparisons, their taken branches and
   the index-increment returns are closed under the global context.  The
   generic skip-phase layer proves that every row `0..39` has state
   field below 5, so the `pc = 52` state-field comparison is uniformly
   `LT` for those rows.  The parameterized loop head `Scan c K j r7 r9`
   and the symbolic `N` arithmetic for the nine-instruction block are
   now proved, together with the nine-step run equality `Scan_run_nine`
   and safety certificate `Scan_run_safe_nine` for every `j < 40`.  The
   post-state identity `Scan9 = Scan (j+1) ...` is proved, and the
   separate module `MinskyNaN16LiteralScan.v` proves the generic
   skip-phase safety induction `scan_iter_safe`.  The concrete run
   equality `lp_run 39 = S39`, the frontier identity `S39 = Scan 2 ...`,
   and the composition `lp_run_safe_39_plus_scan` are proved; the
   resulting `bounded_window_bridge_381` gives the `Rlp` relation
   between the literal executor and the Coq VM for the first 381
   instructions of every loaded window.  The existential witnesses
   `scan_iter_run_exists` and `lp_run_381_exists` identify the 381-step
   frontier as a loop head at row 40.  The state-5 rows 40..47, the
   state-field equality branch, and the symbol-field load/comparison are
   certified through `Scan_match_nine_safe` and
   `bounded_window_bridge_390`.  The transition jump at pc 56 is decided
   (`Sym3_pc_eq` for a matching row and `Sym3_pc_neq` for the next
   transition).  The non-equality return path is certified by
   `Ret2_eq_Scan`, `Sym2_run_3_neq`, and `Sym2_safe_3_neq`, completing
   the 12-step cycle for a non-matching state-5 row.  The matching
   branch, `Scan_match_run_nine`, `Scan_match_run_ten_eq`, and the
   `Scan_state5_cycle_run/safe` tools are also proved.  The eight state-5 search cases are proved concretely
   (`scan_search_0 .. scan_search_7`), avoiding the symbolic-fuel
   `lp_run_safe` append that stalls kernel conversion.  The action
   prelude, both move branches, the common head/state/halt writeback,
   the RET to pc 32, and the composed 9/11-step run and safety
   certificates are now proved (`Act1 .. Act6`, `ActL_run/safe`,
   `ActR_run/safe`, `WB_run/safe`, `ActL_full_run/safe`,
   `ActR_full_run/safe`).  The eight search cases now have a generic
   run companion (`scan_skip_run_exists`,
   `scan_state5_search_run_exists`), the loader run
   `loader_search_run_exists`, and the composed first-iteration bridge
   `bounded_window_bridge_action_left/right`, all the way through the
   RET for every loaded window and every `s < 8`.  The generic 184-row
   field layer (`fixture_table_state/symbol/write/move/next/halt_field`,
   `scan_table_word_field`) is now proved, so the table key of every
   row is available for the full-table scan.  The generalized scan head
   `ScanSt c K st s j r7 r9` and its projection layer
   (`ScanSt_pc/halted/length/mem/k/decode`,
   `ScanSt_regN1/4/7/8/9`, `ScanSt_regN_of_s30`) make the state and
   input symbol explicit.  The remaining outer-loop work is to prove
   the generalized nine-step block and the
   `9*(8*st) + 12*s + 10` search run for every `st < 23`, `s < 8`,
   prove the run100 loop, and generalize the action certificates from
   rows 40..47 to all 184 rows.  The full
   loader/assembler semantics and the finite-memory/unbounded-tape
   bridge (safety for every window, and windows longer than 256 cells)
   remain open.

The Coq theorems are formal results about the Coq models. The general
zipper-to-signed-address simulation bridges these two formal representations,
not the concrete chart allocator. The C++ test is an
executable differential test, **not** a formal verification of the compiled
C++ runtime. In particular, chart-page layout, 64-bit integer overflow,
serialization, and compiler behavior are outside these Coq proofs.

The exhaustive native conformance test includes zero-fuel execution, a
nonhalting one-step run, and a halting run with a zero returned count; a
`run()` return value is not an unqualified count of transitions executed.

## Remaining research obligations

- Bridge the functional 4096-cell page model in `MinskyNativePages.v` to
  actual native `Universe` allocations, register metadata, object lifetimes,
  integer conversions and memory-failure semantics. The mathematical
  page/slot decomposition does not verify the C++ allocator.
- A semantics-preserving connection between the concrete Minsky 23x8 table
  and the certified fixed UTM's simulation chain (or a separate certified
  universality proof for the concrete table). Their universality cannot be
  inferred from matching a finite trace.
- A sufficiently formal C++/machine-code refinement framework if the claim
  is to cover the compiled native executable, rather than its modeled
  transition logic plus exhaustive regression tests.

## Reproduction

```
make minsky-bridge-check minsky-trace-check
make mechanized-utm
# or trigger .github/workflows/mechanized-utm.yml remotely
```

The Coq job also runs `coqchk` and emits `Print Assumptions` for the
key Minsky correspondence theorems. Its source and compiled artifacts are
uploaded by the workflow. No theorem is claimed until CI has actually passed.
