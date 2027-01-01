# Literal executor -> Coq VM step bridge

Verified one-step refinements in `MinskyNaN16LiteralStepBridge.v`:

| Opcode | Theorem | Main CI |
| --- | --- | --- |
| MOVI | `lp_exec_MOVI_refines` | PASS |
| LD | `lp_exec_LD_refines` (including `d = 15`) | PASS |
| ST | `lp_exec_ST_refines` (requires `MemP_wf` and address `< 4366`) | PASS |
| HALT | `lp_exec_HALT_refines` | PASS |
| PUTC | `lp_exec_PUTC_refines` | PASS |
| RET | `lp_exec_RET_refines` | PASS |
| CALL | `lp_exec_CALL_refines` | PASS |
| CMP | `lp_exec_CMP_refines` | PASS |
| JMP | `lp_exec_JMP_refines` (requires `k <> 3`) | PASS |
| RETP | `lp_exec_RETP_refines` (requires `k <> 3`) | PASS |
| SHR | `lp_exec_SHR_refines` | PASS |
| ADD | `lp_exec_ADD_refines` (no-carry) | PASS |
| SUB | `lp_exec_SUB_refines` (no-borrow) | PASS |
| SHL | `lp_exec_SHL_refines` (no-overflow) | PASS |
| BOOL.8/255 | `lp_exec_BOOL8_255_refines` | PASS |

All one-step theorems preserve the full `Rlp` relation, including the
opaque memory view, register bounds, flags, halt state and the link
register.  The ST case additionally uses the block invariant
`MemP_wf` and the fixture address bound to project the total memory
update through `mem_get_mem_set_eq` / `mem_get_mem_set_neq_all`.

## Link reconciliation

The native calling convention keeps the return address in `r15`.  The
extended Coq model in `MinskyNaN16LiteralExec.v` now mirrors that:

- `pCALL` writes both `vm_link` and `vm_reg 15`;
- `pLD` with `d = 15` restores both.

This is the D-16 reconciliation needed by the fixture's
save/restore sequences.  The universality development continues to use
`exec_instr` and is unchanged.  The earlier `d <> 15` restriction on
LD and the explicit CALL link precondition are gone.

## Dispatcher

`LPInstrSide` collects the opcode-specific side conditions, and

    lp_exec_instr_refines :
      Rlp L vm ->
      length (lp_reg L) = 16 ->
      MemP_wf (lp_mem L) ->
      LPInstrSide L vm ins ->
      decode_word_p (lp_mem_at L (lp_pc L)) = Some ins ->
      nth_error prog (vm_pc vm) = Some ins ->
      Rlp (lp_exec L ins) (exec_instr_p prog vm)

selects the matching row of the one-step table.  `lp_exec_reg_length`
and `lp_exec_mem_wf` show that the two run invariants survive every
instruction.

## Inductive run

`lp_run_safe` is the step-indexed safety certificate; `vm_run_p` is the
matching Coq-VM runner.  The run theorem

    lp_run_refines :
      Rlp L vm ->
      length (lp_reg L) = 16 ->
      MemP_wf (lp_mem L) ->
      lp_run_safe fuel L prog ->
      Rlp (lp_run fuel L) (vm_run_p fuel prog vm) /\
      length (lp_reg (lp_run fuel L)) = 16 /\
      MemP_wf (lp_mem (lp_run fuel L))

is proved by induction on the fuel, so the literal executor and the VM
halt and step in lockstep.  The safety certificate is LP-only: it never
steps the VM, which keeps the concrete fixture check within the
reducer's reach.

## Concrete fixture certificate

`lp_run_check` is a computable checker over the LP machine only.  It
reads `mem_get (lp_mem L)` (not the opaque `lp_mem_at`), checks the
decoded instruction against `fixture_prog_full`, and tests the opcode
side conditions.  The 32-bit bounds are checked at the stricter 16-bit
bound and lifted once via `le_2_16_2_32`; the fixture fits.

    Lemma fixture_run_check_true :
      lp_run_check 21025 lp_reset fixture_prog_full = true.

    Theorem fixture_lp_run_refines :
      Rlp (lp_run 21025 lp_reset)
          (vm_run_p 21025 fixture_prog_full (vm_of_lp lp_reset)) /      length (lp_reg (lp_run 21025 lp_reset)) = 16 /      MemP_wf (lp_mem (lp_run 21025 lp_reset)).

Both are checked by the Coq 8.20 cone; the 21,025-step checker runs in
about a minute.  `MinskyNaN16LiteralCapstone.v` packages the relation
with the published final state:

    Theorem fixture_bridge_and_final :
      Rlp (lp_run 21025 lp_reset)
          (vm_run_p 21025 fixture_prog_full (vm_of_lp lp_reset)) /\
      lp_halted literal_final = true /\
      lp_pc literal_final = 28 /\
      payload_word (mem_get (lp_mem literal_final) action_state_addr) = 2 /\
      ... /\
      lget_reg (lp_reg literal_final) 1 = 4357.

The literal half is stated on `literal_final` so the kernel never
converts through the 21,025-step VM term.

## Bounded-window universality start

`MinskyNaN16LiteralLoader.v` loads an arbitrary 256-cell source window
into the tape block of the literal memory:

    lp_load_window c K

It proves `MemP_wf`, `Rlp`, the tape-cell projection
`payload_word (mem_get ...) = win_mem ...`, and

    bounded_window_bridge :
      lp_run_safe fuel (lp_load_window c K) fixture_prog_full ->
      Rlp (lp_run fuel (lp_load_window c K))
          (vm_run_p fuel fixture_prog_full (vm_of_lp (lp_load_window c K))) /\
      length (lp_reg ...) = 16 /\
      MemP_wf (lp_mem ...).

The remaining finite-memory/unbounded-tape obligation is to prove
`lp_run_safe` for the loaded windows and to handle source windows
longer than the literal 256-cell tape.

## Interpreter entry certificate

`MinskyNaN16LiteralStaticSafety.v` now certifies the first thirteen
fixture instructions for every loaded window:

    lp_run_safe_thirteen :
      forall c K, lp_run_safe 13 (lp_load_window c K) fixture_prog_full.

The certified sequence reaches the first conditional jump:

    MOVI 13 1; MOVI 1 5; ST 100; MOVI 1 166; ST 101; ST 102;
    CALL 29; ST 15 0 103; MOVI 11 100; CALL 36;
    LD 1 0 102; CMP 1 0; JMP pNE 78.

The general flag lemma

    cmp_k_neq3 :
      forall a b, pack_k (N.eqb a b) (N.ltb a b) <> 3

discharges the `k <> 3` side condition for CMP-produced jumps.

`MinskyNaN16LiteralValue.v` carries the manual value analysis with
named prefix states `S0 .. S39`:

    halt_payload_after_ten :
      word_payload (mem_get (lp_mem (S10 c K)) 102) = 0.

    S11_regN1 / S11_regN0 / S12_k / S12_pc / S13_pc :
      r1 = 0, k = 2, pc = 39.

    S15_regN2 = 166      (head cell 101)
    S16_regN3 = 4096     (tape-base cell 99)
    S22_k = 1, pc_S23 = 49
    S23_regN8 = 0
    S24_regN7 = 0, S24_regN5 = 104
    S26_regN1 = 5, S26_regN9 = 0
    S27_k = 1, pc_S28 = 79
    S28_regN13 = 1, S28_regN6 = 184, S28_regN5 = 104
    S29_k = 0, pc_S30 = 47
    S30_regN6 = 184, S30_regN5 = 104
    S31_k = 1, pc_S32 = 49
    S33_regN7 = 8, S34_regN7 = 112
    S35_regN9 = 0
    S36_k = 1, pc_S37 = 79
    S38_regN8 = 2, S38_k = 0, pc_S39 = 47

and extends the LP-only entry certificate in append chunks:

    lp_run_safe_fourteen :
      forall c K, lp_run_safe 14 (lp_load_window c K) fixture_prog_full.

    lp_run_safe_eighteen :
      forall c K, lp_run_safe 18 (lp_load_window c K) fixture_prog_full.

    lp_run_safe_twenty_six :
      forall c K, lp_run_safe 26 (lp_load_window c K) fixture_prog_full.

    lp_run_safe_twenty_eight :
      forall c K, lp_run_safe 28 (lp_load_window c K) fixture_prog_full.

    lp_run_safe_thirty :
      forall c K, lp_run_safe 30 (lp_load_window c K) fixture_prog_full.

    lp_run_safe_thirty_nine :
      forall c K, lp_run_safe 39 (lp_load_window c K) fixture_prog_full.

The 39-step frontier closes two complete scan iterations and returns to
`pc = 47` with scan index `r8 = 2`.  The 30-step frontier closes the
first iteration and returns with `r8 = 1`.  After the first branch it runs
`LD 2 0 101`, `LD 3 0 99`, `ADD 3 3 2`, `LD 4 3 0`, then the scan
prelude `MOVI 5 104; MOVI 6 184; MOVI 8 0; CMP 8 6; JMP pGE 81;
SHL 7 8 3; ADD 7 7 5; LD 9 7 0`.  Row 0 is decoded as state 0, while
the loaded source state cell 100 is 5, so `CMP 9 1` gives `k = 1` and
`JMP pNE 79` is taken; the return path executes `ADD 8 8 13`
(`r8 := r8 + r13 = 1`) and `JMP pALWAYS 47`.  The second iteration
reads table word 112: row 1 also has state field 0, so the same branch
is taken, and the return adds another `r13 = 1`, yielding `r8 = 2`.
Untouched registers (`r13 = 1`, `r6 = 184`, `r5 = 104`) are recovered
by direct conversion at the named states; the table-cell values at 104
and 112 are recovered through a generic table-preservation lemma.  The ADD bounds are discharged below
`2^13`/`2^16` and lifted to `2^32` with `Nat.pow_le_mono_r`, so the
kernel never normalizes `2^32`.  Every named-state value and the
39-step certificate is closed under the global context.

The generic skip-phase value layer is also in place:

    fixture_state_field_below_5_below_40 :
      forall j, j < 40 -> nth 0 (nth j fixture_table []) 0 < 5.

    scan_table_word_below_5_below_40 :
      forall c K j, j < 40 ->
        (word_payload (mem_get (lp_mem (S30 c K))
           (fixture_table_base + 8 * j)) < 5%N)%N.

    scan_table_word_eqb_5_false / scan_table_word_ltb_5_true :
      forall c K j, j < 40, the state-field comparison at pc 52
      always reads a below-5 value, so it gives k = 1 (LT).

Thus the first 40 rows are skipped independently of the loaded
window.

The parameterized loop head is now in place:

    Scan c K j r7 r9 :=
      pc = 47, r8 = j, r7 = r7, r9 = r9, k = 0,
      memory/out/halt from S30;

    lset_word_same / lset_word_comm : register-update normalization;
    Scan_regN8 : r8 = N.of_nat j;
    Scan_regN1 = 5, Scan_regN5 = 104, Scan_regN6 = 184, Scan_regN13 = 1;
    Scan_decode : the code decodes as fixture_prog_full below pc 99.

The symbolic arithmetic needed by the nine-instruction block is also
proved:

    scan_succ_lt_two32 / scan_mul8_lt_two32 / scan_add104_lt_two32
    scan_to_nat_shl :
      N.to_nat (shl32N (N.of_nat j) 3) = j * 8          (j < 40)
    scan_mod32N_succ :
      mod32N (N.add (N.of_nat j) (N.of_nat 1)) = N.of_nat (j+1)
    scan_add_k_zero :
      the ADD 8 8 13 flags are zero for j < 40.

The nine-instruction block is now certified for every row index:

    Scan1 .. Scan9 : the nine named post-instruction states.

    Scan_run_nine :
      forall c K j r7 r9, j < 40 ->
        lp_run 9 (Scan c K j r7 r9) = Scan9 c K j r7 r9.

    Scan_run_safe_nine :
      forall c K j r7 r9, j < 40 ->
        lp_run_safe 9 (Scan c K j r7 r9) fixture_prog_full.

The side conditions use `Scan1_k` (row state vs 184), the table-word
bounds (`scan_table_word_eqb_5_false`, `scan_table_word_ltb_5_true`),
`scan_to_nat_shl`, `scan_mul8_lt_two32`, `scan_add104_lt_two32`, and
`scan_add_k_zero`.  Both theorems are closed under the global context.

The post-state identity is proved:

    Scan9_eq_Scan_succ :
      Scan9 c K j r7 r9 =
      Scan c K (j+1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9),

via register extensionality (`reg_ext`, `Scan9_reg_eq`,
`lset_word_same`, `lset_word_comm`) and the memory/output projections.
The combined block lemma is `Scan_step_full`.

The generic skip-phase safety induction now lives in the separate
module `MinskyNaN16LiteralScan.v`:

    scan_iter_safe :
      forall c K j r7 r9 n,
        j + n <= 40 ->
        lp_run_safe (9 * n) (Scan c K j r7 r9) fixture_prog_full.

It uses only the nine-step certificate and the block run equality; no
iterated-state Fixpoint is needed for safety.  The module split keeps
the kernel's memory bounded (the iteration Fixpoint exhausted the
runner when placed at the end of the value module).

The final loop head is also named existentially:

    scan_iter_run_exists :
      forall c K j r7 r9 n, j + n <= 40 ->
        exists r7' r9',
          lp_run (9 * n) (Scan c K j r7 r9) =
          Scan c K (j + n) r7' r9'.

    lp_run_381_exists :
      forall c K, exists r7 r9,
        lp_run 381 (lp_load_window c K) = Scan c K 40 r7 r9.

Thus the 381-step frontier is a genuine loop head at row 40 for some
register values, without a closed-form iteration or an iterated-state
Fixpoint.

The state-5 block is now certified:

    fixture_state_field_5_40_47 :
      rows 40..47 have state field 5;
    fixture_symbol_field_40_47 :
      row j has symbol field j - 40;
    scan_table_word_state5_40_47 :
      the runtime state word at 104 + 8*j is 5;
    Scan6_k_state5 : the state comparison is EQ (k = 2);
    Scan7_pc_state5 : JMP pNE 79 falls through to pc 54.

    Sym1 / Sym2 : the symbol-test states at pc 55 / 56.

    Scan_match_nine_safe :
      forall c K j r7 r9, 40 <= j -> j < 48 ->
        lp_run_safe 9 (Scan c K j r7 r9) fixture_prog_full.

    lp_run_safe_390 :
      forall c K, lp_run_safe 390 (lp_load_window c K) fixture_prog_full.

    bounded_window_bridge_390 :
      forall c K,
        Rlp (lp_run 390 (lp_load_window c K))
            (vm_run_p 390 fixture_prog_full
               (vm_of_lp (lp_load_window c K))) /\
        List.length (lp_reg (lp_run 390 (lp_load_window c K))) = 16 /\
        MemP_wf (lp_mem (lp_run 390 (lp_load_window c K))).

The branch decision at the transition jump is now formalized:

    Sym3 := JMP pNE 79 at pc 56.

    table_word_payload_symbol_40_47 :
      the literal symbol field of row j is N.of_nat (j - 40);
    scan_table_symbol_40_47 :
      the runtime symbol word at 104 + 8*j + 1 is N.of_nat (j - 40);
    Sym2_k :
      the CMP 9 4 flags are
      pack_k (N.eqb (N.of_nat (j-40)) r4)
             (N.ltb (N.of_nat (j-40)) r4).

    Sym3_pc_eq :
      r4 = N.of_nat (j-40) -> lp_pc Sym3 = 57   (fall through to action);
    Sym3_pc_neq :
      r4 <> N.of_nat (j-40) -> lp_pc Sym3 = 79  (next transition).

The non-equality return path is now certified:

    Ret1 := ADD 8 8 13 at pc 79
    Ret2 := JMP pALWAYS 47 at pc 80

    Ret2_eq_Scan :
      Ret2 c K j r7 r9 =
      Scan c K (j+1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9)

    Sym2_run_3_neq :
      r4 <> N.of_nat (j-40) ->
        lp_run 3 (Sym2 c K j r7 r9) = Ret2 c K j r7 r9.

    Sym2_safe_3_neq :
      r4 <> N.of_nat (j-40) ->
        lp_run_safe 3 (Sym2 c K j r7 r9) fixture_prog_full.

Thus one non-matching state-5 row is a complete cycle:
`Scan_match_nine_safe` (9 steps to Sym2) + `Sym2_safe_3_neq` (3 steps
back to `Scan (j+1)`).

The matching branch and the run-level tools are also proved:

    Sym2_k_eq :
      r4 = N.of_nat (j-40) -> lp_k Sym2 = 2;
    Sym2_run_1_eq / Sym2_safe_1_eq :
      the equality jump reaches Sym3 at pc 57;

    Scan_match_run_nine :
      lp_run 9 (Scan c K j r7 r9) = Sym2 c K j r7 r9;
    Scan_match_run_ten_eq :
      lp_run 10 (Scan c K j r7 r9) = Sym3 c K j r7 r9
      when r4 = N.of_nat (j-40);

    Scan_state5_cycle_run / Scan_state5_cycle_safe :
      one non-matching row is a 12-step run/safety cycle to
      `Scan (j+1)` with existential register values.

The eight-row search is now certified concretely, avoiding the symbolic
fuel blow-up:

    scan_search_0 .. scan_search_7 :
      for s = 0..7, r4 = N.of_nat s ->
        lp_run_safe (12*s + 10) (Scan c K 40 r7 r9) fixture_prog_full.

Each proof is a concrete chain of 12-step non-matching cycles and the
10-step matching block, with the fuel a numeral; the symbolic append
`lp_run_safe_append_Scan` is used only at concrete fuels.

    scan_state5_search_safe_all :
      forall c K s r7 r9,
        s < 8 -> r4 = N.of_nat s ->
        lp_run_safe (12*s + 10) (Scan c K 40 r7 r9) fixture_prog_full.

Composing with the 381-step skip frontier:

    lp_run_safe_39_plus_search :
      forall c K s,
        s < 8 -> r4 = N.of_nat s ->
        lp_run_safe (381 + (12*s + 10))
          (lp_load_window c K) fixture_prog_full.

    bounded_window_bridge_search :
      forall c K s,
        s < 8 -> r4 = N.of_nat s ->
        Rlp (lp_run (381 + (12*s + 10)) (lp_load_window c K))
            (vm_run_p (381 + (12*s + 10)) fixture_prog_full
               (vm_of_lp (lp_load_window c K))) /        List.length (lp_reg (lp_run (381 + (12*s + 10))
                               (lp_load_window c K))) = 16 /        MemP_wf (lp_mem (lp_run (381 + (12*s + 10))
                            (lp_load_window c K))).

Thus for every loaded window and every source symbol `s < 8`, the
literal executor and Coq VM agree through the state-5 search, ending at
the matching row's action state at pc 57.

The action-block table fields are now proved for rows 40..47:

    action_write s = 2,3,2,3,4,5,6,7 for s = 0..7
    action_move  s = 2 for s = 5, otherwise 0
    action_next  s = 1 for s = 5, otherwise 5

    fixture_field2..5_40_47 :
      the literal table fields 2..5 of row j equal
      action_write / action_move / action_next / 0;

    scan_table_field2..5_40_47 :
      the runtime words at fixture_table_base + 8*j + f are
      N.of_nat of those values.

The action block at pc 57 is now certified end to end:

    Act1 .. Act6 : pc 57 -> 58 -> 59 -> 60 -> 61 -> 62 -> (67 | 63)
      -- LD 9 7 2; ST 9 3 0; LD 9 7 3; MOVI 10 0; CMP 9 10; JMP pEQ 67;

    ActL1 / ActL2 : move 0 branch
      -- SUB 2 2 13; JMP pALWAYS 70  (pc 68, 70; head 166 -> 165)

    ActR1 .. ActR4 : move 2 branch
      -- MOVI 10 2; CMP 9 10; JMP pEQ 69; ADD 2 2 13
         (pc 64, 65, 69, 70; head 166 -> 167)

    WB1 .. WB7 : common writeback at pc 70
      -- ST 2 0 101; LD 9 7 4; ST 9 0 100; LD 9 7 5;
         CMP 9 0; JMP pEQ 78; RET  (pc 71,72,73,74,75,78,32)

    ActL_full_run / ActL_full_safe : 9 steps, move 0
    ActR_full_run / ActR_full_safe : 11 steps, move 2

The RET returns to pc 32 with the tape word written, mem[101] equal
to the moved head, mem[100] equal to `action_next s`, and mem[102]
still zero.  Both branches share one writeback certificate through
`ActHeadInv`, `WB_run`, and `WB_safe`.  All projections are syntactic
rewrites; every `Print Assumptions` is closed under the global
context.

## First complete search-action iteration

The opening scan frontier is now connected to the action block:

    scan_skip_run_exists :
      forall n c K j r7 r9,
        40 <= j -> j + n <= 48 ->
        (forall k, k < n ->
           r4 <> N.of_nat ((j + k) - 40)) ->
        exists r7' r9',
          lp_run (12*n) (Scan c K j r7 r9) =
          Scan c K (j+n) r7' r9'.

    scan_state5_search_run_exists :
      forall c K s r7 r9, s < 8 -> r4 = N.of_nat s ->
        exists r7' r9',
          lp_run (12*s + 10) (Scan c K 40 r7 r9) =
          Sym3 c K (40+s) r7' r9'.

    loader_search_run_exists :
      forall c K s, s < 8 -> r4 = N.of_nat s ->
        exists r7 r9,
          lp_run (381 + (12*s+10)) (lp_load_window c K) =
          Sym3 c K (40+s) r7 r9.

    Sym3_run_six / Sym3_safe_six :
      LD 9 7 2; ST 9 3 0; LD 9 7 3; MOVI 10 0; CMP 9 10; JMP pEQ 67.

    Sym3_full_run_left  / Sym3_full_safe_left  : 15 steps, move 0;
    Sym3_full_run_right / Sym3_full_safe_right : 17 steps, move 2.

    loader_search_action_safe_left / _right, and
    bounded_window_bridge_action_left / _right :
      for every loaded window and every s < 8, the literal executor and
      Coq VM agree through the search, the action prelude, the move
      branch, the writeback and the RET, with fuel
      381 + (12*s+10) + 15 for s <> 5 and
      381 + (12*s+10) + 17 for s = 5.

The move-code split is discharged by `action_move_ne5` and
`action_move_eq5`.  The symbolic search induction uses only
`lp_run_add`, so it avoids the kernel blow-up of the symbolic
`lp_run_safe` append.

## Generic 184-row field layer

The table scan can now read the key and the action fields of every row,
not only rows 40..47:

    fixture_table_state_field  : nth 0 (nth j fixture_table []) 0 = j / 8
    fixture_table_symbol_field : nth 1 (nth j fixture_table []) 0 = j mod 8
    fixture_table_write_field  : nth 2 ... = e_write (nth j minsky_entries)
    fixture_table_move_field   : nth 3 ... = Z.to_nat (e_move ... + 1)
    fixture_table_next_field   : nth 4 ... = e_to ...
    fixture_table_halt_field   : nth 5 ... = if e_halt ... then 1 else 0

    scan_table_word_field :
      word_payload (mem_get (lp_mem (S30 c K))
        (fixture_table_base + 8*j + f)) =
      N.of_nat (nth f (nth j fixture_table []) 0)

    scan_table_state_word / scan_table_symbol_word :
      the runtime state and symbol words at row j are
      N.of_nat (j / 8) and N.of_nat (j mod 8).

These hold for every j < 184 and f < 8.  The row-key certificate is the
computed forallb check `entry_key_at_true`, so the kernel does not
re-run the division arithmetic.  This is the field layer needed to lift
the scan from the state-5 rows to the full 23x8 table.

The generalized scan head is also in place:

    ScanSt c K st s j r7 r9 :
      pc = 47, r1 = st, r4 = s (input symbol), r8 = j,
      r7 = r7, r9 = r9, memory/output/halt from S30, k = 0.

    ScanSt_pc / ScanSt_halted / ScanSt_length / ScanSt_mem /
    ScanSt_k / ScanSt_decode
    ScanSt_regN1 = N.of_nat st
    ScanSt_regN4 = N.of_nat s
    ScanSt_regN7 = r7
    ScanSt_regN8 = N.of_nat j
    ScanSt_regN9 = r9
    ScanSt_regN_of_s30 : every other register is unchanged from S30.

Both `st` and the input symbol `s` are explicit, so the next scan block
can be proved for any state/symbol pair without rebuilding the loader
or the state-5 specialization.  The corresponding 184-row arithmetic
layer is `scan_to_nat_shl_184`, `scan_mul8_lt_two32_184`,
`scan_add104_lt_two32_184`, and `Scan4_reg7_184` (the SHL/ADD address
computation for every table row).

The concrete run equality and frontier identity are now proved:

    lp_run_39_loader :
      forall c K, lp_run 39 (lp_load_window c K) = S39 c K.

    S39_eq_Scan :
      forall c K, S39 c K =
        Scan c K 2
          (lget_regN (lp_reg (S39 c K)) 7)
          (lget_regN (lp_reg (S39 c K)) 9).

Composing the 39-step certificate with the 38 remaining skip
iterations gives

    lp_run_safe_39_plus_scan :
      forall c K, lp_run_safe 381 (lp_load_window c K) fixture_prog_full.

    bounded_window_bridge_381 :
      forall c K,
        Rlp (lp_run 381 (lp_load_window c K))
            (vm_run_p 381 fixture_prog_full
               (vm_of_lp (lp_load_window c K))) /        List.length (lp_reg (lp_run 381 (lp_load_window c K))) = 16 /        MemP_wf (lp_mem (lp_run 381 (lp_load_window c K))).

Thus the literal executor and Coq VM agree for the first 381
instructions of every loaded window: the entry, the first two scan
rows, and the generic skip of rows 2..39.  The state-5 rows and the
action block are certified separately above; composing them with this
frontier and proving the outer loop is the remaining work.

## Generalized scan/search (kernel-checked)

`MinskyNaN16LiteralScan.v` now contains the generalized symbol phase
and the full row/symbol search:

- `ScanSt_run_nine_match` — on a state-field hit, 9 steps reach
  `SymSt2` (the symbol comparison).
- `ScanSt_cycle_run_symbol_mismatch` / `ScanSt_cycle_safe_symbol_mismatch`
  — a symbol miss is a 12-step cycle back to the next scan head.
- `ScanSt_run_ten_match` / `ScanSt_safe_ten_match` — a state+symbol
  hit reaches the action entry `SymSt3` in 10 steps.
- `ScanSt_skip_mismatch_run` / `_safe` — skip any state-mismatched
  rows in 9 steps each.
- `ScanSt_search_run` / `ScanSt_search_safe` — from row `8*st`, find
  symbol `s` in exactly `9*(8*st) + (12*s + 10)` steps for every
  `st < 23` and `s < 8`, ending at `SymSt3`.
- Arithmetic support: `div8_add`, `mod8_add`, `div8_lt_of_lt`,
  `scan_succ_lt_two32_184`.

All named declarations are closed under the global context (Coq 8.20
debug lane on `cb88cfc8`).  This closes the search half of one
simulated step for an arbitrary table state and symbol.

## Run100 control loop (kernel-checked)

`MinskyNaN16LiteralLoopControl.v` now certifies the driver around the
step body:

- `loop_sub_jmp_zero` / `loop_sub_jmp_succ` — `SUB 11 11 13;
  JMP pNE 31` decrements the counter and either exits to pc 34 or
  returns to pc 31.
- `loop_call_run` — pc 31 `CALL 36` reaches the body entry pc 36 and
  sets the link register to 32.
- `loop_iter_run` — packages one full iteration from a pc-32 counter
  frame to the next pc-32 frame, given a body run from pc 36 to pc 32.
- `loop_iters_run` — iterates all the way to the pc-34 exit for any
  initial counter `S n`, under the single abstract premise `BodyOK`
  (the body must return from `CallState` to `AtCounter`).

The remaining premise is deliberately explicit: instantiate `BodyOK`
with the concrete scan/action body, then append the pc 34 `LD 15 0
103; RET` exit.  This closes the control skeleton without pretending
the step body is already available for arbitrary tape/head states.

## Symbolic-head action block (kernel-checked)

`MinskyNaN16LiteralActionPrelude.v` certifies the action block
(pc 57..78) for an arbitrary row and head:

- `ActionInv` carries `r2 = head`, `r3 = tape_lo + head`, the code
  view, and the eight table fields of row `j`.
- `A1..A6` write the row action bit to the symbolic tape address, load
  the move field, and reach pc 67 (move 0) or pc 63 (move 1/2).
- `action_prelude_run` is the exact six-step run.
- `action_move0_run`, `action_move1_run`, `action_move2_run` cover the
  three direction branches, including the move-1 fall-through and the
  `head ± 1` updates.
- `writeback_common_run` writes head cell 101, next-state cell 100,
  loads the halt field and reaches pc 78 or 76.
- `writeback_halt0_run` returns to pc 32 in 7 steps;
  `writeback_halt1_run` sets halt cell 102 and returns in 9 steps.

This removes the initial-head constant (`4262`) and the state-5 row
restriction from the action certificate.

## Step prelude and symbolic scan entry (kernel-checked)

`MinskyNaN16LiteralStepPrelude.v` certifies pc 36..47 for arbitrary
memory:

- `step_prelude_run` — 11 steps to pc 47, with `r1 = state`,
  `r2 = head`, `r3 = mod32N (tape_lo + head)`, `r4 = source symbol`,
  `r5 = 104`, `r6 = 184`, `r8 = 0`.
- `SP3_pc_halt` / `SP3_pc_run` — halt flag short path to pc 78 or the
  running path.
- `StepInv` carries the code view, tape base cell 99, state/head cells
  100/101 and the link register.

The scan search still needs a head parameterized by this memory and
`r3` (the current `ScanSt` is tied to `S30`).

## Memory-parameterized scan head (in progress)

`MinskyNaN16LiteralScanGeneric.v` replaces the fixed `S30` base with
`ScanG L st s j r7 r9`, which preserves the prelude's memory and
`r2/r3/r5/r6/r13`:

- `ScanG1..ScanG7` — index bound, address computation, row-state load
  and the state comparison.  `ScanG7_pc_eq` reaches pc 54;
  `ScanG7_pc_neq` reaches pc 79.
- `ScanG8/ScanG9` — mismatch increment and return to pc 47, with
  `r8 = j+1`.
- `ScanG_run_nine_mismatch` / `ScanG_safe_nine_mismatch` — exact
  9-step mismatch run and its LP safety certificate;
  `ScanG9_eq_ScanG_succ` identifies the endpoint with the next
  `ScanG (j+1)`.
- All declarations compile and close assumptions.

The row-level search and action composition are now closed too:

- `ScanG_cycle_run_mismatch` / `ScanG_cycle_run_symbol_mismatch` —
  9- and 12-step cycles returning to `ScanG (j+1)`.
- `ScanG_skip_mismatch_run` — `9 * n` steps over state mismatches.
- `ScanG_search_row_from_run` / `ScanG_search_row_run` — the
  12-step-per-symbol phase and the full row search, fuel
  `9 * (8 * st) + 12 * s`, ending at the matching row
  `8 * st + s`.
- `ScanG_search_from_run` / `ScanG_search_run` — the same search
  followed by the 10-step hit, ending at `SG3`.
- `ScanGInv_of_all` — rebuilds the scan invariant from the global
  table-row hypothesis at any row bound.
- `ScanG_search_move{0,1,2}_halt{0,1}_run` — six complete
  search + action + writeback macros from `ScanG` at row 0 to pc 32,
  with fuels `9*(8*st)+12*s+25`, `+27`, or `+29`.

## Literal step body (kernel-checked)

`MinskyNaN16LiteralBody.v` connects the pc 36..47 prelude to those
macros:

- `zero_k` and `SP11_step_eq_ScanG` — the prelude output and the scan
  entry agree on pc/memory/registers; only the dead flag register
  differs, and pc 47 begins with a comparison, so the two frames step
  in lockstep.
- `SP11_prelude_frame` — `PreludeFrameInv` at the scan entry derived
  from `StepInv`, including the tape-address bound
  `tape_lo + head < 2^32`.
- `body_setup` — `ScanGInv` and the global table-row frame at the
  scan entry.
- `body_move{0,1,2}_halt{0,1}_run` — six body branches from the pc 36
  entry (`StepInv`, halt flag 0, `r13 = 1`, state/symbol bounds,
  loaded symbol, full table rows) to a pc 32 frame preserving `r11`
  and `r13 = 1`, with fuel `11 + (9*(8*st)+12*s+25/27/29)`.
- `body_mem0` — the exact memory update of one simulated step:
  `mem_set` at `tape_lo + head` with the row's write symbol (field 2),
  at 101 with the new head, and at 100 with the row's next state
  (field 4).  The halt branches additionally write 1 to cell 102.
- `DL2_mem_full` / `DM_mem_full` / `DR4_mem_full`,
  `W7_mem_full` / `WH3_mem_full` — the corresponding action and
  writeback memory equations, with all `nan_mkwordN` values exposed.
- Each of the six body branches now concludes
  `lp_mem X = body_mem0 ...` (plus the cell-102 halt write), so the
  loop invariant can read back the simulated state/head/tape cells.

All declarations close under the global context (Coq 8.20 debug lane).

## Literal rows and abstract table entries (kernel-checked)

`MinskyNaN16LiteralTableLink.v` identifies the scan row with the
abstract 23x8 entry:

- `minsky_rows_move_le_one`, `minsky_entry_move_cases`,
  `minsky_entry_move_code_cases` — every encoded move is -1/0/+1, so
  the literal row code `Z.to_nat (move + 1)` is 0/1/2.
- `minsky_entry_move_of_code0/1/2` — the encoded code determines the
  abstract move.
- `fixture_row_entry` — for `state < 23`, `sym < 8`,
  `find_entry state sym = Some e` and the literal row
  `8*state+sym` is exactly `encode_nan16_words e`.
- `row_field0..5` — the six encoded fields (`from`, `read`, `write`,
  move code, next state, halt flag).
- `fixture_row_fields` — packages the entry and all six literal row
  fields in one frame.

## Updated-memory reads (kernel-checked)

`MinskyNaN16LiteralTapeWindow.v` exposes the state after one body
branch:

- `body_mem0_read100` / `body_mem0_read101` — the writeback cells hold
  the next state and the new head.
- `body_mem0_read_tape` — the current tape cell holds the row's write
  symbol.
- `body_mem0_read_other` — every other address still reads exactly as
  in the entry memory.
- `halt_mem_read102` / `halt_mem_read_other` — the additional halt
  write and its frame.
- `body_mem0_payload100/101/_tape` and `body_mem0_payload_other` —
  the same reads at the payload level, with the smallness side
  conditions explicit.
- `halt_mem_payload102` — the halt payload is 1.
- `nan_mkwordN_payload_small` — payload of a small `nan_mkwordN`.

The proofs name each `mem_set` layer and its `MemP_wf` fact explicitly,
which keeps elaboration cheap.

## Literal 256-cell tape window and one body step (kernel-checked)

`MinskyNaN16LiteralTapeFrame.v` defines the finite tape window used by
the literal interpreter:

    WindowTape m c K :=
      forall i < 256,
        payload (mem_get m (tape_lo + i)) =
        N.of_nat (a_tape c (Z.of_nat i - Z.of_nat K)).

Thus address `tape_lo + i` realizes the signed source cell `i - K`.
The one-cell update lemmas are

    WindowTape_write        -- write the cell under the head;
    WindowTape_mem_set_below -- frame any write below the tape block;
    body_mem0_window         -- the exact three-write body_mem0 layout;
    body_halt_window         -- the extra halt write at cell 102.

`MinskyNaN16LiteralBodyStep.v` packages the six concrete body runs
behind the current table entry:

    BodyMem L head j nh halted :=
      if halted then mem_set (body_mem0 L head j nh) 102 <1>
      else body_mem0 L head j nh.

    fixture_row_field2..5  -- the selected row's write/move/next/halt
                              fields, from find_entry and encode_nan16_words;
    BodyNewHead            -- -1 / 0 / +1 encoded head move;
    body_run_left/same/right -- the three direction branches, each with
                              its two halt variants and exact fuel;
    body_run_generic       -- one body run for any matching entry;
    BodyMem_payload100/101/102 -- the new state, head and halt cells;
    BodyMem_window          -- the tape window after the body update;
    body_step_memory        -- the full memory result expressed against
                              address_step_with find_entry c.

`body_step_memory` proves, for a running address configuration with
`find_entry (a_state c) (a_tape c (a_head c)) = Some e`, a 256-cell
window, `0 < head` and `head + 1 < 256`, that one literal body branch
returns to pc 32 with

    payload 100 = a_state (address_step_with find_entry c)
    payload 101 = BodyNewHead (e_move e) head
    payload 102 = if a_halted (address_step_with find_entry c) then 1 else 0
    WindowTape ... (address_step_with find_entry c) K,

together with `BodyPost`.  This is the concrete memory half of the
literal-to-abstract one-step refinement.  It does not yet package the
pc-32 register frame (`r0`, `r15`, table preservation) or the four
preamble instructions (pc 32 -> 36); those remain for the loop lift.

## pc-32 loop frame (kernel-checked)

`MinskyNaN16LiteralLoopFrame.v` defines the invariant at the run100
counter:

    LoopFrame L c K n head :=
      pc = 32, running, 16 registers, CodeOK, MemP_wf,
      r11 = n, r13 = 1, r0 = 0, r15 = 32,
      a_state c < 23, a_halted c = false,
      a_head c = Z.of_nat head - Z.of_nat K,
      payload 100/101/99/102 = state/head/tape_lo/0,
      WindowTape (lp_mem L) c K, every table row,
      all source symbols < 8, and the head bounds.

The record projections are declared implicit, so `lf_pc Hfr` and the
other fields read naturally.  `BodyPost` was extended with `r0 = 0`
and `r15 = 32`; the six body branches now carry both without any
additional run analysis.

`body_iter_run` executes one complete iteration:

    pc 32: SUB 11 11 13; JMP pNE 31
    pc 31: CALL 36
    pc 36: the scan/action body
    pc 32: RET from the body

and returns

    exists k X,
      lp_run k L = X /      LoopFrame X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head)

for a running entry (`e_halt e = false`), given the next-head bounds
`0 < newhead` and `newhead + 1 < 256`.  The proof:

- turns the frame into `AtCounter L (S n)`;
- uses `loop_sub_jmp_succ` and `loop_call_run` for the 3-step prelude;
- rebuilds `StepInv (CallState (TestState L))`, including the loaded
  symbol `r4 = a_tape c (a_head c)` via `SP11_regN4`;
- applies `body_step_memory` for the address-model update;
- re-establishes `MemP_wf`, the table rows, cell 99, the window and all
  symbol bounds for the next iteration.

The two next-head bounds are explicit because the literal tape block is
only 256 cells.  Proving them for all 100 concrete iterations (or
extending the window) is the remaining boundary obligation; the
abstract frame step itself is complete.

## Zipper step corollary (kernel-checked)

`MinskyNaN16LiteralLoopStep.v` composes `body_iter_run` with the
certified zipper/address bisimulation:

    body_iter_run_zip :
      config_bisim zip c ->
      LoopFrame L c K (S n) head ->
      ... one literal iteration ...
      exists k X,
        lp_run k L = X /        LoopFrame X (address_step_with find_entry c) K n newhead /        config_bisim (step zip) (address_step_with find_entry c).

    body_iter_run_zip_indexed :
      the same with address_step_indexed c.

The read symbol is transported with `tape_bisim_read`, so a zipper
`find_entry (c_state zip) (read (c_tape zip))` is the same entry as
`find_entry (a_state c) (a_tape c (a_head c))`.  The conclusion uses
`zipper_address_step_bisim`, so one literal iteration is now certified
as one `MinskyTable.step` on every bisimilar zipper configuration.

## Halted-entry iteration (kernel-checked)

`MinskyNaN16LiteralLoopHalt.v` covers the other prelude branch.  The
frame is

    HaltedFrame L c K n head :=
      pc = 32, running, 16 registers, CodeOK, MemP_wf,
      r11 = n, r13 = 1, r0 = 0, r15 = 32,
      a_head c = Z.of_nat head - Z.of_nat K,
      payload 100/101/99 = state/head/tape_lo,
      payload 102 <> 0, head < 256.

`halted_iter_run` executes

    pc 32: SUB 11 11 13; JMP pNE 31
    pc 31: CALL 36
    pc 36: LD 1 0 102; CMP 1 0; JMP pNE 78
    pc 78: RET

and proves

    exists k X, lp_run k L = X /\ HaltedFrame X c K n head.

The proof uses `SP3_pc_halt` and the computable decode certificate
`fixture_prog_78_error : nth_error fixture_prog_full 78 = Some pRET`.
No tape or table state changes, so the halted frame simply counts down.
The running (`body_iter_run`) and halted (`halted_iter_run`) branches
now cover both sides of the run100 prelude.

## Composing the run100 iterations (kernel-checked)

`MinskyNaN16LiteralLoopIter.v` adds the computable running
certificate and folds one-step frames into the full driver:

    head_of c K      := Z.to_nat (a_head c + Z.of_nat K)
    head_ok c K      := 0 < head_of c K && head_of c K + 1 < 256
    ok_run n c K     :=
      at every step: a matching entry, e_halt = false,
      head_ok for the next configuration, then recurse.

    body_iters_run :
      S n < 2^32 ->
      LoopFrame L c K (S n) head ->
      ok_run n c K = true ->
      exists k X c' head',
        lp_run k L = X /\
        LoopFrame X c' K 1 head' /\
        c' = address_run n address_step_indexed c.

The counter convention matches the literal driver: a frame at counter
`S n` runs `n` body calls and returns with counter 1.  The final
`loop_sub_jmp_zero` step is then

    body_run100_exit :
      LoopFrame L initial_address_config 128 101 166 ->
      exists k X c',
        lp_run k L = X /\
        lp_pc X = 34 /\
        lp_halted X = false /\
        lget_regN (lp_reg X) 11 = 0%N /\
        c' = address_run 100 address_step_indexed initial_address_config /\
        a_state c' = 2 /\ a_head c' = 38%Z /\ a_halted c' = false.

The fixture certificate is kernel-computed:

    ok_run_100_initial :
      ok_run 100 initial_address_config 128 = true
    initial_final_state / _head / _halted :
      the published run100 final state, head and halt flag.

Thus, from a pc-32 frame with counter 101, head 166 and the fixture
address configuration under shift 128, the literal loop executes 100
body calls plus the exit step and lands at pc 34 with counter 0 and the
published abstract final configuration.

The remaining setup obligation is exactly the initial pc-32 frame:
the literal prologue (`lp_reset` through the first body call) must
produce it.

## Concrete fixture setup and run100 (kernel-checked)

`MinskyNaN16LiteralSetup.v` defines the ten-instruction prologue
`P0 .. P10` and proves:

    CodeOKm_reset, reset_table_all, reset_window
      the reset image decodes to fixture_prog_full, realizes all 184
      table rows, and carries the 128-shifted tape window;
    setup_mem
      the four control-cell writes 100 := 5, 101 := 166, 102 := 0,
      103 := 7;
    lp_mem_setup
      lp_mem P10 = setup_mem;
    MemP_wf_setup, CodeOKm_setup, TableRowInv_setup, WindowTape_setup
      the same invariants after the four writes;
    P10_pc/payload/register lemmas and
    lp_run_setup : lp_run 10 lp_reset = P10.

`MinskyNaN16LiteralFixture.v` closes the first body call:

    initial_tape_lt8
      every source cell of initial_address_config is below 8;
    first_body_run
      from P10 (state 5, head 166, shift 128), the first scan/action
      call returns a pc-32 LoopFrame with counter 100 and configuration
      address_step initial_address_config;
    fixture_run100
      from lp_reset, after the 10-instruction prologue, the first body
      call, the remaining 99 iterations and the counter exit:

        lp_pc X = 34,
        lp_halted X = false,
        r11 = 0,
        c' = address_run 100 address_step_indexed initial_address_config,
        a_state c' = 2, a_head c' = 38, a_halted c' = false.

This instantiates `body_run100_exit` on the concrete image.  The literal
executor now follows the published 100-step abstract trace up to the
pc-34 return, with no setup hypothesis left.

## Return to the main self-test (kernel-checked)

`MinskyNaN16LiteralReturn.v` adds the saved-return cell to the loop
frame (`lf_p103 : payload 103 = 7`) and proves:

    ret_to_main
      pc 34 LD 15 0 103; pc 35 RET reaches pc 7 with r15 = 7 and
      unchanged memory;
    loop_exit_to_main
      any counter-1 LoopFrame reaches pc 7 through SUB/JMP, LD and RET;
    fixture_run100_pc7
      from lp_reset, after the prologue, 100 body calls, the counter
      exit and the return, the literal executor is at pc 7 with r15 = 7
      and configuration
      address_run 100 address_step_indexed initial_address_config,
      whose state is 2, head 38 and halt flag false; cells 100/101/102/103
      are exposed as 2/166/0/7 and the code/length invariants are retained.
      The loop frame also carries
      `lf_pad : forall i < 73, mem_get L (1576+i) = mem_get reset_mem (1576+i)`,
      so the literal reference cells compared by the self-test are
      preserved through every body call.

The loop refinement now covers the complete run100 subroutine and its
return to the main program.  The remaining concrete tail is the
self-test loop at pc 7..25, the CALL 84 puts block, and the final HALT.
Those are already covered by the cached 21025-step evaluation; the
formal connection from this pc-7 state to that cache is the next
obligation (exact fuel alignment or a symbolic self-test/puts proof).

## First main self-test check (kernel-checked)

`MinskyNaN16LiteralSelfTest.v` starts the main-program self-test from
a pc-7 state with `payload 100 = 2` and the usual code/register
invariants:

    dec7 .. dec10
      the four instruction decodes at pc 7..10;
    lp_step_decode
      a decoded instruction is the actual lp_step;
    selftest_state_check
      LD 1 0 100; MOVI 2 2; CMP 1 2; JMP pNE 96
      reaches pc 11 with r1 = r2 = 2, r0 = 0, r13 = 1,
      unchanged memory, CodeOKm and length 16.

The state-cell comparison therefore passes and control continues to
the head check at pc 11.

## Head comparison (kernel-checked)

`selftest_head_check` continues the pc-7 state check with

    LD 1 0 101; MOVI 2 166; CMP 1 2; JMP pNE 96

and proves it reaches pc 15 with `r1 = r2 = 166`, `r0 = 0`,
`r13 = 1`, unchanged memory, `CodeOKm` and length 16.  The head-cell
check therefore passes and control reaches the pc-15 setup for the
73-cell comparison loop.

## Loop-entry setup (kernel-checked)

`selftest_loop_entry` executes the pc 15..17 setup

    MOVI 3 4224; MOVI 4 1576; MOVI 5 73

from the pc-15 head-check state and proves it reaches pc 18 with
`r3 = 4224`, `r4 = 1576`, `r5 = 73`, preserving `r0 = 0`,
`r13 = 1`, memory, `CodeOKm` and register length.  This is the exact
entry state of the 73-cell comparison loop.

## Self-test cell equality (kernel-checked)

`MinskyNaN16LiteralCellCheck.v` certifies the 73 reference cells:

    fixture_final_config :=
      address_run 100 address_step_indexed initial_address_config;

    selftest_cells_ok c :=
      forallb (fun k < 73 =>
        N.eqb (N.of_nat (a_tape c k))
              (payload (mem_get reset_mem (1576+k))));

    selftest_cells_ok_final :
      selftest_cells_ok fixture_final_config = true;

    frame_cell_eq :
      LoopFrame X fixture_final_config 128 1 head ->
      forall k < 73,
        payload (mem_get (lp_mem X) (4224+k)) =
        payload (mem_get (lp_mem X) (1576+k)).

The first part is a kernel computation over the published final tape;
the second transports it through `lf_window` (the 128-shifted tape
window) and `lf_pad` (the preserved reference cells).  The pc18
comparison loop therefore has its per-cell equality premise ready.

## 73-cell loop composition (kernel-checked)

`MinskyNaN16LiteralCellLoop.v` defines the pc-18 invariant

    CellInv Y k L :=
      pc = 18, running, mem = mem Y,
      r3 = 4224+k, r4 = 1576+k, r5 = 73-k,
      r0 = 0, r13 = 1, r15 = 7, CodeOKm, length 16.

`cell_loop_aux` performs the arithmetic induction and `cell_loop`
composes it into

    cell_loop :
      (forall k L, k < 72 -> CellInv Y k L -> cell_eq Y k ->
         exists L', lp_run 8 L = L' /\ CellInv Y (k+1) L') ->
      (forall L, CellInv Y 72 L -> cell_eq Y 72 ->
         exists L', lp_run 8 L = L' /\
           pc = 26, running, mem = mem Y, CodeOKm, length 16) ->
      CellInv Y 0 L ->
      exists L', lp_run (8*73) L = L' /\
        pc = 26, running, mem = mem Y, CodeOKm, length 16.

Together with `frame_cell_eq`, the remaining work is exactly the two
concrete 8-instruction certificates: the normal iteration `k < 72`
and the final iteration `k = 72`.

## Comparison half of one cell iteration (kernel-checked)

`MinskyNaN16LiteralCellStep.v` proves

    LD 1 3 0; LD 2 4 0; CMP 1 2; JMP pNE 96

from any `CellInv Y k L` with `k < 73` and `cell_eq Y k`:

    cell_compare_step :
      lp_run 4 L = C4 L /      pc C4 = 22 /\ running /      r1 C4 = payload (mem Y (4224+k)) /      r2 C4 = payload (mem Y (1576+k)) /      r1 C4 = r2 C4 /      flags C4 = 2 /      memory/code/length invariants.

The comparison branch therefore falls through to the pc22 arithmetic
half with the two loaded cells equal.

## Arithmetic-half helpers (kernel-checked)

`MinskyNaN16LiteralCellArith.v` adds the pc 22..25 decodes and the
register frame

    C4_regN_other :
      i <> 1 -> i <> 2 ->
      lget_regN (lp_reg (C4 L)) i = lget_regN (lp_reg L) i,

so `r3`, `r4`, `r5`, `r0`, `r13` and `r15` are available at the start
of the ADD/SUB/back-edge half.  The named states `A1 .. A4` and the
exact 4-step arithmetic certificate are the next proof.

## Complete 73-cell loop (kernel-checked)

`MinskyNaN16LiteralCellArith.v` now finishes the pc18 loop:

    cell_arith_base
      ADD 3 3 13; ADD 4 4 13; SUB 5 5 13 from the comparison state,
      with r3 = 4224+(k+1), r4 = 1576+(k+1), r5 = 73-(k+1),
      the packed back-edge flags, and all frame invariants;
    cell_arith_iter / cell_arith_last
      the two JMP branches (`k < 72 -> pc18`, `k = 72 -> pc26`);
    cell_iter / cell_last
      the two concrete 8-instruction certificates;
    cell_loop_all
      from CellInv Y 0 L and the 73 cell equalities,
      lp_run (8*73) reaches pc 26 with mem/code/length preserved.

The pc18 self-test loop is therefore proved abstractly; the remaining
concrete step is to instantiate `CellInv Y 0` on the pc18 setup state
and transport the 73 cell equalities from `frame_cell_eq`.

## Literal/VM bounded-window halting bridge (kernel-checked)

`MinskyNaN16LiteralLoader.v` now projects the halted component of
`lp_run_refines`:

    bounded_window_halted_bridge :
      lp_run_safe fuel (lp_load_window c K) fixture_prog_full ->
      lp_halted (lp_run fuel (lp_load_window c K)) =
      vm_halted (vm_run_p fuel fixture_prog_full
        (vm_of_lp (lp_load_window c K)));

    bounded_window_halts_iff :
      the corresponding boolean iff.

This is the literal half of the bounded-window universality interface:
once `lp_run_safe` is supplied, the literal executor and the Coq VM
agree on halting for every loaded 256-cell window.

## Unconditional 381/390-step halting agreement (kernel-checked)

Combining the all-window safety certificates with the literal/VM halting
bridge discharges the `lp_run_safe` premise for the established scan
frontiers:

    bounded_window_halted_381 :
      forall c K,
        lp_halted (lp_run 381 (lp_load_window c K)) =
        vm_halted (vm_run_p 381 fixture_prog_full
          (vm_of_lp (lp_load_window c K)));

    bounded_window_halted_390 :
      the same for 390 steps (through the state-5 symbol test).

These are unconditional literal/VM halting agreements for every loaded
256-cell window up to the certified scan frontier.

## Generic body-block safety (kernel-checked)

The safety certificate is no longer tied to the fixture's state 5.  The
generic scan, action and writeback paths now have `lp_run_safe`
counterparts of their run lemmas:

- `ScanG_skip_mismatch_safe`, `ScanG_search_from_safe`,
  `ScanG_search_row_safe`, `ScanG_search_safe` — arbitrary state rows
  `st < 23` and symbols `s < 8`;
- `action_prelude_safe`, `action_move0/1/2_safe`,
  `writeback_halt0/1_safe` — arbitrary table row, head and next value;
- `step_prelude_safe` — the eleven-instruction body prelude from a
  `StepInv` state;
- `ScanG_move0/1/2_halt0/1_safe` — the six complete scan-plus-action
  branches, with fuels 25/27/29 exactly matching the run lemmas.

These compose to unconditional safety of one complete literal body step
for every table row and direction/halt branch.  The remaining loop lift
is to iterate that step over the run100 driver.

## One complete body step (kernel-checked)

`MinskyNaN16LiteralBodySafe.v` assembles the prelude, scan and action
certificates into six branch lemmas and the generic

    body_run_safe_generic :
      StepInv L state head ->
      ... ->
      find_entry state sym = Some e ->
      0 < head -> head + 1 < 256 ->
      exists k, lp_run_safe k L fixture_prog_full.

The fuel formulas are exactly the six run fuels
`11 + (9 * (8*state) + 12*sym + 25/27/29)`.  Thus one complete literal
interpreter body step is unconditionally safe for every table entry and
every direction/halt branch.  The remaining loop lift is to iterate this
step over the run100 driver.

## Synchronized body fuel (kernel-checked)

`body_fuel state sym e` is the deterministic package of the six branch
fuels.  `body_run_generic_full` returns, for the same fuel,

    lp_run (body_fuel ...) L = X /    BodyPost L X /    lp_mem X = BodyMem ... /    lp_run_safe (body_fuel ...) L fixture_prog_full.

This removes the existential-fuel mismatch between the run and safety
certificates, so the run100 driver can compose them directly.

## Loop safety layer (kernel-checked)

`MinskyNaN16LiteralLoopSafe.v` now carries the safety certificate
through the run100 driver:

- `body_step_memory_full` — the exact `body_step_memory` projection with
  the synchronized `lp_run_safe (body_fuel ...)` result;
- `loop_sub_safe`, `loop_test_safe`, `loop_call_safe` — the three driver
  instructions;
- `loop_control_safe` — the complete three-step counter/branch/call
  prefix.

The remaining loop lift is to copy `body_iter_run` with this full body
step and iterate over `ok_run`.

## Full run100 loop safety (kernel-checked)

`MinskyNaN16LiteralLoopSafe.v` now proves:

- `body_iter_run_safe` — one literal loop iteration with its run, its
  `LoopFrame`, and `lp_run_safe` at the same fuel;
- `body_iters_run_safe` — the induction over `ok_run n`, for arbitrary
  `n`, arbitrary source window and arbitrary head, again carrying
  `lp_run_safe`;
- `body_run100_safe` — the concrete 100-step fixture instance, including
  the final state/head/halt fields and the safety certificate.

This closes the full run100 safety frontier.  The remaining universality
step is to use the arbitrary-`n` result together with the bounded-window
bridge, then extend the window beyond 256 cells.

## Concrete universality instance (kernel-checked)

`MinskyNaN16UniversalityInstance.v` instantiates the top-level theorem
on the always-right source:

    always_right_halts :
      left_infinite_eventually_halts always_right_rows
        lic_always_right_start;

    always_right_native_vm_halts :
      exists K t vm,
        K >= t /        entry_ok vm fixture_table fixture_table_base fixture_tape_base /        nstate_window_rep ... /        nan16_vm_halted (vm_run t vm ...).

The source halts at its finite right boundary, so the universality
theorem produces an actual halting NaN16 VM window.  This is a
non-vacuous instance of the native equivalence.

The canonical constructor form is also instantiated:

    always_right_canonical_vm_halts :
      exists K t,
        K >= t /\
        nan16_vm_halted
          (vm_run t (nan16_vm_of_addr K
             (embed_config (lic_native_init always_right_rows
                lic_always_right_start K) 0))
             fixture_table fixture_table_base).

Here the VM witness is the explicit `nan16_vm_of_addr` family, so no
existential VM or representation hypothesis remains.

## Bounded native representation of literal loops (kernel-checked)

`MinskyNaN16LiteralLoopRep.v` projects a `LoopFrame` to an `NState`:

    lp_nstate L head

and proves the finite-window representation

    loopframe_nstate_rep_bounded :
      LoopFrame L c K 1 head ->
      nstate_window_rep_bounded fixture_table_base fixture_tape_base K 256
        c (lp_nstate L head).

The representation covers the control cells, the 256-cell tape window,
the halt flags and the 184x8 table.  Composing with the safe iteration:

    body_iters_run_bounded_rep :
      S n < 2^32 ->
      LoopFrame L c K (S n) head ->
      ok_run n c K = true ->
      exists k X c' head',
        lp_run k L = X /        LoopFrame X c' K 1 head' /        c' = address_run n address_step_indexed c /        nstate_window_rep_bounded ... c' (lp_nstate X head') /        lp_run_safe k L fixture_prog_full.

This is the literal-to-native bounded-window representation bridge.  The
remaining gap is extending the window past 256 cells.

## Initial loop frame for arbitrary windows (kernel-checked)

`MinskyNaN16LiteralLoopRep.v` now constructs the loop-entry state for an
arbitrary source configuration placed in a loaded window:

- `lp_loop_init c K n head` — pc 32, counter `n`, loaded tape window,
  control cells 100/101/102/103 = state/head/0/7;
- `lp_loop_init_loopframe` — it satisfies `LoopFrame c K n head` under
  the usual state/head/tape bounds;
- `lp_loop_init_run_bounded_rep` — from `S n < 2^32` and
  `ok_run n c K = true`, the literal loop runs from the initial frame to
  `address_run n address_step_indexed c`, with the bounded native
  representation and `lp_run_safe` at the same fuel.

This is the entrypoint of the bounded-window literal loop: any source
configuration whose head stays inside the 256-cell window and whose
`ok_run` certificate holds can be iterated safely.  Extending the
physical tape block past 256 cells remains the unbounded-tape step.

## Bounded native step layer (kernel-checked)

`MinskyNaN16LiteralLoopRep.v` now also proves, for the bounded
representation:

- `nstate_window_rep_bounded_read` — the cell under the head reads the
  source symbol;
- `bounded_rep_scan_agrees` — the source and native scans agree;
- `nstate_window_rep_bounded_of_full` / `..._of_bounded_coverage` — the
  full and bounded representations relate by weakening/coverage;
- `nstep_halted_bounded_rep` — a halted source is preserved by `nstep`;
- `nstep_none_bounded_rep` — the active lookup-miss branch preserves
  the bounded representation at the fixture layout, halting without
  writing.

The active lookup-hit branch is now closed as
`nstep_hit_bounded_rep`: under a scan hit and a new-head window bound,
`nstep` preserves the bounded representation for
`address_step_scanned`.  Together with the halted and lookup-miss
branches, every one-step case of the bounded native step is proved.
Remaining is iterating the bounded step over `nrun` and extending the
window.

## Bounded native run iteration (kernel-checked)

The bounded one-step cases now compose over a native run:

- `nstep_bounded_rep_indexed` — one `nstep` preserves the bounded
  representation for `address_step_indexed`, under head slack and a
  new-head window bound;
- `bounded_addr_run_rep` — induction over `nrun t`, carrying the same
  slack/bound hypotheses at every intermediate configuration;
- `lp_loop_init_native_run_rep` — instantiated at the constructed
  literal initial frame: the native run from `lp_nstate` of
  `lp_loop_init c K (S n) head` boundedly represents
  `address_run n address_step_indexed c`.

`loopframe_nstate_rep_bounded` is generalized to an arbitrary loop
counter.  The remaining gap to the unbounded claim is the physical
256-cell tape block.

## Bounded-run hypotheses discharged from ok_run (kernel-checked)

- `ok_run_run_bounds` — along an `ok_run` certificate, every visited
  configuration has its head offset in `(0,256)` and (before the last
  step) is active with state `< 23` and tape symbols `< 8`;
- `ok_run_head_slack` / `ok_run_new_head_bound` — the slack and
  new-head window hypotheses of `bounded_addr_run_rep`, discharged
  from `ok_run` (the move comparison uses the entry move range);
- `lp_loop_init_native_run_rep_ok` — the native bounded run from the
  literal initial frame now needs only the initial configuration
  bounds and `ok_run n c K = true`.

Remaining: extend the physical tape block past 256 cells.

## Concrete fixture native run (kernel-checked)

Instantiating `lp_loop_init_native_run_rep_ok` at the fixture
configuration gives `initial_native_run100_rep`: the native `nrun 100`
from `lp_nstate` of the literal initial frame boundedly represents
`address_run 100 address_step_indexed initial_address_config`.
`initial_native_run100_fields` projects the final native state/head/halt
as `2 / 166 / 0`.

## Embedded native source instantiation (kernel-checked)

For a non-halted left-infinite source `c0`, the embedded configuration
`embed_config (lic_native_init rows c0 Kw) 0` satisfies the initial
frame bounds:

- `lic_native_init_tape_lt8` — every embedded tape cell is `< 8`
  (buffer/prefix bits, separators, match marks and the encoded book
  rows);
- state `5` and not halted, via `cfg_ml_state`/`cfg_ml_halted`.

`lp_loop_init_native_run_rep_embed` instantiates the bounded native
run at this family: with `0 < Kw`, `Kw + 1 < 256` and
`ok_run n (embed_config ... ) Kw = true`, the native `nrun` from the
literal initial frame boundedly represents the address run.

## VM halting from the bounded literal run (kernel-checked)

- `vm_of_lp_loop_init` — the VM whose memory is the literal payload
  projection and whose `r2`/`r13` are the head offset and `1`;
- `vm_to_nstate_loop_init` — its `vm_to_nstate` is `lp_nstate` of the
  initial frame;
- `vm_of_loop_init_entry_ok` — it satisfies `entry_ok`;
- `vm_loop_init_halted` — if the address run halts at step `n` (with
  the `ok_run` certificate), then
  `nan16_vm_halted (vm_run n vm fixture_table fixture_table_base)`,
  via `vm_run_refines_fixture` and the bounded run representation;
- `vm_loop_init_halted_embed` — the same for the embedded
  `lic_native_init` source family.

## VM halting iff for the bounded literal run (kernel-checked)

- `lp_loop_init_bounded_run_rep` — the bounded native run from the
  literal initial frame, factored out;
- `vm_loop_init_address_halted` — VM halting reflects to the address
  run having halted;
- `vm_loop_init_halted_iff` — for a frame with an `ok_run`
  certificate, `vm_run` halting of `vm_of_lp_loop_init` is equivalent
  to the address run having halted;
- `vm_loop_init_halted_iff_embed` — the same for the embedded
  `lic_native_init` family.

## ok_run from Config runs (kernel-checked)

- `run1_address_step` — one address step is the with-form step;
- `ok_run_of_bisim_run` — if a bisimilar Config run has a non-halting
  entry at every step before `n` and the address head stays in the
  window, then `ok_run n c Kw = true`, by induction transporting the
  bisimulation, the entry and the head bounds through `step`;
- `ok_run_of_embed_run` — the embedded specialization used by the
  `lic_native_init` family.

## Concrete embedded VM halting (kernel-checked)

Computed certificates for the embedded always-right configuration at
window `128` (`vm_compute`):

- `always_right_ok_run_1/2/3/10/100/500/526` — `ok_run` certificates;
- `always_right_not_halted_526`, `always_right_halted_527`,
  `always_right_halted_1000` — the exact halting step is `527`
  (found by binary search: 500 clear, 515/523/525/526 not halted,
  527/531/562/625/750/1000 halted).

`vm_loop_init_halted_from_bounds` is the applicable halting form at
the halting step: it takes the slack/new-head bounds directly instead
of `ok_run` (which by definition excludes the halting entry).
Composing it at `527` gives `always_right_vm_halted_527`:
`vm_run 527` of the literal initial frame's VM halts, and
`always_right_native_run10_rep`/`..._run500_rep` give the bounded
native representations along the way.

## Head displacement bounds (kernel-checked)

- `address_run_head_displacement` — along any address run from a
  state/tape-bounded configuration, the head moves at most one cell
  per step, and every visited configuration is either halted or again
  state/tape bounded;
- `ok_run_of_embed_displacement` — for embedded configurations, the
  head-window hypotheses of `ok_run_of_embed_run` follow from
  displacement when `n < Kw` and `Kw + n + 1 < 256`;
- `ok_run_of_embed_lic_displacement` — the same for the
  `lic_native_init` family, using the embedded tape bound.

Remaining: entry-existence/non-halting facts for the Config run of the
embedded family, and extending the tape block past 256 cells.

## Config entry facts from address bounds (kernel-checked)

- `config_find_of_address_bounds` — for a Config whose embed run stays
  non-halted up to `n`, every step before `n` has a defined
  non-halting entry: state/symbol bounds come from displacement, the
  entry exists by the table index bound (`184`), and non-halting
  follows from the next configuration not being halted;
- `ok_run_of_embed_lic_displacement2` — the embedded
  `lic_native_init` family therefore gets `ok_run` from
  displacement bounds plus Config-run non-halting up to `n`.

## Minimal halting times (kernel-checked)

- `config_run_halted_succ` / `config_run_halted_add` /
  `config_run_not_halted_before` — once a Config run halts it stays
  halted, so non-halting at `n` implies non-halting at every `i <= n`;
- `bounded_exists_dec`, `minimal_witness_aux`, `minimal_witness` —
  constructive minimal witnesses for decidable nat predicates;
- `ok_run_of_embed_lic_not_halted` — `ok_run` for the embedded family
  from non-halting of the Config run at `n`;
- `embed_lic_exists_minimal_halted` — a halting source yields a window
  `Kw` and a minimal halting time `m` (`1 <= m <= Kw`) for
  `lic_native_init rows c0 Kw`, with no halting before `m`.

## VM halting at the minimal embedded halting time (kernel-checked)

`embed_vm_halted_of_minimal`: for the embedded `lic_native_init`
family, if the Config run first halts at step `m` (non-halted before),
`m <= Kw` and `Kw + m < 256`, then
`vm_run m (vm_of_lp_loop_init ...)` halts.  Slack comes from
displacement, the new-head bound at the halting step from the
successor head equation and the encoded move equality, and the final
halted flag through the zipper bisimulation.

## Literal VM coincides with canonical VM (kernel-checked)

- `embed_head_slack` / `embed_new_head_bound` — the bounded-run
  hypotheses for the embedded family, factored out;
- `vm_halted_lp_iff_canonical_embed` — at a minimal halting time
  `m <= Kw` with `Kw + m < 256`:
  ```coq
  nan16_vm_halted (vm_run m (vm_of_lp_loop_init embed Kw m Kw) ...) <->
  nan16_vm_halted (vm_run m (nan16_vm_of_addr Kw embed) ...)
  ```
  Both halt cells reduce through `nan16_vm_run_halt_cell` to the same
  bounded/full representation halt flag of the address run.

## Both VMs halt at minimal embedded times (kernel-checked)

- `embed_lic_both_vms_halted_of_minimal` — at a minimal halting time
  `m <= Kw` with `Kw + m < 256`, both the literal VM
  (`vm_of_lp_loop_init`) and the canonical VM (`nan16_vm_of_addr`)
  halt at `vm_run m`;
- `embed_lic_eventually_both_vms_halted` — a halting source therefore
  yields such a pair `(Kw, m)` whenever its minimal window satisfies
  the bound hypothesis.

## Canonical VM halting at 527 (kernel-checked)

- `always_right_canonical_halted_527` — the canonical
  `nan16_vm_of_addr 128` VM halts at `vm_run 527` for the embedded
  always-right configuration, via the full representation
  (`nan16_addr_run_rep`) with slack from `ok_run_run_bounds`;
- `always_right_both_vms_halted_527` — both the literal VM and the
  canonical VM halt at step 527 on the same embedded configuration.

## Width-parameterized tape windows (kernel-checked)

`MinskyNaN16LiteralTapeFrame.v` now has `WindowTapeW m c K W` and the
same preservation lemmas at arbitrary width (`W <= 256` today):
`WindowTapeW_of_WindowTape`, `WindowTapeW_mem_set_below`,
`WindowTapeW_write`, `body_mem0_windowW`, `body_halt_windowW`.
Extending the physical block only needs the layout-level change; the
window arguments are already width-generic.

## Arbitrary-width frame representation (kernel-checked)

`loopframe_nstate_rep_bounded` is generalized to any width
`W <= 256` with `head < W`: a `LoopFrame` at head `head` boundedly
represents its configuration at window width `W`.  All existing uses
instantiate `W = 256`.

## VM halting from actual head-position bounds (kernel-checked)

- `embed_new_head_bound2` — the new-head bound for the embedded
  family from actual head-position bounds
  (`0 < head_of ...` and `head_of ... + 1 < 256` at every visited
  configuration), replacing the displacement bound `Kw + m < 256`;
- `embed_vm_halted_of_head_bounds` — VM halting at a minimal halting
  time under those head-position bounds.

## Concrete head bounds at 527 (kernel-checked)

- `always_right_head_bound_527` — `head_of` bounds at step 527 by
  computation;
- `always_right_cfg_halted_527`,
  `always_right_cfg_not_halted_before` — Config-run halting facts via
  the bisimulation and `ok_run_run_bounds`;
- `always_right_vm_halted_527_v2` — the same VM halting conclusion
  through `embed_vm_halted_of_head_bounds`.

## Both VMs halt under head-position bounds (kernel-checked)

`embed_both_vms_halted_of_head_bounds`: at a minimal halting time
`m` for `lic_native_init rows c0 Kw`, if every visited head position
satisfies `0 < head_of ...` and `head_of ... + 1 < 256`, then both the
literal VM and the canonical `nan16_vm_of_addr` VM halt at `vm_run m`,
and the address run has halted.  This replaces the displacement
hypothesis `Kw + m < 256` with the actual head-position bounds.

## Existence form under head bounds (kernel-checked)

`embed_lic_eventually_both_vms_halted_headbounds`: a halting source
whose minimal window/head bounds hold yields a pair `(Kw, m)` where
both the literal VM and the canonical VM halt at `vm_run m` and the
address run has halted.

## Exact head displacement (kernel-checked)

- `left_empty_count i cfg` — counts, along `run i cfg`, the steps that
  move left from an empty left list (where the head displacement is
  not reflected in the left-list length);
- `embed_head_displacement_formula` — for `config_bisim cfg c`,
  `a_head (address_run i address_step_indexed c) - a_head c =
  len(left(run i cfg)) - len(left cfg) - left_empty_count i cfg`
  (in `Z`);
- `embed_head_le_left_length` — corollary for the embedded
  configuration: the embedded head displacement is at most
  `len(left(run i cfg))`.

Discharge of the head-position bounds for the `lic_native_init`
family still needs bounds on `len(left(run i cfg))` (and on
`left_empty_count`) along those runs.

## Head-position bounds from numeric conditions (kernel-checked)

- `embed_head_bounds_of_numconds` — for an embedded configuration
  satisfying the state/tape side conditions, `i <= m < Kw` and
  `Kw + m + 1 < 256` imply the head-position bounds at step `i`, via
  `address_run_head_displacement`;
- `lic_native_init_head_bounds_of_numconds` — the same for the
  `lic_native_init rows c0 Kw` family (state side condition from
  `cfg_ml_state`, tape side condition from
  `lic_native_init_tape_lt8`);
- `embed_both_vms_halted_of_numconds` and
  `embed_lic_eventually_both_vms_halted_numconds` — both-VM halting
  with the head-position hypothesis discharged by those numeric
  conditions on the minimal witness.

Longer concrete runs (e.g. always-right at step 527, where
`Kw + m + 1 < 256` fails) still use the computed head bounds.

## Head-position bounds from zipper left lengths (kernel-checked)

- `embed_head_bounds_of_lenbounds` — the head-position bounds at
  step `i` follow from the zipper-run facts
  `len(left cfg) < len(left(run i cfg)) - left_empty_count i cfg + Kw`
  and `len(left(run i cfg)) - left_empty_count i cfg + Kw <=
  254 + len(left cfg)`
  (via `embed_head_displacement_formula`);
- `embed_both_vms_halted_of_lenbounds` and
  `embed_lic_eventually_both_vms_halted_lenbounds` — both-VM halting
  with the head-position hypothesis discharged by those Config-run
  length/count conditions on the `lic_native_init` run.

- `left_empty_count_le` — `left_empty_count i cfg <= i` for every
  configuration.

- `head_of_bounds_to_Z` — nat head-position bounds convert to
  `1 <= a_head c + Kw <= 254` in `Z`;
- `always_right_lenbounds_to_527` — the corrected length/count
  conditions for always-right (`Kw = 128`) at every `i <= 527`, from
  the computed head bound at 527 and `ok_run_run_bounds` below it;
- `always_right_both_vms_halted_lenbounds` — both VMs halt for
  always-right via the length/count path.

These conditions are checkable directly on the zipper run
(`run i (lic_native_init rows c0 Kw)`), unlike the numeric
conditions (which fail for always-right at step 527).

## Unconditional displacement and zipper wander bounds (kernel-checked)

- `address_step_indexed_head_le`, `address_run_head_le` — the upper
  head-displacement bound (mirroring the existing lower bound
  `address_run_head_ge`), with no side conditions, via
  `find_entry_move_allowed`;
- `embed_head_bounds_of_numconds_uncond` and
  `lic_native_init_head_bounds_of_numconds_uncond` — the numeric
  head-position bounds without the state/tape side conditions;
- `embed_both_vms_halted_of_numconds_uncond` — both-VM halting under
  `m < Kw` and `Kw + m + 1 < 256` with no side conditions;
- `left_len_sub_count_bounds` — pure zipper-run wander bounds:
  `len(left cfg) - i <= len(left(run i cfg)) - left_empty_count i cfg
  <= len(left cfg) + i` (in `Z`);
- `left_length_run_bounds` — corollaries
  `len(left cfg) - i <= len(left(run i cfg)) <= len(left cfg) + 2i`;
- `embed_lic_eventually_both_vms_halted_numconds_uncond` — the
  existence form of the unconditional numeric discharge.

## Exact forward-clock simulation while running (kernel-checked)

`lic_forward_clock_encode_run_running`
(`MinskyLeftInfiniteClockRun.v`): while the source has not halted
and every lookup hits with `left_infinite_right_blocked = false`,
the zipper run for `n` source steps lands exactly on the encoding
of the resulting source configuration:

`run (lic_forward_clock rows n lo c) (encode_or_halt c)
 = lic_q5_encode lo (lic_lift_cfg (left_infinite_run n rows c)) …`.

This is the boundary-value half of the lic_head-wander bridge
(Track B1 in `formal/UNIVERSALITY_PLAN.md`); the remaining pieces
are the interior excursion bound (B2b) and the `N`-tape
parameterization (Track A).

- `cfg_ml_left_length`, `lic_q5_encode_left_length`,
  `lic_q5_encode_left_length_Z` — left length of encodings:
  `len(left(lic_q5_encode lo c rows tail)) =
  len(raw_buf c) + len(lic_state c) + len(raw_ptape_prefix c lo) + 2`,
  and in `Z`, under `lic_head c <= lic_R c` and `lo < lic_head c`,
  `len(lic_state c) + (lic_R c - lic_head c) + (lic_head c - lo) + 1`;
- `restore_clock_length_eq`, `book_return_rail_raw_length`,
  `book_q12_perform_right_clock_raw_eq`,
  `book_q13_perform_left_clock_raw_eq` — perform-clock length
  formulas (perform half of the interior excursion bound B2b);
- `matched_comparison_steps_le`, `direction_clock_eq`,
  `copy_all_clock_le` — locate-clock component bounds (matched
  comparison, direction, and copy-all clocks; the failure-scan
  clocks `book_failures_clock`/`book_mismatch_clock_gen` and the
  `book_steady_locate_q12_clock_gen` assembly remain);
- `book_marked_prefix_length`, `book_marked_prefix_length_le`,
  `book_mismatch_scan_gen_length`, `book_mismatch_clock_gen_exact`,
  `book_failure_clock_le`, `book_failures_clock_le`,
  `book_hit_clock_le` — lengths of the locate scan and clocks,
  with the telescoped failure clock bounded by
  `length steps * step_bound M P` under per-step size bounds `M`
  and a marked-prefix bound `P`;
- `tl_app_single_length`, `book_cycle_region_length` — the copy
  region length equals the marked prefix length;
- `book_steady_locate_q12_clock_gen_le` — the whole locate clock is
  bounded by `steady_bound (length steps) M P` under the same
  hypotheses;
- `list_tl_length_le`, `book_cycle_tags_length`,
  `lic_q5_{right,left}_hit_cost_le` — the complete per-step native
  costs bounded explicitly: `steady_bound (length steps) M P +`
  the perform clock (`3*(M+R0) + 2*(P+2M+3) + (R0+1+M) + 13`
  right, `4*(M+R0) + 2*(P+2M+3) + 15` left), with `R0` bounding
  `length (raw_buf c)`.  This is the per-step excursion constant
  `E` of the head-wander bridge.

## Tape-size parameterization (start, kernel-checked)

- `tape_hi_of N := tape_lo + N`, `str_lo_of N`, `image_len_of N`
  (`MinskyNaN16LiteralMachine.v`), with `tape_hi_of_256`,
  `str_lo_of_256`, `image_len_of_256`: the concrete layout is the
  `N = 256` instance;
- `MemP_wfN N m` (`MinskyNaN16LiteralMemory.v`), with
  `MemP_wfN_256 : MemP_wfN 256 m <-> MemP_wf m` and `MemP_wfN_tape`.
- `mem_getN`/`mem_setN` (`MinskyNaN16LiteralMachine.v`), with
  `mem_getN_256`/`mem_setN_256` compatibility, and
  `MemP_wfN_mem_setN`, `mem_getN_tape`, `mem_getN_mem_setN_tape`
  (`MinskyNaN16LiteralMemory.v`).
- `lset_word_neq`, `mem_getN_mem_setN_tape_neq`,
  `mem_getN_mem_setN_below_window`, `mem_getN_mem_setN_{eq,neq}`,
  `mem_getN_mem_setN_neq_all`, `mem_getN_high`
  (`MinskyNaN16LiteralMemory.v`)
  and `WindowTapeWN`, `WindowTapeWN_mem_set_below`,
  `WindowTapeWN_write` (`MinskyNaN16LiteralTapeFrame.v`) — the
  window lemmas at any width `W <= tn`;
- `lp_load_tapeN`, `window_tapeN`, `lp_load_windowN`
  (`MinskyNaN16LiteralLoader.v`) with `lp_load_tapeN_256`,
  `lp_load_windowN_256`, `MemP_wfN_lp_load_tapeN`,
  `Rlp_lp_load_windowN`, `mem_getN_tape`, `nth_window_tapeN`,
  `lp_load_windowN_tape`.
- `win_mem_at`, `lp_load_windowN_window` (`MinskyNaN16LiteralLoader.v`)
  — the loaded N-window realizes the address tape at every in-window
  position.
- `lp_nstateN` with `lp_nstateN_256`, and
  `nstate_window_rep_boundedN` with
  `nstate_window_rep_boundedN_256` and
  `nstate_window_rep_boundedN_read` (`MinskyNaN16LiteralLoopRep.v`) —
  the loop-cone bounded representation over `mem_getN`.
- `mem_getN_below` and `loopframe_nstate_rep_boundedN`
  (`MinskyNaN16LiteralLoopRep.v`) — frame data plus a `WindowTapeWN`
  hypothesis yields the `N` bounded representation, at any width
  `W <= tn`.
- `mem_getN_tape_eq`, `WindowTapeWN_of_WindowTape`,
  `WindowTape_of_WindowTapeWN` (`MinskyNaN16LiteralTapeFrame.v`) —
  the concrete and `N` window predicates agree on the first 256
  cells, so existing 256-width proofs feed the `N` machinery.
- `body_mem0_read{100,101,tape,other}N`, `halt_mem_read{102,other}N`,
  `body_mem0_payload{100,101,tape,other}N`, `halt_mem_payload102N`,
  `body_mem0_payload{tape,100}_autoN`,
  `body_mem0_payload101_{head,pred,succ}N`
  (`MinskyNaN16LiteralTapeWindow.v`) — the block reads of the
  `N` body update, with the tape/string offsets and the
  `image_len_of tn` bound.
- `lp_execN`, `lp_stepN`, `lp_runN`, `lp_run_succN` with the register
  and memory projections (`MinskyNaN16LiteralExecN.v`) — the executor
  semantics at tape size `tn`.
- `StepInvN`, `SIN_*`, `StepInvN_256`, the `SP1N`..`SP11N` tower and
  `step_prelude_runN` (`MinskyNaN16LiteralStepPrelude.v`,
  `MinskyNaN16LiteralStepPreludeN.v`) — the pc 36..47 prelude
  replayed over `lp_execN`.
- `ScanGInvN`, `SGIN_*`, `ScanGInvN_256`, the `ScanG1`..`ScanG9`
  invariant-dependent lemmas with their step and run identities,
  the `SG1`..`SG5` hit branch, `ScanG_search_from_runN`, and the
  `SG3` register facts
  (`MinskyNaN16LiteralScanGenericN.v`), `lp_run_safeN` with the
  `ScanG*_safeN` certificates (`MinskyNaN16LiteralRunSafeN.v`), and
  `ActionInvN` with its projections and `ActionInvN_256`
  (`MinskyNaN16LiteralActionPreludeN.v`) bridged by
  `PreludeFrameInvN`/`SG3_ActionInvN`, with the `A1N`..`A6N` prelude,
  its step identities and `action_prelude_runN`, the `DL`/`DR`/`DM`
  move stages, the `WriteInvN` writeback (`W1`..`W7`, `WH1`..`WH3`) with
  their run lemmas, and the six search-move compositions with
  `BodyPostN` - the scan head and the action prelude at tape size `tn`,
  with the register-only stages shared.
- `BodyMemN`, `body_run_leftN`/`body_run_sameN`/`body_run_rightN`,
  `body_run_genericN`, `MemP_wf_BodyMemN`, the `BodyMem` read/payload/
  window/table projections (`BodyMem_payload_otherN`,
  `BodyMem_read_otherN`, `BodyMem_padN`, `BodyMem_payload{99,100,101,
  102,103}N`, `BodyMem_windowWN`, `BodyMem_tableN`), and
  `body_step_memoryN` (`MinskyNaN16LiteralBodyStepN.v`) - the complete
  N body step and its memory projections.
- `LPInstrSideN` with its side-condition lemmas, `lp_run_safeN`,
  `lp_run_one_step_eqN`, `lp_run_safe_appendN` and
  `lp_run_safe_tailN` (`MinskyNaN16LiteralRunSafeN.v`); the
  action/writeback safety tower (`action_prelude_safeN`,
  `action_move{0,1,2}_safeN`, `writeback_halt{0,1}_safeN`,
  `MinskyNaN16LiteralActionSafeN.v`), the scan search/move safety tower
  (`ScanG_search_safeN`, `ScanG_move{0,1,2}_halt{0,1}_safeN`,
  `MinskyNaN16LiteralScanSafeN.v`), the step-prelude safety tower
  (`step_prelude_safeN`, `MinskyNaN16LiteralStepSafeN.v`), and
  `body_move{0,1,2}_halt{0,1}_safeN`, `body_run_safe_genericN`,
  `body_run_generic_fullN` (`MinskyNaN16LiteralBodySafeN.v`) - the full
  body safety certificate at tape size `tn`.
- `AtCounterN`, `SubStateN`, `TestStateN`, `CallStateN`, `AtCallTN`,
  the `loop_sub_jmp_{zero,succ}N`/`loop_call_runN` control lemmas
  (`MinskyNaN16LiteralLoopControlN.v`), `LoopFrameN` and
  `body_iter_runN` (`MinskyNaN16LiteralLoopFrameN.v`),
  `body_iter_run_zipN`/`body_iter_run_zip_indexedN`
  (`MinskyNaN16LiteralLoopStepN.v`), `HaltedFrameN` and
  `halted_iter_runN` (`MinskyNaN16LiteralLoopHaltN.v`), `head_okN`/
  `ok_runN`, `body_iters_runN` and the `tn = 256` initial/exit
  certificates (`MinskyNaN16LiteralLoopIterN.v`), and
  `body_step_memory_fullN`, `body_iter_run_safeN`,
  `body_iters_run_safeN`, `body_run100_safeN`
  (`MinskyNaN16LiteralLoopSafeN.v`) - the complete N loop layer.
- `loopframe_nstate_rep_boundedNN` and
  `body_iters_run_bounded_repN` (`MinskyNaN16LiteralLoopRepN.v`) - the
  N loop-frame bounded native representation bridge; the
  `RlpN`/`lp_mem_atN`/`lp_to_LStateN`/`vm_of_lpN` executor relation
  with `RlpN_256_iff` and `RlpN_lp_reset`
  (`MinskyNaN16LiteralBridgeN.v`); the full N instruction refinement
  tower `lp_execN_{MOVI,HALT,PUTC,RET,LD,CALL,CMP,JMP,RETP,SHR,ADD,
  SUB,SHL,BOOL8_255,ST}_refines`, `lp_execN_instr_refines`,
  `lp_execN_reg_length`, `lp_execN_mem_wf`, and `lp_run_refinesN`
  (`MinskyNaN16LiteralStepBridgeN.v`); the `tn = 256` executor and
  safety compatibility lemmas `lp_execN_256`/`lp_stepN_256`/
  `lp_runN_256` (`MinskyNaN16LiteralCompatExecN.v`) and
  `LPInstrSideN_256_iff`/`lp_run_safeN_256_iff`
  (`MinskyNaN16LiteralCompatN.v`); the parameterized image builder
  `image_of_tape`/`literal_image_of`/`mem_of_tape` with
  `image_of_tape_length`, `MemP_wfN_mem_of_tape`,
  `mem_getN_mem_of_tape`, `image_of_tape_256` and
  `mem_get_image_of_tape_256` (`MinskyNaN16LiteralImageN.v`); the
  loader/image agreement and [N] bounded-window bridge
  `lp_load_windowN_mem_get_image`, `RlpN_lp_load_windowN`,
  `bounded_window_bridgeN`, `bounded_window_halted_bridgeN` and
  `bounded_window_halts_iffN` (`MinskyNaN16LiteralLoaderN.v`); the
  initial loop state `lp_loop_initN`, its control-cell/table/window
  projections, `vm_of_lp_loop_initN`, `vm_of_loop_init_entry_okN`,
  `lp_loop_init_repN`, `lp_loop_init_loopframeN`,
  `lp_loop_init_run_bounded_repN`, the code/pad/register lemmas
  (`CodeOKmN_lp_loop_init_memN`, `lp_loop_init_memN_payload103`,
  `lp_loop_init_memN_pad`, `lp_loop_init_regsN_*`) and
  `lp_loop_initN_256` (`MinskyNaN16LiteralLoopInitN.v`); and the N
  head-bound/wander
  assembly `ok_runN_run_bounds`, `ok_runN_head_slack`,
  `ok_runN_new_head_bound`, `ok_runN_of_bisim_run`,
  `vm_loop_init_halted_from_boundsN`,
  `embed_new_head_bound2N`, `embed_vm_halted_of_head_boundsN`,
  `embed_both_vms_halted_of_head_boundsN`, the numeric discharge
  `embed_head_bounds_of_numcondsN`/`lic_native_init_head_bounds_of_numcondsN`/
  `embed_both_vms_halted_of_numcondsN`/`embed_lic_eventually_both_vms_halted_numcondsN`,
  and the left-length discharge `embed_head_bounds_of_lenboundsN`/
  `embed_both_vms_halted_of_lenboundsN` (`MinskyNaN16LiteralWanderN.v`),
  together with the unconditional left-length wander discharge
  `embed_head_bounds_of_wanderN`,
  `embed_both_vms_halted_of_wanderN` and
  `embed_lic_eventually_both_vms_halted_wanderN`; the split-bound
  assembly `embed_new_head_bound2N_split`,
  `embed_vm_halted_of_head_boundsN_split`,
  `embed_both_vms_halted_of_head_boundsN_split`, the lower/upper
  wander lemmas `embed_head_lower_of_wanderN`/`embed_head_upper_of_wanderN`,
  the non-strict-window discharge
  `embed_both_vms_halted_of_wander_uncondN` and its existence form
  `embed_lic_eventually_both_vms_halted_wander_uncondN` (choosing
  `tn = Kw + m + 2`), the unconditional canonical-VM/address halting
  theorems `embed_canonical_halted_of_wander_uncondN` and
  `embed_lic_eventually_canonical_halted_wander_uncondN`, plus the
  concrete `N = 512` always-right
  both-VM halting witness `always_right_both_vms_halted_512N`; and the
  existence forms
  `embed_lic_eventually_both_vms_halted_headboundsN` and
  `embed_lic_eventually_both_vms_halted_lenboundsN`; the image-level
  capstone `image_loop_memN`, `literal_vm_of_imageN`,
  `literal_vm_of_imageN_eq`, `lp_loop_initN_mem_read_image`,
  `tape_cells_of`/`image_of_source`,
  `literal_vm_of_imageN_mem_read_source`,
  `literal_vm_of_imageN_mem_read` and the control-cell
  characterization lemmas `literal_vm_of_imageN_mem_{100,101,102,103}`,
  `nan0s_unified_image_canonical_universalityN`,
  `nan0s_unified_image_universality_head_boundsN`,
  `nan0s_unified_image_universality_wander_uncondN`,
  `nan0s_unified_image_universality_wander_iffN`,
  `lic_small_window_halting`, `lic_small_window_halting_source`,
  `nan0s_unified_image_small_window_iffN`,
  `lic_head_window_halting`, `lic_small_window_halting_head_window`,
  `nan0s_unified_image_universality_head_windowN`,
  `always_right_infinite_ok`, `always_right_head_window_halting`,
  `always_right_image_halting_from_head_window`, and the concrete
  `N = 512` image/literal-executor certificates
  `always_right_ok_runN_512_526`,
  `always_right_image_halting_512N`,
  `always_right_image_mem_512` and
  `always_right_lp_runN_512_rep`
  (`MinskyNaN16LiteralUnifiedN.v`); the parameterized builder gate
  in `check_nan16_literal_image.py` (concrete `N = 256` reproduction,
  a synthetic `N = 512` image hash, unified N capstone declaration
  checks, and pinned little-endian byte-image length/hash); the N
  capstone theorems
  `fixture_bridge_and_finalN` and `fixture_lp_run_refinesN`
  (`MinskyNaN16LiteralCapstoneN.v`); and the Track D foundation
  `flat_wordsN`, `flat_getN_mem_getN`, `flat_wordsN_mem_setN`,
  `host_flat`, `host_flat_mem_getN`, `host_flat_mem_setN`,
  `pack_word_le`, `unpack_word_le`, `unpack_pack_word_le`,
  `flat_bytes`, `flat_bytes_length`, `ByteMem`, `byte_at`,
  `read64_le`, `write64_le`, `read64_le_flat_bytes`,
  `read64_le_write64_le`, `write64_le_flat_bytes_lset`,
  `X86State`, `x86_load64`, `x86_store64`,
  `read64_le_flat_mem_getN`, `x86_load64_mem_getN` and
  `x86_store64_mem_flat_words`
  (`MinskyNaN16LiteralFlatMemory.v`), which fix the flat word-memory
  layout, little-endian 64-bit byte packing, aligned byte-addressed
  64-bit load/store round trips, and word-level x86-64 load/store
  refinement over `MemP`; and the Track D arithmetic/branch fragment
  `x86_reg32`, `x86_pred_holds`, `x86_movi`, `x86_mov`, `x86_add32`,
  `x86_sub32`, `x86_cmp32`, `x86_shl32`, `x86_shr32`, `x86_jmp`,
  `x86_jcc`, `x86_call`, `x86_ret`, `x86_retp`, `x86_halt` with
  agreement lemmas `x86_add32_matches_lp_add`, `x86_add32_pack_k`,
  `x86_sub32_matches_lp_sub`, `x86_sub32_pack_k`,
  `x86_cmp32_matches_lp_cmp`, `x86_cmp32_pack_k`,
  `x86_shl32_matches_lp_shl`, `x86_shr32_matches_lp_shr`,
  `x86_pred_holds_matches_pack_k`, `x86_jcc_matches_lp_jmp`,
  `x86_call_matches_lp_call`, `x86_ret_matches_lp_ret`,
  `x86_retp_matches_lp_retp`, `x86_halt_matches_lp_halt` and
  `to_nat_x86_word_byte_addr` (`MinskyNaN16LiteralX86.v`); and the
  core literal-step refinement relation `x86_repN`, the generic update
  lemmas `x86_repN_set_reg_step`, `x86_repN_alu_step`,
  `x86_repN_cmp_step`, `x86_repN_jcc_step`, `x86_repN_call_step`,
  `x86_repN_ret_step`, `x86_repN_retp_step`, `x86_repN_halt_step`, the
  dispatcher `x86_exec_core`, and the instruction theorems
  `x86_repN_MOVI`, `x86_repN_CMP`, `x86_repN_JMP`, `x86_repN_ADD`,
  `x86_repN_SUB`, `x86_repN_SHL`, `x86_repN_SHR`, `x86_repN_CALL`,
  `x86_repN_RET`, `x86_repN_RETP`, `x86_repN_HALT`,
  `x86_repN_LD`, `x86_repN_ST`, `x86_repN_BOOL8`, `x86_repN_PUTC`,
  the side-condition predicate `x86_step_side`, the combined dispatcher
  theorem `x86_exec_core_refines`, the fetch block `x86_step_block`,
  the finite-run model `x86_run_block`, the run side predicate
  `x86_run_side`, `x86_run_block_refines`,
  `x86_run_block_halted` and `x86_run_block_halted_iff`
  (`MinskyNaN16LiteralX86Refine.v`); and the output correspondence
  `lp_out_chars`, `x86_out_char`, `x86_ins_trace`, `x86_run_trace`,
  `lp_out_execN_chars`, `x86_run_trace_refines` and
  `x86_run_trace_from_empty` (`MinskyNaN16LiteralX86Output.v`); and the
  safety-to-x86 bridge `x86_step_extra`, `x86_run_extra`,
  `x86_step_side_of_LPInstrSideN`, `lp_run_safeN_to_x86_run_side`,
  `x86_run_block_refines_of_safeN`, `x86_run_trace_refines_of_safeN`
  and `x86_run_block_halted_iff_of_safeN`
  (`MinskyNaN16LiteralX86SafeBridge.v`).

This is Track A (tickets A1/A2 and the semantics migration) of
`formal/UNIVERSALITY_PLAN.md`; the N layer now covers the executor,
prelude, scan/action macros, body, safety certificates, the pc-32 loop,
the full step refinement bridge, the parameterized image builder, the
bounded-window loader bridge, the initial loop state, the N
head-bound/wander discharges and the concrete `N = 512` witness.  The
Track C builder gate now checks both the concrete `N = 256` image and
a synthetic `N = 512` image.  Track D has started with the flat
word-memory and byte-packing bridge: five-block `MemP` reads/writes
agree pointwise with word-addressed host memory, little-endian 64-bit
packing round-trips modulo `2^64`, aligned byte-addressed
`read64_le`/`write64_le` operations reconstruct and update flat words,
and the `X86State` load/store instructions refine
`mem_getN`/`mem_setN`.  The x86 arithmetic, predicate and control-flow
fragment (`MOVI/MOV/ADD/SUB/CMP/SHL/SHR/JMP/JCC/CALL/RET/RETP/HALT`) is
now defined and proved to agree with the literal helpers on bounded
32-bit operands, and all 15 literal instruction forms have
representation-preserving x86 refinement theorems under `x86_repN`
(including `LD`, `ST`, `BOOL.8` and output-ignored `PUTC`), together
with the combined dispatcher theorem `x86_exec_core_refines` and the
finite-run fetch refinement `x86_run_block_refines` with its halting
equivalence `x86_run_block_halted_iff`.  Literal-image universality is
also stated with the explicit source-side small-window predicate
`lic_small_window_halting` (via
`nan0s_unified_image_small_window_iffN`) and the wider head-window
predicate `lic_head_window_halting` (via
`nan0s_unified_image_universality_head_windowN`) instead of a global
32-bit window hypothesis; every small-window witness yields a
head-window witness, and `always_right` is certified directly by
`always_right_image_halting_from_head_window`.  A second concrete source
class, the immediate right-boundary start `p1_start` with row
`p1_row`, is certified in `MinskyNaN16LiteralUnifiedP1.v`: the forward
clock computes a native halt (`p1_native_halted`), yielding
`lic_small_window_halting_p1`, `lic_head_window_halting_p1`, the literal
image halting witness `p1_image_halting`, and the three-way VM/address
witness `p1_head_window_image_halting`.  The generic packaging lemmas
`lic_small_window_halting_of_native_halt`,
`lic_head_window_halting_of_native_halt`,
`image_halting_of_native_halt` and
`head_window_image_halting_of_native_halt` reduce any further instance
to a concrete native halt equation plus a clock bound, and the
elementary source-halting closure rules live in
`MinskyLeftInfiniteClasses.v`.  A third source class, the two-row
program `p1r_rows` started at `p1r_start` (two running right hits then a
blocked boundary), is certified in
`MinskyNaN16LiteralUnifiedP1R.v` with clock bound `2^20`:
`lic_small_window_halting_p1r`, `lic_head_window_halting_p1r`,
`p1r_image_halting` and `p1r_head_window_image_halting`.  A fourth
source class, the immediate lookup-failure start `p1f_start` on
`p1r_rows`, is certified in `MinskyNaN16LiteralUnifiedP1F.v` with clock
bound `2^20`: `lic_small_window_halting_p1f`,
`lic_head_window_halting_p1f`, `p1f_image_halting` and
`p1f_head_window_image_halting`.  A fifth source class, the three-right
boundary start `p1r3_start` on `p1r_rows`, is certified in
`MinskyNaN16LiteralUnifiedP1R3.v` with clock bound `2^20`:
`lic_small_window_halting_p1r3`, `lic_head_window_halting_p1r3`,
`p1r3_image_halting` and `p1r3_head_window_image_halting`.
`MinskyNaN16LiteralUnifiedP1RFam.v` generalizes this to every right
boundary `R`: `p1r_fam_start R` on `p1r_rows` satisfies
`p1r_R_eventually_halts` (for all `R`), with clock-bound family
theorems `lic_small_window_halting_p1r_family` and
`lic_head_window_halting_p1r_family`, plus conditional image witnesses
`p1r_R_image_halting_of_clock` and
`p1r_R_head_window_image_halting_of_clock`.
`MinskyNaN16LiteralUnifiedP1FFam.v`
similarly proves the lookup-failure family `p1f_shift_start R` on
`p1r_rows`: `p1f_R_eventually_halts` for every `R`, with
`lic_small_window_halting_p1f_family` and
`lic_head_window_halting_p1f_family` under the 32-bit clock condition;
since the lookup-failure clock is independent of `R`, the module also
proves unconditional `lic_small_window_halting_p1f_all`,
`lic_head_window_halting_p1f_all`, `p1f_R_image_halting` and
`p1f_R_head_window_image_halting` for every boundary `R`.
A sixth concrete source class, the left-moving row `p1l_row` with
state transition to an unmatched [true] state, is certified in
`MinskyNaN16LiteralUnifiedP1L.v`: `p1l_R_eventually_halts` for every
right boundary `R`, conditional window and image families
(`p1l_R_image_halting_of_clock`,
`p1l_R_head_window_image_halting_of_clock`), and the concrete
`p1l_start` (`R = 0`) witnesses `lic_small_window_halting_p1l`,
`lic_head_window_halting_p1l`, `p1l_image_halting` and
`p1l_head_window_image_halting`.  A seventh source class, the
right-moving lookup-failure family `p1rf_start_R` on `[p1_row]`, is
certified in `MinskyNaN16LiteralUnifiedP1RF.v`:
`p1rf_R_eventually_halts` for every boundary `R`, conditional window
families, and the concrete `R = 1` instance
(`lic_small_window_halting_p1rf`, `lic_head_window_halting_p1rf`,
`p1rf_image_halting` and `p1rf_head_window_image_halting`).
An eighth concrete source class, the write-true row `p1w_row` on
`p1w_rows` with two running right moves before the blocked boundary at
`R = 2`, is certified in `MinskyNaN16LiteralUnifiedP1W.v`:
`p1w_step_halted`, `p1w_source_halting`,
`lic_small_window_halting_p1w`, `lic_head_window_halting_p1w`,
`p1w_image_halting` and `p1w_head_window_image_halting`.  Its tape
writes are non-blank (`wr_write = true`).  `MinskyNaN16LiteralUnifiedP1WFam.v`
generalizes write-true right runs to arbitrary right boundary `R`:
`p1w_cfg_rel` records the blankity of cells at/right of the head,
`p1w_rel_run_halted` and `p1w_R_eventually_halts` prove halting for
every `R`, and `lic_small_window_halting_p1w_family` /
`lic_head_window_halting_p1w_family` package the window witnesses
under the 32-bit clock condition, with
`p1w_R_image_halting_of_clock` and
`p1w_R_head_window_image_halting_of_clock` giving the conditional
literal-image/head-window witnesses.  A ninth concrete source
class at state width two, the immediate-boundary row `p2_row` on
`p2_rows` started at `p2_start`, is certified in
`MinskyNaN16LiteralUnifiedP2.v`: `p2_step_halted`,
`p2_source_halting`, `lic_small_window_halting_p2`,
`lic_head_window_halting_p2`, `p2_image_halting` and
`p2_head_window_image_halting`.  A tenth concrete source class at width
two, `p2s_start`, starts at head 0 with boundary `R = 1`, takes one
legal running right step into `[true; false]`, and then halts by lookup
failure on step two in `MinskyNaN16LiteralUnifiedP2S.v`:
`p2s_step_halted`, `p2s_source_halting`, `p2s_native_halted`,
`lic_small_window_halting_p2s`, `lic_head_window_halting_p2s`,
`p2s_image_halting` and `p2s_head_window_image_halting`.
The x86 output trace
refinement `x86_run_trace_refines` records the exact `PUTC` characters
appended to `lp_out`.  The safety bridge turns `lp_run_safeN` plus the
explicit fetch/address/64-bit-extra predicate `x86_run_extra` into
`x86_run_side`, yielding x86 block, output and halting refinements
directly from existing literal safety certificates.  The 64-bit word
bound `nan_mkwordN_lt_two64` (`MinskyNaN16LiteralWordBounds.v`), the
initial state embedding `x86_state_of_lp` with
`x86_repN_state_of_lp` (`MinskyNaN16LiteralX86Initial.v`), the
memory-word/register invariant tower (`MemP_words_lt64N`,
`LPRegsBoundedN`, `LPReadyN`), and an address-free load refinement
(`x86_repN_LD_any`, `read64_le_flat_mem_getN_all`,
`x86_step_side_weak`, `x86_run_side_weak`,
`x86_run_block_refines_weak`, `x86_run_trace_refines_weak`) are proved
in `MinskyNaN16LiteralX86Invariants.v`; safe runs from `LPReadyN` states
therefore refine without any extra fetch or load-address hypothesis
(`x86_run_block_refines_of_ready_safeN`,
`x86_run_trace_refines_of_ready_safeN`, and the halting corollaries).
`MinskyNaN16LiteralX86Concrete.v` discharges `LPReadyN` for the actual
loop-entry state `lp_loop_initN` (including `LPReadyN_lp_loop_initN`),
and packages the resulting x86 block refinement and the bounded-loop
corollary `lp_loop_init_run_bounded_x86_repN`;
`MinskyNaN16LiteralX86AlwaysRight.v` specializes this to the concrete
526-iteration `N = 512` always-right body run, including the projected
final x86 state (`always_right_x86_body_run_state`) and the exact
output trace `always_right_x86_body_run_trace` (the literal output
equals the sequenced x86 `PUTC` trace).  The little-endian
64-bit image is also pinned as a 34928-byte binary artifact
(`formal/utm/data/mth_minsky_test.le64.bin`) and checked for length,
hash, byte equality and word round-trip in
`check_nan16_literal_image.py`.  `MinskyNaN16LiteralX86FullRun.v`
closes the concrete loop-exit/puts tail in the word-level x86 block
model: from `lp_reset`, `x86_run_block 21025` reaches the halted state
at pc 28 (`fixture_x86_full_run_halted`, `fixture_x86_full_run_pc`),
leaves `r1 = 4357` (`fixture_x86_full_run_r1`) and emits exactly the
PASS output characters (`fixture_x86_full_run_trace`), packaged as
`fixture_x86_full_run_final`.  `MinskyNaN16LiteralX64FullRun.v` also
discharges the byte-level extra bounds for this run with the boolean
checker `x64_run_extra_check` (`fixture_x64_run_extra_check`,
`fixture_x64_run_extra`), yielding a concrete full halted byte-state
run: `fixture_x64_driver_run_rep`, `fixture_x64_driver_run_halted`,
`fixture_x64_driver_run_pc`, `fixture_x64_driver_run_out` and
`fixture_x64_driver_run_final` show that running the encoded-block
driver from the constructed initial full state for 21,025 steps remains
`Z64FullRep`-related to the literal final state, halts at pc 28 and
carries exactly the PASS output string.  `MinskyNaN16LiteralX86Fetch.v`
adds the encoded-block byte fetch/decode certificate:
`x64_block_bytes_decode`, `x64_program_flat_bytes` with the fixture
instance `fixture_x64_prog_flat_bytes`, the well-formedness checker
`x64_wf_bool` and `fixture_x64_prog_blocks_wf`, the per-step fetch fact
`x64_fetch_block_decode`, the trace predicate `x64_byte_run_trace`,
`x64_byte_run_trace_of_prog`,
`x64_driver_run_refines_with_byte_fetch` and
`fixture_x64_driver_run_with_byte_fetch`.  The remaining universality
work is proving further concrete source classes admit a head-window or
small-window halting witness and connecting the block-level byte model
to a dynamic linear x86 hardware loop carrying the guest control-flow
frame; the canonical VM/address halting form is already unconditional.

## Remaining work

- The concrete setup is now closed (`lp_run_setup`, `first_body_run`,
  `fixture_run100`).
- The return to pc 7 is now closed (`ret_to_main`, `loop_exit_to_main`,
  `fixture_run100_pc7`).
- The first state comparison is now closed (`selftest_state_check`).
- The pc 11 head comparison is now closed (`selftest_head_check`).
- The pc 15..17 setup is now closed (`selftest_loop_entry`).
- The 73-cell equality certificate is now closed
  (`selftest_cells_ok_final`, `frame_cell_eq`).
- The comparison half and its register frame are closed
  (`cell_compare_step`, `C4_regN_other`).
- The arithmetic/back-edge half and both concrete iterations are closed
  (`cell_arith_iter`, `cell_arith_last`, `cell_iter`, `cell_last`).
- The full 73-cell loop is closed (`cell_loop_all`).
- Instantiate `cell_loop_all` on the pc18 setup state, then connect the
  pc-26 state to the puts block and derive the PASS output.
- The one-step zipper bridge is now closed
  (`body_iter_run_zip`, `body_iter_run_zip_indexed`).
- Instantiate the run100 loop with the strengthened invariant and
  lift the run theorem to the universality statement.
- The body-free halted path is now closed (`halted_iter_run`).
- The bounded-window halting bridge and its unconditional 381/390-step
  corollaries are closed.
- The explicit 32-bit x86 window audit is in
  `MinskyNaN16LiteralX64Bit32Audit.v`: `X64Window32 tn Kw m` packages the
  source-window bounds (`Kw < 2^32`, `Kw + m + 1 < tn`,
  `tape_lo + tn <= 2^32`) and derives `S m < 2^32`, `LPReadyN` of the
  embedded loop initial state, 32-bit register bounds, and the
  small-window triple (`x64_window32_triple`).
  `MinskyNaN16LiteralX64Bit32Bridge.v` proves
  `lic_x64_window_halting_window32_iff` (the source window predicate is
  exactly existence of a 32-bit window `tn, Kw, m`) and restates the
  reference-augmented universality theorem with `X64Window32` as the
  explicit per-run contract
  (`nan0s_unified_image_x64_reference_window32_iffN`).
  `MinskyNaN16LiteralX64ControlStep.v` proves the one-step concrete
  control simulation `ctrl_step_sim`: a `CtrlInv` state either halts
  (`HALT`) or reaches an abstract `abs_step` successor with the matching
  pc, return stack, link register, known flags and register-3 class.
  `MinskyNaN16LiteralX64ControlRun.v` supplies the embedded initial
  `CtrlInv` and inducts over `lp_run_safeN` to derive both the
  coupled-hardware and known-flag shadow residuals for arbitrary safe
  runs (`x64_embedded_loop_residuals`).  The only remaining dynamic
  32-bit address obligation is now closed too:
  `MinskyNaN16LiteralX64AddressResidual.v` proves that on the finite
  control automaton register 7 is only written by `SHL 7 8 3` and
  `ADD 7 7 5`, remains a multiple of eight, and at the single `ADD` site
  register 5 is 104, giving
  `x64_run_extra_residual_embedded` for every safe embedded run.
  Finally `MinskyNaN16LiteralX64Unconditional.v` removes all residual
  premises from the reference universality theorem:
  `x64_embedded_full_check_unconditional` proves the full checker bit
  from a safe halted embedded run, and
  `nan0s_unified_image_x64_reference_full_iffN` states the
  windowed source equivalence with no per-run checker contract.
  `MinskyNaN16LiteralX64BinaryDirect.v` now constructs
  `X64BinaryHaltRunN` and `X64ReferenceHaltedRunN` directly from native
  halting and head bounds, without any boolean
  `x64_run_extra_halted_check` premise
  (`x64_binary_halt_of_native_head_bounds`,
  `x64_reference_halted_of_native_head_bounds`).
  `MinskyNaN16LiteralX64FamilyDirect.v` supplies checker-free direct
  variants of every parameterized family wrapper and reference witness
  (`p1f_R`, `p1r_R`, `p1w_R`, `p2r_R`, `p3r_R`, `pwr_R`, `pwl`), plus
  a checker-free `p1f_r2_x64_reference_halted_direct`.
  `MinskyNaN16LiteralX64ReferenceBinary.v` proves that every
  `X64BinaryHaltRunN` witness automatically yields a
  `X64ReferenceHaltedRunN` witness
  (`X64ReferenceHaltedRunN_of_binary_halt`,
  `X64ReferenceHaltedRunN_iff_binary_halt`), derives the unconditional
  binary-halting window equivalence
  `nan0s_unified_image_x64_binary_halt_full_iffN`, and lifts all 29
  existing concrete family binary witnesses (`refbin_p1` through
  `refbin_p3r`, including `refbin_p1f_r2`, `refbin_p1f_r3`,
  `refbin_p1r_r2/r3`, `refbin_p1w_r0/r1/r2`, and the pwl/pwr width
  instances) to reference-augmented certificates.
  `MinskyNaN16LiteralX64HeadWindow.v` replaces the conservative
  small-window arithmetic bound by actual head-window bounds:
  `lic_x64_head_window_halting` and `X64HeadReferenceHaltedRunN` use
  the real tape window `tn` with `tape_lo + tn <= 2^32` and per-step
  head-position bounds; `lic_x64_window_to_head_window` embeds the old
  small-window class, `X64HeadReferenceHaltedRunN_to_source_halt`
  reflects it to source halting, and
  `nan0s_unified_image_x64_head_window_reference_iffN` proves the
  reference-augmented equivalence on this broader physical-window class.
  `MinskyNaN16LiteralX64ClockWindow.v` removes the remaining
  [m <= Kw] guard by replacing it with the semantic bounded-clock
  condition [m <= lic_bounded_clock ... Kw ...]:
  `lic_x64_clock_window_halting` and `X64ClockReferenceHaltedRunN` keep
  only the explicit 32-bit counter bound `S m < 2^32`, the address-window
  bound `tape_lo + tn <= 2^32`, the head-position bounds and the clock
  horizon; `lic_x64_head_window_to_clock_window` embeds the old class,
  `X64ClockReferenceHaltedRunN_to_source_halt` reflects it using
  `lic_lifted_native_halt_to_source`, and
  `nan0s_unified_image_x64_clock_window_reference_iffN` proves the
  reference-augmented equivalence on this still broader class.  The
  explicit `Kw < 2^32` field is no longer assumed by this class:
  `x64_clock_window_Kw_lt` derives it from the actual head-window upper
  bound at step 0 and `tape_lo + tn <= 2^32`; likewise the initial
  source nonhalting premise is derived from the witness through
  `lic_x64_clock_window_halting_not_halted` and
  `X64ClockReferenceHaltedRunN_not_halted`.
  `MinskyNaN16LiteralX64AlwaysRightClock.v` witnesses the broadened
  class at the canonical always-right source beyond the old `m <= Kw`
  regime: `always_right_x64_reference_certificate` packages its
  concrete checked reference run, `always_right_clock_window_halting`
  derives the semantic bounded-clock condition by evaluation, and
  `always_right_x64_clock_reference_halted` instantiates the
  reference-augmented clock-window equivalence at `p = 0`.
  `X64ClockReferenceHaltedRunN_of_reference` shows that every
  reference certificate with the source invariants lifts into the
  clock-window class, and `MinskyNaN16LiteralX64ClockFamily.v` exposes
  checker-free clock-window wrappers for all parameterized families and
  `p1f_r2` via that conversion.
  `MinskyNaN16LiteralX64SourceClock.v` adds the source-level sufficient
  condition: `lic_source_forward_clock` is the canonical forward clock
  for a source halting step, `lic_source_clock_window` bounds its
  max-horizon window and gives source halting at that step, and
  `lic_x64_clock_window_of_source_clock_window` embeds a source clock
  window into the physical clock-window class, and
  `nan0s_unified_image_x64_source_clock_reference` /
  `nan0s_unified_image_x64_source_clock_window_complete` turn it
  directly into an x86-64 reference certificate.  The
  corollary `nan0s_unified_image_x64_source_clock_window_bounded`
  discharges the window from step and clock caps `k <= T` and
  `clock <= T` whenever `tape_lo + 2*T + 2 <= 2^32`.
  As a concrete instance, `p1f_source_x64_clock_reference` derives the
  immediate-lookup-failure clock-window certificate directly from the
  one-step source halt, using `tape_twice20_bound` instead of a large
  VM computation.
  `MinskyNaN16LiteralX64SourceClockFamily.v` lifts this to the
  parameterized family `p1f_shift_start R`: it proves source forward
  clock equality, the physical bound, the uniform clock-window
  reference certificate `p1f_R_source_x64_clock_reference`, and the
  unconditional equivalence
  `p1f_R_source_x64_clock_reference_halt_iff` between source halting
  and the byte-level clock-window certificate for every boundary `R`.
  `MinskyNaN16LiteralX64SourceClockLeft.v` supplies the analogous
  concrete source-driven certificate for the left-moving lookup-failure
  source `p1l_start`, including the unconditional equivalence
  `p1l_source_x64_clock_reference_halt_iff`.
  `MinskyNaN16LiteralX64SourceClockFamilies.v` packages the remaining
  parameterized source families (`p1r`, `p1w`, `p2r`, `p3r`, `pwr`,
  `pwl`): under a common horizon `T` covering the source halting step
  and the family forward clock, it produces the clock-window reference
  certificate and the conditional source/byte-level halting
  equivalence for every family parameter.
  `MinskyNaN16LiteralX64SourceClockConcrete.v` instantiates those
  bounded source-clock theorems at the existing small concrete family
  witnesses (`p1r_fam0`, `p1r_r1/r2/r3`, `p1w_r0/r1/r2`,
  `p2r_r0/r1`, `p3r_r0`, `pwr2r0`, `pwr3r0`, `pwl1/2/3`), discharging
  the physical bound from the already checked `*_kw_lt20` lemmas.
  `MinskyNaN16LiteralX64SourceClockConcreteIff.v` combines these
  certificates with the reflection theorem to obtain unconditional
  source-halting / byte-level clock-window equivalences for those 15
  concrete family instances.
  `MinskyNaN16LiteralX64SourceClockBase.v` does the same for the
  original base source classes `p1`, `p1rf`, `p2`, `p2s`, `p2r` and
  `p3r`, discharging their clocks through the already proved
  `*_native_m_lt20` bounds.
  `MinskyNaN16LiteralX64AlwaysRightClockIff.v` supplies the same
  unconditional source/byte-level clock-window equivalence for the
  canonical always-right source.
  `MinskyNaN16LiteralX64SourceClockAliases.v` transfers the family
  certificates and equivalences to the named base configurations
  `p1f_start`, `p1r_start`, `p1w_start` and `p1r3_start`.
  `MinskyNaN16LiteralX64SourceBounded.v` packages the source-side
  contract as `lic_source_bounded_halting` and proves both
  `nan0s_unified_image_x64_source_bounded_halting_to_reference` and the
  generic equivalence
  `nan0s_unified_image_x64_source_bounded_halting_iff_of_witness`
  under the single resource bound `tape_lo + 2*T + 2 <= 2^32`.
  It also provides the direct halt-step API
  `nan0s_unified_image_x64_source_halt_step_to_reference` and
  `nan0s_unified_image_x64_source_halt_step_iff`, taking an explicit
  source halting step `k` and the horizon
  `Nat.max k (lic_source_forward_clock rows c0 k)`.
  The existential-budget capstone
  `nan0s_unified_image_x64_source_universality_under_budget` packages
  `exists T, tape_lo + 2*T + 2 <= 2^32 /\ lic_source_bounded_halting ...`
  and yields the unconditional source/byte-level equivalence under
  that budget.  `lic_source_bounded_halting_mono` and
  `nan0s_unified_image_x64_source_bounded_halting_iff_of_witness_mono`
  allow enlarging the source budget while preserving the equivalence
  under any still-admissible larger physical bound.
  The concrete horizon
  `nan0s_unified_image_x64_source_halting_within_2pow20` specializes
  the equivalence to any source halting inside `2^20` steps with
  forward clock at most `2^20`, using
  `tape_lo_2pow20_source_budget`.
  `MinskyNaN16LiteralX64SourceBoundedP1F.v` proves that the entire
  shifted lookup-failure family fits this concrete window:
  `p1f_R_source_bounded_2pow20` for every `R`, yielding the uniform
  equivalence `p1f_R_source_x64_clock_reference_iff_2pow20` and the
  relation `lic_source_bounded_halting_of_clock_window`.
  `MinskyNaN16LiteralX64SourceBoundedConcrete.v` also supplies
  explicit `lic_source_bounded_halting ... (2^20)` witnesses for the
  concrete base classes `p1`, `p1rf`, `p2`, `p2s`, `p2r`, `p3r`,
  `p1l` and `p1r3`.
  `MinskyNaN16LiteralX86SourceClock.v` ports the source-clock
  universality theorem to the 32-bit x86 block model, defining
  `X86ClockReferenceHaltedRunN`, proving reflection to source halting,
  construction from any source clock window, and the bounded-source
  reference/equivalence theorems
  `nan0s_unified_image_x86_source_bounded_reference` and
  `nan0s_unified_image_x86_source_bounded_reference_iff`.
  `MinskyNaN16LiteralX86SourceClockIff.v` adds the direct source
  clock-window equivalence
  `nan0s_unified_image_x86_source_clock_reference_iff`.
  `MinskyNaN16LiteralX86CounterNecessity.v` proves from [x86_repN]
  that the loop counter is necessarily below [2^32]:
  `x86_repN_lp_loop_initN_counter_lt32` and its [S m] corollary.
  `MinskyNaN16LiteralX86SourceBounded2Pow20.v` specializes the x86
  bounded-source equivalence to the concrete `2^20` horizon.
  `MinskyNaN16LiteralX86SourceClockConcrete.v` instantiates the x86
  source-clock theorem at the common `2^20` budget for the concrete base
  classes `p1`, `p1rf`, `p2`, `p2s`, `p2r`, `p3r`, `p1l`, `p1r3` and
  the parameterized family `p1f_shift_start R`.
  `MinskyNaN16LiteralX64ClockBoundedReflection.v` strengthens
  reflection by keeping the source horn bound: a clock-window witness
  with parameter `Kw` yields a source halt at some step `k <= Kw`.
  `MinskyNaN16LiteralX64CounterNecessity.v` records why the remaining
  counter bound is unavoidable for the current block semantics:
  `LPReadyN_lp_loop_initN_counter_lt32` and
  `LPReadyN_x64_embedded_loop_init_Sm_lt32` prove that readiness of an
  initial loop state forces its counter `S m` to be below `2^32`;
  `LPReadyN_lp_loop_initN_counter_iff` and
  `LPReadyN_x64_embedded_loop_init_Sm_iff` make this an exact
  equivalence, not merely a necessary condition.
- Extend the literal tape block and `WindowTape` past 256 cells for the
  unbounded-tape claim.
- Extend the window beyond 256 cells for the unbounded-tape claim.
- Track D: flat word memory, little-endian 64-bit byte packing,
  `X86State` load/store refinement over `MemP`, the arithmetic,
  predicate and control-flow fragment (`MinskyNaN16LiteralX86.v`), and
  the full 15-instruction literal-step refinement tower plus
  finite-run fetch and halting refinement
  (`MinskyNaN16LiteralX86Refine.v`), the `PUTC` output-trace
  refinement (`MinskyNaN16LiteralX86Output.v`), and the safe-run bridge
  (`MinskyNaN16LiteralX86SafeBridge.v`), the word-bound/initial-state
  and invariant tower
  (`MinskyNaN16LiteralWordBounds.v`,
  `MinskyNaN16LiteralX86Initial.v`,
  `MinskyNaN16LiteralX86Invariants.v`), and the concrete loop-init and
  always-right `N = 512` x86 block refinements
  (`MinskyNaN16LiteralX86Concrete.v`,
  `MinskyNaN16LiteralX86AlwaysRight.v`) are closed.  The little-endian
  64-bit image bytes are pinned and checked as
  `formal/utm/data/mth_minsky_test.le64.bin`; the secondary
  immediate-boundary source class is certified in
  `MinskyNaN16LiteralUnifiedP1.v` (`lic_small_window_halting_p1`,
  `lic_head_window_halting_p1`, `p1_image_halting`), and the byte-level
  x86-64 encoder `MinskyNaN16LiteralX86Asm.v` renders the block subset
  as real opcode bytes (`X64Instr`, `x64_encode`, `x64_decode`) with the
  verified round trip `x64_decode_encode`, the fuel-indexed whole-program
  decoder theorem `x64_decode_program_fuel_encode`, and computed
  example byte streams.  `MinskyNaN16LiteralX86Exec.v` starts the
  byte-to-block semantic bridge: `X64ExecState`, `x64_exec_instr`,
  `x64_exec_list` and the relation `Z64Rep` (guest register slots and
  packed flags) support proved block-execution refinements for the
  register-only literal instructions `MOVI`, `CMP`, `ADD`, `SUB`,
  `SHL`, `SHR` and `BOOL.8` (`x64_exec_MOVI`, ..., `x64_exec_BOOL8`).
  `MinskyNaN16LiteralX86ExecMem.v` extends the byte-level execution to
  the payload-memory view: [Z64MemRep] adds the data cells at
  [x64_data_addr a] holding [word_payload (mem_getN tn m a)], the
  load/store blocks use the separate data base [x64_dbase], and
  `x64_exec_LD` / `x64_exec_ST` prove exact [lp_execN] refinement of
  the encoded load/store sequences (including the NaN16 constructor
  store payload).  `MinskyNaN16LiteralX86ExecFull.v` adds the full
  guest state (`f_exec`, PC, halted bit, output string), the relation
  `Z64FullRep`, and executes the byte-level blocks through non-control
  instructions including `PUTC`: `x64_full_step_refines` proves that the
  encoded block updates the guest PC, halted flag and output string
  exactly as `lp_execN` for all register, memory, and output
  instructions.  `MinskyNaN16LiteralX86ExecControl.v` completes the
  instruction set with the control-flow semantics: conditional and
  unconditional jumps via `x86_pred_holds`, call/return through guest
  register 15, conditional return, and halt
  (`x64_full_step_all_refines` covers all 15 literal instructions).
  `MinskyNaN16LiteralX86Driver.v` packages the per-instruction byte
  semantics into a program-list driver: `x64_driver_run` fetches
  instructions by guest PC from the program list and applies
  `x64_full_step_all`, and `x64_driver_run_refines` proves it refines
  `lp_runN` along any safe literal run with the explicit address/output
  bounds `x64_run_extra`.  `MinskyNaN16LiteralX64Initial.v` provides the
  concrete initial full byte state `x64_full_state_of_lp`, the sparse
  memory `x64_mem_lookup` matching register slots and payload cells,
  and `Z64FullRep_state_of_lp` / `Z64FullRep_state_of_lp_ready`;
  `x64_driver_run_refines_state_of_lp` instantiates the driver from any
  `LPReadyN` literal state with a two-bit flag word.
  `MinskyNaN16LiteralX86FullRun.v` closes the concrete 21,025-step
  N = 256 reset run through loop exit and puts: `LPReadyN_lp_reset`,
  `fixture_safeN_reset`, `fixture_x86_full_run_rep`,
  `fixture_x86_full_run_halted`, `fixture_x86_full_run_pc`,
  `fixture_x86_full_run_r1`, `fixture_x86_full_run_trace` and
  `fixture_x86_full_run_final`.  The fourth concrete source class
  `p1f_start` (lookup failure on `p1r_rows`) is certified in
  `MinskyNaN16LiteralUnifiedP1F.v` with clock bound `2^20`, yielding
  `lic_small_window_halting_p1f`, `lic_head_window_halting_p1f`,
  `p1f_image_halting` and `p1f_head_window_image_halting`.
  `MinskyNaN16LiteralX64FullRun.v` discharges `x64_run_extra` for the
  21,025-step reset run via `x64_extra_bound`, the fast boolean checker
  `x64_run_extra_check` and its soundness proof, and packages the
  concrete byte-level full run through `fixture_x64_driver_run_rep`,
  `fixture_x64_driver_run_halted`, `fixture_x64_driver_run_pc`,
  `fixture_x64_driver_run_out` and `fixture_x64_driver_run_final`
  (halted at pc 28 with the exact PASS output string).
  `MinskyNaN16LiteralX86Fetch.v` adds the byte-level fetch/decode
  certificate for encoded blocks and the concrete fixture run:
  `x64_block_bytes_decode`, `x64_program_flat_bytes`,
  `fixture_x64_prog_flat_bytes`, `x64_wf_bool`,
  `fixture_x64_prog_blocks_wf`, `x64_fetch_block_decode`,
  `x64_byte_run_trace`, `x64_byte_run_trace_of_prog`,
  `x64_driver_run_refines_with_byte_fetch` and
  `fixture_x64_driver_run_with_byte_fetch`.  `MinskyNaN16LiteralX86IpLoop.v`
  adds a genuine linear instruction-pointer decode/execute loop:
  `x64_decode_cursor` and `x64_cursor_exec` consume encoded bytes one
  x86 instruction at a time, advance `ip` by each encoded instruction's
  length, and `x64_ip_block_exec`, `x64_ip_program_exec`,
  `fixture_x64_ip_program_decode` and `fixture_x64_ip_program_exec`
  prove exact block/program recovery on well-formed and assembled
  fixture bytes.  `MinskyNaN16LiteralX86IpStep.v` proves
  `x64_full_step_f_exec_eq_block_exec` for every non-CALL literal
  instruction and lifts it through the cursor loop as
  `x64_ip_full_step_exec` / `fixture_x64_ip_full_step_exec`.
  `MinskyNaN16LiteralX86IpAll.v` closes the remaining [pCALL] case of
  the IP-loop agreement by isolating the guest-PC-dependent return-
  address write in `x64_call_return_write` / `x64_ip_block_exec_full`:
  `x64_full_step_f_exec_eq_ip_exec_all`, `x64_ip_full_step_exec_all`
  and `fixture_x64_ip_full_step_exec_all` cover all fifteen literal
  instructions.  `MinskyNaN16LiteralX86IpProgram.v` turns this into a
  dynamic byte-IP loop over the flat encoded program: `x64_program_bytes`
  is the flat assembly, `x64_block_offset prog pc` locates each block by
  guest PC, `x64_flat_block_decode` / `x64_flat_block_exec` prove the
  byte-offset fetch, and `x64_ip_dynamic_run` carries an `X64FullState`
  with a byte instruction pointer through control transfers;
  `x64_ip_dynamic_run_eq_driver` proves its full-state projection is
  exactly `x64_driver_run`.  `MinskyNaN16LiteralX86IpConcrete.v`
  specializes this to the assembled fixture:
  `fixture_x64_ip_dynamic_run_rep`, `_halted`, `_pc`, `_out` and
  `_final` show the dynamic byte-IP run from the constructed initial
  full state halts at pc 28, carries the PASS output string, and remains
  `Z64FullRep`-related to the literal 21,025-step result.
  `MinskyNaN16LiteralX86ByteControl.v` adds a pure byte-linear control
  machine `X64HwState` with explicit byte `hw_ip` and return stack:
  `x64_hw_step` fetches/executes instructions at the IP, branch/call
  targets are byte-offset immediates, and concrete assembled programs
  are verified for unconditional jump (`hw_jump_final_spec`), call/ret
  (`hw_call_final_spec`) and conditional taken/fall-through
  (`hw_jcc_taken_spec`, `hw_jcc_fallthrough_spec`), plus a byte-linear
  countdown loop (`hw_loop_final_spec`) and immediate store/load through
  the hardware memory view (`hw_mem_final_spec`).
  `MinskyNaN16LiteralX86RelocDemo.v` connects a concrete guest program
  to a relocated byte program with a byte-offset back-edge:
  `hw_guest_driver_spec`, `hw_guest_hw_spec` and `hw_guest_agreement`
  show the 12-step guest driver and 27-instruction pure hardware run
  reach the same halted state, PC/IP and visible registers/flags.
  `MinskyNaN16LiteralX86OutputDemo.v` extends the byte-linear machine
  with an output-aware wrapper `X64HwOutState` / `x64_hwo_run` using an
  `xi_nop` marker before `xi_mov_eax_m` for relocated `PUTC` blocks;
  `hw_putc_driver_spec`, `hw_putc_hw_spec` and `hw_putc_agreement`
  verify that a two-character guest print program and its 7-step pure
  hardware byte run agree on halt, PC/IP, output string and `eax`.
  `MinskyNaN16LiteralX86CallDemo.v` adds a relocated call/return guest
  program whose hardware encoding uses a byte-offset call target and the
  hardware return stack: `hw_call_driver_spec`, `hw_call_hw_spec` and
  `hw_call_agreement` show both runs agree on halt, return PC/IP,
  subroutine register memory and visible flags.
  `MinskyNaN16LiteralX86RetpDemo.v` checks relocated `pRETP` in both
  directions using a byte-offset skip target around `xi_ret`:
  `hw_retp_ft_agreement` (comparison fails, skip the return and take
  the fall-through register write) and `hw_retp_tk_agreement`
  (comparison holds, fall through to `xi_ret` and return immediately).
  `MinskyNaN16LiteralX86MemDemo.v` adds a relocated guest store/load
  program through the hardware data memory view: `hw_mem_driver_spec`,
  `hw_mem_hw_spec` and `hw_mem_agreement` verify agreement on slot 3
  and data cell 200 value `42`.  `MinskyNaN16LiteralX86HwBlock.v`
  proves that for any block with no control-flow instruction, the pure
  byte-linear hardware loop executes the encoded block straight-line
  from its byte IP and agrees exactly with `x64_block_exec`, advancing
  the IP by the encoded byte length (`x64_hw_run_straight_encode`,
  `x64_hw_block_exec_nonctl`).  `MinskyNaN16LiteralX86RelocLayout.v`
  proves offset successor arithmetic (`x64_block_offset_succ`) and
  isolates single-instruction byte-prefixed hardware control steps for
  jump, conditional jump, call, return and halt
  (`x64_hw_step_cons`, `x64_hw_step_jmp_cons`, `x64_hw_step_jcc_cons`,
  `x64_hw_step_call_cons`, `x64_hw_step_ret_cons`,
  `x64_hw_step_halt_cons`).  `MinskyNaN16LiteralX86RelocProgram.v`
  defines the relocated control program with byte-offset targets,
  complemented conditional-return predicates (`x64_cc_not_of_preg` and
  `x64_cc_not_holds_of_preg`), and proves every relocated block and
  flattened relocated program preserves the original encoded byte
  lengths (`x64_reloc_block_bytes_length`,
  `x64_reloc_program_bytes_length`), with traversal retaining the full
  program context for absolute block offsets.
  `MinskyNaN16LiteralX86RelocProgram.v` also keeps the full program
  context during relocation traversal (`x64_reloc_instrs_from`).
  `MinskyNaN16LiteralX86RelocStep.v` lifts the relocated encoding to
  single-step hardware refinement: relocated jumps
  (`x64_reloc_pjmp_step`), straight-line non-control blocks
  (`x64_reloc_nonctl_step`), halt (`x64_reloc_phalt_step`), call
  (`x64_reloc_pcall_step`), return (`x64_reloc_pret_step`), two-step
  conditional-return fall-through
  (`x64_hw_run_jcc_ret_fallthrough`), and both directions of relocated
  `pRETP` (`x64_reloc_pretp_ft_step`, `x64_reloc_pretp_tk_step`) all
  match the guest driver PC, execution state where applicable, halt
  flag and hardware return stack.
  `MinskyNaN16LiteralX86RelocRun.v` decomposes the relocated byte stream
  at any block (`x64_reloc_program_bytes_lookup`), defines a coupled
  guest/hardware driver with explicit CALL return-slot and PUTC output
  hooks (`x64_hwr_step`, `x64_hwr_run`, `x64_hwr_ok`), and proves that
  every well-sided relocated block step preserves the
  guest/hardware relation (`x64_hwr_step_rel`, `x64_hwr_run_rel`) and
  that the whole coupled run agrees with the guest driver
  (`x64_hwr_run_full_eq_driver`, `x64_hwr_run_agreement`).
  It also supplies a boolean side-condition checker
  (`x64_hwr_ok_bool`, sound by `x64_hwr_ok_bool_sound`) and the
  boolean-checked agreement corollary (`x64_hwr_run_agreement_bool`).
  `MinskyNaN16LiteralX86RelocFixture.v` supplies the LP-level boolean
  side checker (`x64_hwr_lp_ok_check`), converts it to the coupled
  hardware side condition under `Z64FullRep` and an offset-mapped ghost
  stack (`x64_hwr_lp_ins_bool_sound`, `x64_hwr_step_stack`), and proves
  `x64_hwr_ok_bool_of_lp_check`.
  `MinskyNaN16LiteralX86RelocFixtureRun.v` checks that LP checker by
  computation for the concrete 21,025-step `N = 256` fixture
  (`fixture_hwr_lp_ok_check_true`, 12.6s VM reduction), derives
  `fixture_hwr_ok_bool`, and proves `fixture_hwr_run_final`: the coupled
  relocated hardware run agrees with the guest driver, halts at pc 28,
  emits the `PASS` output and has hardware IP equal to block offset 28.
  `MinskyNaN16LiteralX86RelocRunDemo.v` runs a smaller concrete guest
  program with CALL/RET, a countdown loop, RETP fall-through, PUTC
  output and HALT through this coupled driver, verifies its
  side-condition checker, and proves `hwr_demo_agreement` with the guest
  driver on halt, PC and the two-character output `AA`.
  `MinskyNaN16LiteralX86RelocProgramDemo.v` converts a concrete
  countdown guest program through `x64_reloc_program_bytes` and proves
  `hw_reloc_agreement` between the 12-step guest driver and 27-step pure
  hardware run.  The fifth concrete source class
  `p1r3_start` (three running right hits before the boundary) is
  certified in `MinskyNaN16LiteralUnifiedP1R3.v` with clock bound
  `2^20`, yielding `lic_small_window_halting_p1r3`,
  `lic_head_window_halting_p1r3`, `p1r3_image_halting` and
  `p1r3_head_window_image_halting`.  `MinskyNaN16LiteralUnifiedP1RFam.v`
  proves the parameterized right-boundary family on `p1r_rows`:
  `p1r_cfg_rel` and `p1r_rel_run_halted` establish
  `p1r_R_eventually_halts` for every boundary `R`, and
  `lic_small_window_halting_p1r_family` /
  `lic_head_window_halting_p1r_family` package the small/head-window
  witnesses, and `p1r_R_image_halting_of_clock` /
  `p1r_R_head_window_image_halting_of_clock` the image witnesses under
  the 32-bit clock condition.
  `MinskyNaN16LiteralUnifiedP1FFam.v` proves the parameterized
  lookup-failure family `p1f_shift_start R`: `p1f_R_eventually_halts`
  for every boundary `R`, and the small/head-window family theorems
  `lic_small_window_halting_p1f_family` /
  `lic_head_window_halting_p1f_family`, plus the unconditional
  all-boundary corpus (`p1f_R_clock_pos`, `p1f_R_clock_lt20`,
  `lic_small_window_halting_p1f_all`,
  `lic_head_window_halting_p1f_all`, `p1f_R_image_halting`,
  `p1f_R_head_window_image_halting`).  `MinskyNaN16LiteralUnifiedP1L.v`
  adds the left-moving-then-lookup-failure class: `p1l_R_eventually_halts`,
  `lic_small_window_halting_p1l_family`,
  `lic_head_window_halting_p1l_family`,
  `p1l_R_image_halting_of_clock`,
  `p1l_R_head_window_image_halting_of_clock`, and the concrete [R = 0]
  instances `p1l_native_halted`, `lic_small_window_halting_p1l`,
  `lic_head_window_halting_p1l`, `p1l_image_halting` and
  `p1l_head_window_image_halting`.  `MinskyNaN16LiteralUnifiedP1RF.v`
  adds the right-move-then-lookup-failure family
  `p1rf_R_eventually_halts`, conditional window families, and concrete
  `R = 1` witnesses `lic_small_window_halting_p1rf`,
  `lic_head_window_halting_p1rf`, `p1rf_image_halting` and
  `p1rf_head_window_image_halting`.  `MinskyNaN16LiteralUnifiedP1W.v`
  adds the write-true running-right class (`p1w_step_halted`,
  `p1w_native_halted`, `lic_small_window_halting_p1w`,
  `lic_head_window_halting_p1w`, `p1w_image_halting`,
  `p1w_head_window_image_halting`), and
  `MinskyNaN16LiteralUnifiedP1WFam.v` proves the all-boundary source
  halting and conditional window/image families for the same writer.
  `MinskyNaN16LiteralUnifiedP2.v`
  adds the ninth width-two immediate-boundary class (`p2_step_halted`,
  `p2_native_halted`, `lic_small_window_halting_p2`,
  `lic_head_window_halting_p2`, `p2_image_halting`,
  `p2_head_window_image_halting`), and
  `MinskyNaN16LiteralUnifiedP2S.v` adds the tenth concrete width-two
  class `p2s_start` (one legal running right step followed by a lookup-
  failure halt, with `p2s_step_halted`, `p2s_native_halted`,
  `lic_small_window_halting_p2s`,
  `lic_head_window_halting_p2s`, `p2s_image_halting` and
  `p2s_head_window_image_halting`).  `MinskyNaN16LiteralUnifiedP2R.v`
  adds the eleventh concrete source class `p2r_start`: a width-two
  self-loop row performs three running right moves and then halts on
  the right boundary (`p2r_step_halted`, `p2r_source_halting`,
  `p2r_native_halted`, `lic_small_window_halting_p2r`,
  `lic_head_window_halting_p2r`, `p2r_image_halting` and
  `p2r_head_window_image_halting`).
  `MinskyNaN16LiteralUnifiedP2RFam.v` generalizes this to every right
  boundary `R` on the same self-loop row (`p2r_start_R`):
  `p2r_R_eventually_halts`, conditional family witnesses
  `lic_small_window_halting_p2r_family` /
  `lic_head_window_halting_p2r_family`, clocked native halt
  `p2r_R_native_halted_of_clock`, and image witnesses
  `p2r_R_image_halting_of_clock` /
  `p2r_R_head_window_image_halting_of_clock`; `p2r_start` is the
  `R = 3` instance (`p2r_start_R_3_eq`).
  `MinskyNaN16LiteralUnifiedP3R.v` adds the twelfth concrete source
  class `p3r_start` at state width three: a self-loop row performs two
  legal running right moves and then halts on the boundary `R = 2`
  (`p3r_step_halted`, `p3r_source_halting`, `p3r_native_halted`,
  `lic_small_window_halting_p3r`, `lic_head_window_halting_p3r`,
  `p3r_image_halting` and `p3r_head_window_image_halting`).
  `MinskyNaN16LiteralUnifiedP3RFam.v` generalizes this to every right
  boundary `R` (`p3r_start_R`): `p3r_R_eventually_halts`, conditional
  `lic_small_window_halting_p3r_family` /
  `lic_head_window_halting_p3r_family`, clocked native halt
  `p3r_R_native_halted_of_clock`, and image witnesses
  `p3r_R_image_halting_of_clock` /
  `p3r_R_head_window_image_halting_of_clock`; `p3r_start` is the
  `R = 2` instance (`p3r_start_R_2_eq`).
  `MinskyNaN16LiteralUnifiedPWRight.v` unifies and generalizes the
  self-loop repeated-right class to every state width `p` and right
  boundary `R`: `pwr_row p` uses all-false state words of length `p`,
  `pwr_R_eventually_halts` proves halting after `R` right moves and a
  boundary step, and the clocked packaging yields
  `lic_small_window_halting_pwr_family`,
  `lic_head_window_halting_pwr_family`,
  `pwr_R_image_halting_of_clock` and
  `pwr_R_head_window_image_halting_of_clock`.  The width-two and
  width-three concrete starts are recovered by `pwr_start_R_2_3_eq` and
  `pwr_start_R_3_2_eq`.
  `MinskyNaN16LiteralUnifiedPWLookup.v` generalizes the one-right-step
  then lookup-failure class to every state width `p >= 1`: row
  `pwl_row p` moves right from the all-false state into the marked
  state `pwl_next_word p`, which is unmatched on the second step
  (`pwl_step_halted`, `pwl_source_halting`).  The clocked packaging
  yields `lic_small_window_halting_pwl_family`,
  `lic_head_window_halting_pwl_family`,
  `pwl_image_halting_of_clock` and
  `pwl_head_window_image_halting_of_clock`; width two recovers the
  concrete `p2s` instance (`pwl_rows_2_eq`, `pwl_start_2_eq`).  `MinskyNaN16LiteralX86IpAll.v`
  adds the uniform all-instruction IP-loop statement including the
  isolated [pCALL] return-address hook (`x64_call_return_write`,
  `x64_ip_block_exec_full`, `x64_ip_full_step_exec_all`,
  `fixture_x64_ip_full_step_exec_all`).  `MinskyNaN16LiteralX86IpProgram.v`
  adds the flat-byte offset fetch (`x64_flat_bytes_lookup`,
  `x64_flat_block_decode`, `x64_flat_block_exec`) and the dynamic
  byte-IP loop `x64_ip_dynamic_run`, with
  `x64_ip_dynamic_run_eq_driver` and
  `fixture_x64_ip_dynamic_run_eq_driver`.
  `MinskyNaN16LiteralX86IpConcrete.v` runs the assembled fixture bytes
  dynamically from `fixture_x64_ip_state0` to a halted state at pc 28
  with the PASS output and `Z64FullRep` relation
  (`fixture_x64_ip_dynamic_run_final`).  `MinskyNaN16LiteralX86ByteControl.v`
  adds the pure byte-linear control prototype (`X64HwState`,
  `x64_hw_step`, `x64_hw_run`) and concrete byte jump/call/ret/jcc,
  countdown-loop and load/store checks;
  `MinskyNaN16LiteralX86RelocDemo.v` adds a concrete relocated
  guest-to-hardware countdown agreement (`hw_guest_agreement`), and
  `MinskyNaN16LiteralX86OutputDemo.v` adds an output-aware pure hardware
  wrapper with a verified two-character `PUTC` program
  (`hw_putc_agreement`), and `MinskyNaN16LiteralX86CallDemo.v` adds a
  relocated guest CALL/RET agreement with the hardware byte-return stack
  (`hw_call_agreement`), and `MinskyNaN16LiteralX86RetpDemo.v` adds
  relocated conditional-return fall-through/taken agreements
  (`hw_retp_ft_agreement`, `hw_retp_tk_agreement`), and
  `MinskyNaN16LiteralX86MemDemo.v` adds relocated guest store/load data
  memory agreement (`hw_mem_agreement`), and
  `MinskyNaN16LiteralX86HwBlock.v` adds generic straight-line hardware
  block execution refinement (`x64_hw_block_exec_nonctl`), and
  `MinskyNaN16LiteralX86RelocLayout.v` adds byte-offset successor
  arithmetic and single-instruction hardware control steps, and
  `MinskyNaN16LiteralX86RelocProgram.v` adds the length-preserving
  relocated control program encoding (`x64_reloc_program_bytes`),
  `MinskyNaN16LiteralX86RelocStep.v` supplies the per-instruction
  relocated block refinement including both conditional-return
  directions, `MinskyNaN16LiteralX86RelocRun.v` couples the relocated
  stream lookup, CALL/PUTC hooks and hardware steps into a driver that
  provably agrees with the guest driver under explicit side conditions,
  `MinskyNaN16LiteralX86RelocFixture.v` proves the LP-level side
  checker implies the coupled hardware checker, and
  `MinskyNaN16LiteralX86RelocFixtureRun.v` verifies the checker and the
  full 21,025-step `N = 256` fixture run (`fixture_hwr_run_final`:
  pc 28, halted, `PASS` output, hardware IP at block offset 28).
  `MinskyNaN16LiteralX86StackMemory.v` grounds the abstract hardware
  return stack in byte-addressed stack memory (`X64StackMemRep`,
  eight-byte little-endian push/pop at `sp-8`/`sp`, and
  `x64_sx_step_instr_rel` preserving the relation for every instruction),
  with concrete call/return example `x64_sx_example_spec`.
  `MinskyNaN16LiteralX86OutputDevice.v` grounds the PUTC hook in an
  explicit output-device state (`X64OutputDevice`, `x64_device_write`,
  `x64_device_run_out_eq`) and against the x86 output trace
  (`x64_putc_hook_char_matches_x86`).
  `MinskyNaN16LiteralX86OutputDeviceFixture.v` proves the fixture
  device run emits `pass_string` and has the same character list as
  `x86_run_trace 21025 (x86_state_of_lp lp_reset)`
  (`fixture_output_device_final`).
  `MinskyNaN16LiteralX86HookGrounding.v` links the CALL return-slot
  hook to the concrete stack push word
  (`x64_call_hook_matches_stack_memory`).
  `MinskyNaN16LiteralUnifiedP2S.v` adds the tenth concrete source class
  `p2s_start` (width-two one-step run then lookup halt).
  `MinskyNaN16LiteralUnifiedP2R.v` adds the eleventh concrete source
  class `p2r_start` (width-two repeated right moves then boundary halt),
  and `MinskyNaN16LiteralUnifiedP2RFam.v` generalizes it to every right
  boundary `R` with conditional small/head-window witnesses.
  `MinskyNaN16LiteralUnifiedP3R.v` adds the twelfth concrete source
  class `p3r_start` (state-width-three repeated right moves then
  boundary halt), and `MinskyNaN16LiteralUnifiedP3RFam.v` generalizes
  it to every right boundary `R`.  `MinskyNaN16LiteralUnifiedPWRight.v`
  proves the arbitrary-width/all-boundary version (`pwr_rows`,
  `pwr_start_R`).  `MinskyNaN16LiteralUnifiedPWLookup.v` proves the
  arbitrary-width one-step-right-then-lookup-failure family (`pwl_rows`,
  `pwl_start`).
  `MinskyNaN16LiteralX86StackMemory.v`, `MinskyNaN16LiteralX86OutputDevice.v`,
  `MinskyNaN16LiteralX86OutputDeviceFixture.v` and
  `MinskyNaN16LiteralX86HookGrounding.v` ground the CALL return-slot
  and PUTC hooks in concrete stack-memory and output-device semantics.
  `MinskyNaN16LiteralX86StackMemoryRun.v` lifts them to byte-fetched
  concrete stack runs (`x64_sx_hw_step`, `x64_sx_run_ok_bool`,
  `x64_sx_hw_run_rel`, `x64_sx_hw_call_run_rel`).
  `MinskyNaN16LiteralX86StackSemantics.v` records the explicit stack
  choices: empty-stack RET halts (`x64_empty_return_choice`), CALL is
  in contract only under `8 <= sp` and a 64-bit return address
  (`x64_stack_bounds_choice`), and in-contract steps preserve
  `sp <= limit <= length stack_memory`
  (`x64_stack_semantic_choices`, `x64_sx_step_region_preserved`).
  `MinskyNaN16LiteralX86RefIsaData.v` and
  `MinskyNaN16LiteralX86RefIsa.v` define an independent architectural
  reference x86-64 subset semantics with full 64-bit RAX/RCX, byte RIP
  and RSP over the stack image, dword memory, explicit flag-liveness
  tracking, and the chosen empty-RET/bounds rules.  They prove
  per-instruction, decoded-byte and run equivalence
  (`x64_ref_data_step_rel`, `x64_ref_step_instr_rel`,
  `x64_ref_step_rel`, `x64_ref_run_rel`, `x64_ref_init_rel`) with a
  sound boolean per-step contract checker (`x64_ref_run_ok_bool_sound`).
  The concrete five-step call/return program is run through the
  reference model (`x64_ref_hw_call_run_rel`): it halts at RIP 10,
  restores RSP 64, leaves RAX low word 7 and RCX low word 3, and
  retains the pushed return word 10 at stack byte address 56.
  `MinskyNaN16LiteralX86RefIsaDemo.v` runs the other used-subset
  concrete programs through the reference ISA: unconditional jump
  (`x64_ref_jump_run_spec`), conditional branch taken and fall-through
  (`x64_ref_jcc_ne_run_spec`, `x64_ref_jcc_eq_run_spec`), the
  byte-linear countdown loop (`x64_ref_loop_run_spec`), immediate
  store/load through data memory (`x64_ref_mem_run_spec`), and RET on
  an empty stack (`x64_ref_ret_empty_run_spec`), the last exercising
  the explicit halt-on-empty stack choice.
  `MinskyNaN16LiteralX86RelocRunDemo.v` exercises the coupled driver on
  a concrete call/loop/RETP/PUTC program with `hwr_demo_agreement`, and
  `MinskyNaN16LiteralX86RelocProgramDemo.v` verifies it end-to-end on a
  concrete countdown program (`hw_reloc_agreement`).  The full fixture
  control flow and output blocks are now connected through the coupled
  relocated hardware run (`fixture_hwr_run_final`).  `MinskyNaN16LiteralX86LoopHalt.v`
  lifts source halting to an x86 block run through the loop entry state:
  `body_halt_step_run_safeN` and `body_iters_run_safeN_to2` produce the
  safe literal prefix and final halted frame, `x86_repN_word_at` and
  `x86_repN_halt_cell` connect the literal memory to the flat-byte x86
  halt cell, and `embed_x86_halt_cell_of_head_boundsN` /
  `embed_x86_halt_cell_of_wanderN` package the refined halt-cell run.
  `MinskyNaN16LiteralX86Universality.v` replays the source halting
  equivalence at the x86 block level
  (`nan0s_unified_image_x86_halt_cell_iffN`, with the explicit
  non-wrapping tape-window side condition
  `tape_lo + Kw + m + 2 <= 2^32`) and records the concrete always-right
  x86 halt-cell witness (`always_right_x86_halt_cell_512N`).  The x86
  HALT epilogue is now closed at the literal and x86-block
  levels.  `MinskyNaN16LiteralX86MainExit.v` proves the generic safe
  four-step exit from a counter-one halted frame to pc 7
  (`haltedframe_exit_runN`).  `MinskyNaN16LiteralX86PutsHalt.v` proves
  the <=255-byte writes-subroutine paths and packages them as
  `puts_pc84_haltsN`; `MinskyNaN16LiteralX86MainHalt.v` runs the
  MOVI/CALL/HALT epilogues through pc 84 and actual `pHALT`
  (`mov1_call84_haltsN`, `main_exit_paths_haltsN`).
  `MinskyNaN16LiteralX86MainPrefix.v`, `MinskyNaN16LiteralX86MainCompare.v`,
  `MinskyNaN16LiteralX86MainArith.v`, and
  `MinskyNaN16LiteralX86MainTest.v` execute the generic pc 7 self-test
  and 73-cell loop to pc 96 or pc 26 while preserving memory and cell
  102 (`main_pc7_to_exitN`).  Finally,
  `MinskyNaN16LiteralX86BinaryHalt.v` composes these runs, selects tape
  size `max (Kw + m + 2) 512` so the PASS/FAIL string pointers lie in the
  window, and proves genuine binary halting `x_halted = true` at the x86
  block level (`embed_x86_binary_halt_of_head_boundsN`,
  `embed_x86_binary_halt_of_wanderN`,
  `nan0s_unified_image_x86_binary_halt_iffN`) together with the
  concrete always-right witness `always_right_x86_binary_halt_512N`.
  `MinskyNaN16LiteralX86ConcreteBinaryHalt.v` specializes this to all
  fixed concrete source classes (`p1`, `p1f`, `p1l`, `p1r`, `p1r3`,
  `p1rf`, `p1w`, `p2`, `p2r`, `p2s`, `p3r`) via
  `x86_binary_halt_of_native_halt_20N`, producing actual x86 block runs
  with `x_halted = true`, `x86_halt_cell_nonzero`, and address-machine
  halting witnesses (`p1_x86_binary_halt`, ..., `p3r_x86_binary_halt`).
  `MinskyNaN16LiteralX86FamilyBinaryHalt.v` extends this to the
  parameterized source families: unconditional `p1f_R_x86_binary_halt`
  for every shift `R` (clock below `2^20`), plus
  `x86_binary_halt_of_native_halt_32N` and clock-parameterized wrappers
  for `p1r_R`, `p1w_R`, `p2r_R`, `p3r_R`, `pwr_R`, and `pwl` under the
  explicit non-wrapping tape-window bound
  `tape_lo + Kw + Kw + 2 <= 2^32`.
  `MinskyNaN16LiteralX86BinaryHaltPC.v` projects the final halted
  program counter: `nan0s_unified_image_x86_binary_halt_pc_iffN` and
  `always_right_x86_binary_halt_pc_512N` include both the literal and
  x86 state PC disjunctions `pc = 98 \/ pc = 28`.
  `MinskyNaN16LiteralX64RunProjection.v` lifts the x86-64 bridge to
  arbitrary safe literal runs: `x64_ip_dynamic_run_ip_offset` keeps the
  dynamic byte IP equal to the current block offset,
  `x64_driver_run_refines_with_projection` and
  `x64_ip_dynamic_run_refines_with_projection` project halted flag, PC
  and output string alongside `Z64FullRep`, and
  `x64_run_extra_of_check_halted` makes the extra address bounds
  checkable on any concrete halted run.  For the full `N = 256` fixture,
  `fixture_x64_ip_dynamic_run_ip` pins the final byte IP to block offset
  28 and `fixture_x64_ip_dynamic_run_final_state` projects the final
  `Z64FullRep` state, register slot 1 (`4357`), and the state/head/halt
  data cells (`2`, `166`, `0`).  `MinskyNaN16LiteralX64BinaryHalt.v`
  lifts binary HALT to the x86-64 dynamic byte-IP loop for all fixed
  concrete source classes (`p1`, `p1f`, `p1l`, `p1r`, `p1r3`, `p1rf`,
  `p1w`, `p2`, `p2r`, `p2s`, `p3r`): the combined checker
  `x64_run_extra_halted_check` soundness proves both extra address
  bounds and halting, `x64_binary_halt_of_native_check` packages
  `X64BinaryHaltRunN` with `Z64FullRep`, halted x86-64 state, final PC
  disjunction `98 \/ 28`, output equality, byte-IP block offset, byte
  fetch trace and address-machine halting, and the fixed classes are
  discharged by `p1_x64_binary_halt`, ..., `p3r_x64_binary_halt`.
  `MinskyNaN16LiteralX64AlwaysRight.v` adds the unconditional
  always-right wide witness at the same byte level:
  `always_right_x64_binary_halt_512` exposes its halted x86-64 state,
  PC/output projections, byte-IP offset, byte-fetch trace and
  address-machine halting.  `MinskyNaN16LiteralX64FamilyBinaryHalt.v`
  packages the lookup-failure family at this level:
  `p1f_R_x64_binary_halt_of_check` lifts any explicitly checked
  boundary shift [R] to `X64BinaryHaltRunN`, and the concrete shifted
  boundaries [R = 1], [R = 2] and [R = 3] are discharged as
  `p1f_r1_x64_binary_halt`, `p1f_r2_x64_binary_halt` and
  `p1f_r3_x64_binary_halt`.
  `MinskyNaN16LiteralX64Universality.v` isolates the remaining
  semantic byte-level side condition: the exact checker
  `x64_run_extra_halted_check_exact` is sound and complete for
  `x64_run_extra` plus halting, `x64_binary_halt_of_exact_check`
  constructs `X64BinaryHaltRunN` from it, and
  `nan0s_unified_image_x64_binary_halt_iffN` proves the generic
  source-halting equivalence with the dynamic byte-IP x86-64 loop
  modulo the explicit premise that the minimal halted run satisfies
  `x64_run_extra` (together with the 32-bit tape-window bound).
  `MinskyNaN16LiteralX64ArchitectureCapstone.v` connects the dynamic
  byte-IP loop with the relocated coupled hardware driver:
  `x64_dynamic_hwr_agreement` proves agreement of full states, byte IP,
  hardware execution, halted flags and output for any valid relocated
  run, and `fixture_dynamic_hwr_agreement` packages the concrete fixture
  capstone across the dynamic loop, relocated hardware and literal
  final state (including `Z64FullRep`, halted state, pc 28, PASS output
  and block-offset IPs).
  `MinskyNaN16LiteralX64FamilyMore.v` certifies the two-row
  right-boundary family at the concrete boundaries [R = 0] and
  [R = 1] (`p1r_fam0_x64_binary_halt`, `p1r_r1_x64_binary_halt`), and
  the write-true and width-two right-boundary families at [R = 0]
  (`p1w_r0_x64_binary_halt`, `p2r_r0_x64_binary_halt`).
  `MinskyNaN16LiteralX64OutputCapstone.v`
  proves `fixture_output_layers_agree`: literal, dynamic byte-IP
  x86-64, relocated hardware, output-device and x86-trace outputs all
  equal `pass_string`/its character list, together with the flattened
  encoded fixture bytes and byte-fetch trace.
  `MinskyNaN16LiteralX86RefIsaBridge.v` lifts the reference-ISA starting
  relation from `x64_hw_init` to arbitrary hardware states with an empty
  stack and bounded 32-bit accumulators
  (`x64_ref_state_of_hw_rel`, `x64_ref_run_refines_hw_of_rel`), and
  instantiates it at the concrete fixture initial hardware state
  (`fixture_hwr_init_ref`, `fixture_hwr_init_ref_rel`).
  Remaining Track D/E work is discharging the extra-bound premise for
  arbitrary sources, further parameterized family witnesses, and
  output/state projections.
  `MinskyNaN16LiteralVMProjection.v` closes the final canonical-VM
  projection: `Rlp_literal_final_projections` and
  `fixture_vm_final_state` expose the final VM PC `28`, halted flag,
  register `r1 = 4357`, link register, and state/head/halt control
  cells `2`, `166`, `0`.
  `MinskyNaN16LiteralArchitectureCapstone.v` adds the
  checker-parametric universality corollary
  `nan0s_unified_image_x64_binary_halt_iffN_of_checker` and the single
  fixture capstone `fixture_architecture_capstone` tying together the
  canonical VM, literal final state, dynamic byte-IP x86-64 loop,
  relocated hardware driver, output device, and reference-ISA initial
  state.
  `MinskyNaN16LiteralX64FamilyWrappers.v` packages all parameterized
  source families at the x86-64 byte level under explicit clock,
  non-halting-prefix and checker premises:
  `p1r_R_x64_binary_halt_of_check`,
  `p1w_R_x64_binary_halt_of_check`,
  `p2r_R_x64_binary_halt_of_check`,
  `p3r_R_x64_binary_halt_of_check`,
  `pwr_R_x64_binary_halt_of_check` and
  `pwl_x64_binary_halt_of_check`.
  `MinskyNaN16LiteralX64FamilyWidth.v` discharges concrete width-family
  instances: `pwl1_x64_binary_halt` (width 1),
  `pwl3_x64_binary_halt` (width 3), and
  `pwr3r0_x64_binary_halt` (width 3, boundary 0).
  `MinskyNaN16LiteralX64FamilyExtra.v` adds further concrete instances:
  `p1w_r1_x64_binary_halt` (write-right boundary 1),
  `p2r_r1_x64_binary_halt` (two-row right boundary 1),
  `p3r_r0_x64_binary_halt` (three-row right boundary 0),
  `pwl2_x64_binary_halt` (width 2), and
  `pwr2r0_x64_binary_halt` (width 2, boundary 0).
  `MinskyNaN16LiteralX64FamilyBoundaries.v` adds computed right-boundary
  instances `p1r_r2_x64_binary_halt`, `p1r_r3_x64_binary_halt` and
  `p1w_r2_x64_binary_halt`.
  `MinskyNaN16LiteralX86RefIsaHwr.v` connects the coupled relocated
  hardware driver to the independent reference ISA: it defines the
  reference CALL return-slot mirror `x64_ref_call_fix`, proves
  per-block relation preservation `x64_hwr_step_ref_rel`, and packages
  the synchronized reference run `x64_ref_hwr_run` with the invariant
  theorem `x64_hwr_run_ref_rel` under an explicit per-step reference
  contract `x64_ref_hwr_ok`.
  `MinskyNaN16LiteralX86RefIsaHwrDemo.v` adds the sound boolean checker
  `x64_ref_hwr_ok_bool`, checks it by computation on the concrete
  CALL/RETP/PUTC countdown demo (`hwr_demo_ref_ok_bool`), and proves the
  reference-run end state relation and final RIP/halt/output properties
  (`hwr_demo_ref_run_rel`, `hwr_demo_ref_final_properties`).
  `MinskyNaN16LiteralX86RefIsaShadow.v` introduces the tiny known-flag
  shadow checker `x64_ref_lp_shadow_check` and proves straight-line
  reference blocks satisfy `x64_ref_run_pre` together with the shadow
  update `x64_ref_run_straight_encode`.
  `MinskyNaN16LiteralX86RefIsaBlock.v` and
  `MinskyNaN16LiteralX86RefIsaControl.v` turn this into the uniform
  per-block theorem `x64_ref_hwr_block_prop` for every relocated guest
  instruction, covering conditional jumps, calls, returns, predicated
  returns, HALT and shift-count side conditions.
  `MinskyNaN16LiteralX86RefIsaHwrLp.v` proves the generic soundness
  theorem `x64_ref_hwr_ok_of_lp_check`: the existing LP side checker
  plus the shadow checker imply the full synchronized reference
  contract `x64_ref_hwr_ok`, preserving relation, stack limit and
  shadow state along the induction.
  `MinskyNaN16LiteralX86RefIsaFixture.v` discharges the shadow checker
  for the full 21,025-step fixture by computation
  (`fixture_ref_lp_shadow_check_true`), derives `fixture_ref_hwr_ok`,
  and therefore the final reference relation, RIP, halt flag, hardware
  IP and output (`fixture_hwr_ref_run_rel`,
  `fixture_ref_hwr_final_properties`).
  `MinskyNaN16LiteralX86RefIsaCapstone.v` packages the generic
  LP-checked agreement theorem `x64_ref_hwr_run_lp_agreement` (final
  reference/hardware relation, driver equality, reference RIP and
  halting flag, hardware output equality), its fixture instance
  `fixture_ref_hwr_driver_agreement`, and
  `fixture_reference_capstone`, which combines the reference-ISA layer
  with the dynamic, hardware, output-device and canonical-literal
  layers of the fixture.
  `MinskyNaN16LiteralX86RefIsaInitial.v` defines the canonical
  LP-initialized coupled hardware/reference states
  `x64_hwr_init_of_lp` / `x64_ref_init_of_lp`, proves the initial
  driver and reference relations, and the generic LP-initialized
  agreement theorem `x64_ref_hwr_run_lp_init_agreement`.
  `MinskyNaN16LiteralX86RefIsaEmbeddedInitial.v` supplies the correct
  embedded initial hardware/reference states: the synthetic loop entry
  at PC 32 is inside the main call frame, so the pending return stack is
  `[7]` (mapped to the block offset of PC 7) with hardware stack pointer
  56 and reference slot 56 holding the same return address.  It proves
  the initial hardware/reference relations and stack-memory
  representation.
  `MinskyNaN16LiteralX86RefIsaEmbedded.v` instantiates the generic
  agreement theorem for the arbitrary embedded left-infinite-loop
  initial state of the universality construction with that pending
  return frame (`x64_ref_hwr_run_loop_init_agreement`, checker stack
  `[7]`) and adds the halted-run certificate
  `x64_ref_hwr_run_loop_halted_certificate`, exposing final reference
  RIP/halting, driver equality, output and hardware/reference relation.
  `MinskyNaN16LiteralX64FullReferenceCheck.v` adds the combined
  boolean checker `x64_embedded_full_check` (extra address bounds,
  coupled hardware side conditions and known-flag shadow conditions),
  proves its prefix restriction and derives the halted synchronized
  reference certificate from any explicit halting run.
  `MinskyNaN16LiteralX64ReferenceUniversality.v` composes that
  certificate with `nan0s_unified_image_x64_binary_halt_iffN`:
  `X64ReferenceHaltedRunN` packages the binary-HALT witness together
  with the same family's reference/hardware halted certificate, and
  `nan0s_unified_image_x64_reference_halt_iffN` proves source halting
  is equivalent to this reference-augmented certificate under the
  universal full-checker contract (with the embedded initial stack
  `[7]`).
  `MinskyNaN16LiteralX64ReferenceConcrete.v` yields the concrete
  reference-augmented witness `p1_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 [p1_row] p1_start`, with computed checks for
  the p1 safe run, coupled hardware side conditions, shadow flags and
  combined full checker, and the synchronized reference/hardware
  halted certificate.
  `MinskyNaN16LiteralX64ReferenceConcreteLookup.v` adds the analogous
  concrete reference-augmented certificate for the shifted
  lookup-failure source:
  `p1f_r1_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 1)`.
  `MinskyNaN16LiteralX64ReferenceConcreteLookupTwo.v` extends this to
  boundary `R = 2` with `p1f_r2_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 2)`.
  `MinskyNaN16LiteralX64ReferenceConcreteLeft.v` further certifies the
  one-row left-move source:
  `p1l_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 p1l_rows p1l_start`.
  `MinskyNaN16LiteralX64ReferenceConcreteCapstone.v` packages those
  three concrete instances and adds the reverse projection
  `X64ReferenceHaltedRunN_source_halt` together with the unconditional
  concrete equivalences `p1_x64_reference_halt_iff`,
  `p1f_r1_x64_reference_halt_iff`, `p1l_x64_reference_halt_iff`,
  (via `MinskyNaN16LiteralX64ReferenceConcreteWide.v`) the width-two
  instance `p2r_r1_x64_reference_halt_iff`, and (via
  `MinskyNaN16LiteralX64ReferenceConcreteThree.v`) the width-three
  instance `p3r_r0_x64_reference_halt_iff`.
  `MinskyNaN16LiteralX64ReferenceWindow.v` defines the explicit
  32-bit source-window predicate `lic_x64_window_halting`, links it to
  `lic_small_window_halting` and source halting, and proves
  `nan0s_unified_image_x64_reference_window_iffN` directly against the
  window predicate with one combined full-checker contract;
  `nan0s_unified_image_x64_reference_window_iffN_split` exposes the
  three separate component-checker contracts.
  `MinskyNaN16LiteralX64Residual.v` statically discharges the fixture
  program's memory-shape and register-zero preservation obligations
  (`x64_fixture_mem_shape`, `lp_runN_reg0_preserved_safe`,
  `x64_embedded_loop_init_reg0`) and reduces `x64_run_extra` to the
  recursive residual predicate `x64_run_extra_residual`, whose only
  remaining dynamic address obligation is a positive-displacement load
  based on register 7 (`pLD _ 7 imm` with `imm <> 0`); the register-3
  store and all zero-displacement or register-zero cases are discharged
  by `LPReadyN`/register-zero invariance; this is packaged by
  `x64_step_extra_of_fixture_shape`,
  `x64_run_extra_of_residual` and
  `x64_run_extra_of_residual_embedded`.
  `MinskyNaN16LiteralX64ControlResidual.v` statically verifies all
  fixture jump/call target byte offsets and shift-shape programs and
  proves that [lp_k < 4] is preserved along safe runs; it therefore
  reduces `x64_hwr_lp_ok_check` to the residual predicate
  `x64_hwr_lp_stack_residual` (matching return-stack top with the link
  register at `RET` and taken `RETP`, plus the predicate outcome), via
  `x64_hwr_lp_ins_bool_of_fixture`,
  `x64_hwr_lp_ok_check_of_residual` and
  `x64_hwr_lp_ok_check_embedded_of_residual`.
  `MinskyNaN16LiteralX64ShadowResidual.v` proves the shift and call
  offset parts of `x64_ref_lp_shadow_ins_bool` automatically and reduces
  `x64_ref_lp_shadow_check` to `x64_ref_lp_shadow_residual` (known-flag
  readiness at conditional jumps/predicated returns plus return-stack
  depth below eight at calls), packaged by
  `x64_ref_lp_shadow_ins_bool_of_fixture`,
  `x64_ref_lp_shadow_check_of_residual` and
  `x64_ref_lp_shadow_check_embedded_of_residual`.
  `MinskyNaN16LiteralX64ResidualUniversality.v` composes the windowed
  reference equivalence with all three static reductions:
  `nan0s_unified_image_x64_reference_residual_iffN` exposes only the
  dynamic residual contracts `x64_run_extra_residual`,
  `x64_hwr_lp_ok_check_residual` and
  `x64_ref_lp_shadow_check_residual`, using
  `LPReadyN_x64_embedded_loop_init_of_bounds`.
  `MinskyNaN16LiteralX64ResidualCheck.v` gives the direct construction
  `x64_embedded_full_check_of_residuals`: from the three residuals
  along a safe halted embedded run it builds the combined boolean
  full-checker bit `x64_embedded_full_check ... = true`.
  `MinskyNaN16LiteralX64ControlAbstract.v` provides the verified
  finite 135-state abstract control automaton for the fixture:
  `ctrl_table_ok_true` certifies by computation that every abstract
  state satisfies the residual hwr/shadow checks and local pc/r3-class
  conditions and that all over-approximated transitions stay in the
  state set; `ctrl_abs_ok_local`, `ctrl_abs_ok_step` and
  `ctrl_abs_init_ok` expose closure and initial-state membership for
  the concrete simulation proof.
  `MinskyNaN16LiteralX64ControlShape.v` provides the verified indexed
  instruction-shape audit `fixture_prog_full_ins_shape` and
  `fixture_ins_shape_of_nth`, with projections `ins_shape_r15`,
  `ins_shape_r3` and `ins_shape_store` recording all register-15/3
  write shapes and special cell-99/103 store shapes needed by the
  concrete simulation proof.
  `MinskyNaN16LiteralX64ControlSimAux.v` defines the concrete relation
  `CtrlInv` linking an LP state/stack/shadow to an abstract automaton
  state, and proves the predicate/knownness helpers `abs_local_ok_parts`,
  `x64_lp_k_pack_eq` and `x86_pred_holds_lp_eq`.
  `MinskyNaN16LiteralX64ControlResidualSound.v` proves
  `ctrl_residual_sound`: every concrete state satisfying `CtrlInv`
  satisfies both `x64_hwr_lp_stack_residual` and
  `x64_ref_lp_shadow_residual` for its current fixture instruction.
  `MinskyNaN16LiteralX64ControlSimStepAux.v` starts the concrete field
  update decomposition with `lget_lset_neq`, `r15_step_shape` (link
  register follows `r15_after`), `r3_step_shape` (register-3 class
  follows instruction-based `r3_after`) and `special_cells_step_shape`
  (stores preserve special cells 99 and 103), from the static
  instruction-shape audit and special cell-99/103 invariants.
  `MinskyNaN16LiteralX64ControlStepFields.v` packages all non-control
  state-field updates of one fixture step in `ctrl_step_state_fields`:
  LP readiness, `lp_k < 4`, register zero, special cells 99/103, link
  register 15 and the register-3 class.
  `MinskyNaN16LiteralX64ControlStep.v` adds the abstract-successor
  membership helpers and `ctrl_step_sim`; `MinskyNaN16LiteralX64ControlRun.v`
  builds the initial invariant and proves `ctrl_run_residuals` by
  induction, yielding `x64_embedded_loop_residuals`.
  `MinskyNaN16LiteralX64AddressResidual.v` certifies the register-7
  address invariant and proves `x64_run_extra_residual_embedded`.
  `MinskyNaN16LiteralX64Unconditional.v` combines these with
  `x64_embedded_full_check_of_residuals` and proves
  `x64_embedded_full_check_unconditional` and
  `nan0s_unified_image_x64_reference_full_iffN`.
  `MinskyNaN16LiteralX64ReferenceBinary.v` proves
  `X64ReferenceHaltedRunN_of_binary_halt` and
  `X64ReferenceHaltedRunN_iff_binary_halt`, derives
  `nan0s_unified_image_x64_binary_halt_full_iffN`, and packages the
  reference certificates for all existing concrete binary family
  witnesses as `refbin_p1` ... `refbin_p3r`.
  External reference-ISA validation is provided by
  `formal/utm/check_x64_ref_isa_external.py`, which implements an
  independent Python byte-level x86-64 emulator for the used subset and
  checks 39 generated vectors covering every `X64Instr` constructor,
  all eight X64CC condition codes, backward conditional loop
  displacement and the dedicated `cc_o`/`cc_no` encodings.  The six
  CF/ZF conditions are checked exhaustively over all three admissible
  `(ZF,CF)` combinations (`00`, `01`, `10`), exercising both branch
  outcomes; the packed flag value 3 (`ZF=1,CF=1`) is excluded by the
  literal JMP/RETP side condition.  Vector specs also compare the final
  reference memory `ri_mem` at every written dword address, not only the
  register file, flags and stack.
  `MinskyNaN16LiteralX86RefIsaExternalVectors.v` is generated from that
  oracle and proves by computation that the project reference ISA
  reaches the same final RIP, RIP-halt status, RAX/RCX, RSP, ZF/CF,
  every written dword memory cell, and return-stack word on every vector.
  `MinskyNaN16LiteralX86RefIsaConditionAudit.v` separately proves that
  on every admissible flag state (not both ZF and CF set), the
  reference condition codes equal the standard x86-64 definitions for
  all eight `X64CC` values.  Its `x64_std_cc_holds_pjmp_of_preg` and
  `x64_std_cc_holds_pretp_of_preg` theorems additionally connect the
  encoded relocated conditional-jump and predicated-return condition
  bytes to the standard x86 predicate semantics.  Audit metadata
  `formal/utm/data/x64_ref_isa_external_audit.json` records the pass:
  the raw project encoding is now conformant x86-64.  Control transfers
  use position-independent real x86-64 sequences through scratch `R11`:
  `jmp` is `mov r11d, target32; jmp r11`, `call` is
  `mov r11d, target32; call r11`, and `jcc` is an inverted short branch
  over the 9-byte absolute jump body (`cc_o`/`cc_no` use dedicated
  `EB 09`/`EB 00` fixed sequences).  The scratch register is outside the
  modeled guest state and flags are preserved.  The metadata records
  `raw_control_fields_conformant: true`, scratch encoding details, all
  39 raw-encoding and raw-execution matches, the halted-PC convention,
  stack comparison at RSP=64 (including nested call return slots),
  memory-state comparison, shift-count boundaries and condition-code
  scope.  The same
  independent emulator also decodes all 99 guest words from the pinned
  little-endian fixture image, assembles the 1647-byte relocated x86-64
  program, initializes the 4366-word guest memory image, and executes
  the raw software end to end without Coq normalization: the executed
  path covers all 15 guest `InstrP` opcode kinds, runs 62,692 x86
  instructions across exactly the 21,025 guest blocks, halts
  at byte offset 467 (guest pc 28), ends with RSP=64, guest `r1=4357`,
  control cells `(state, head, halt) = (2, 166, 0)`, and emits the
  22-byte PASS string `MTH MINSKY NATIVE PASS`.  The exact relocated
  byte stream has 64-bit polynomial checksum
  `0x437F97D6A6588409` (`acc = (acc*131 + byte) mod 2^64`).  These
  fixture-scale results are recorded under `fixture_scale_validation`
  in the audit metadata and checked by the gate.
  `MinskyNaN16LiteralExternalFixtureAnchors.v` proves the corresponding
  Coq-side numeric anchors in `fixture_external_audit_anchors`:
  4366 literal words, 99 guest instruction words, 1647 encoded x86-64
  bytes, HALT block byte offset 467, the relocated fixture byte-stream
  checksum `0x437F97D6A6588409`, 22 output characters, and the final
  halted PC/output/register/control-cell values.
  `MinskyNaN16LiteralX86RefIsaDynamic.v` composes the LP-initialized
  reference agreement with `x64_ip_dynamic_run_eq_driver`:
  `x64_ref_hwr_dynamic_agreement` relates the dynamic byte-IP loop,
  coupled hardware full state, driver state and independent reference
  run for arbitrary checked programs, and
  `fixture_dynamic_reference_agreement` instantiates this to the fixture.
  `MinskyNaN16LiteralX86RefIsaFullCheckFixture.v` derives the combined
  full-checker bit for the complete 21,025-step fixture from its
  component checkers by
  `x64_embedded_full_check_of_components` /
  `fixture_embedded_full_check_true`, recovers both component checkers
  by prefix restriction, and pairs the full-checker bit with the
  fixture reference/hardware halted certificate in
  `fixture_embedded_full_check_reference_certificate`.
  `MinskyNaN16LiteralX64ReferenceUniversalitySplit.v` proves
  `x64_embedded_full_check_iff_components` (equivalence of the combined
  checker with the exact extra, hardware LP and shadow component
  checkers) and restates the reference-augmented universality theorem
  with separate component-checker contracts as
  `nan0s_unified_image_x64_reference_halt_iffN_split`.
  `MinskyNaN16LiteralMasterCapstone.v` collects the complete fixture
  certificate in `fixture_master_capstone`: canonical VM state and
  control cells, final literal representation, dynamic byte-IP loop,
  coupled hardware, full/component checker bits, independent
  reference-ISA final relation/RIP/halting, driver equality, output
  device, and byte-fetch trace.

## Distance to the unconditional all-source theorem

The dynamic checker contracts are discharged for every safe embedded
run (`x64_embedded_full_check_unconditional`,
`x64_reference_halted_of_native_head_bounds`), and all the concrete
source families now have direct clock-window certificates and
source/byte-level equivalences: `p1`, `p1f` (uniformly in the shifted
boundary), `p1l`, `p1r`, `p1w`, `p2`, `p2r`, `p2s`, `p3r`, `pwr`,
`pwl`, and the canonical always-right source.  The small concrete
instances are covered by `MinskyNaN16LiteralX64SourceClockConcrete.v`,
`MinskyNaN16LiteralX64SourceClockConcreteIff.v`, and
`MinskyNaN16LiteralX64SourceClockBase.v`; the parameterized families
are covered by `MinskyNaN16LiteralX64SourceClockFamily.v` and
`MinskyNaN16LiteralX64SourceClockFamilies.v`.

The generic source-side theorem is
`nan0s_unified_image_x64_source_universality_under_budget`:

  exists T, tape_lo + 2*T + 2 <= 2^32 /\
            lic_source_bounded_halting rows c0 T

implies `left_infinite_eventually_halts rows c0 <->
X64ClockReferenceHaltedRunN p rows c0`.  The direct halt-step API
(`nan0s_unified_image_x64_source_halt_step_to_reference`,
`nan0s_unified_image_x64_source_halt_step_iff`) and the budget
monotonicity lemmas are in `MinskyNaN16LiteralX64SourceBounded.v`.
Bounded reflection
(`X64ClockReferenceHaltedRunN_to_source_halt_bounded`) retains the
source step bound `k <= Kw`.

The x86-64 and 32-bit x86 block proofs now both have source-clock
interfaces.  The x86 track now also has the source-side halt-step API
(`nan0s_unified_image_x86_source_halt_step_to_reference`,
`nan0s_unified_image_x86_source_halt_step_iff`), an existential-budget
universality capstone
(`nan0s_unified_image_x86_source_universality_under_budget`), and
horizon monotonicity (`..._bounded_reference_iff_mono`), mirroring the
x86-64 bounded-source interface.  Its concrete source-clock file now
also proves bounded reference certificates and equivalences for the
parameterized families `p1r`, `p1w`, `p2r`, `p3r`, `pwr`, `pwl`, and
`p1f` at arbitrary horizons satisfying the shared physical budget.  AArch64 formalization has started in
`MinskyNaN16LiteralA64Asm.v` with a little-endian A64 instruction
encoding model for `MOVZ`/`MOVK`/`MOVN`, immediate and LSL#12-shifted
`ADD`/`SUB`/`SUBS`, `ADC`/`SBC` carry arithmetic, register `ADDS`/`SUBS`/`CMP`, register moves, unsigned-offset `LDR`/`STR`, `ADR`/`ADRP`, post-index `LDRB`, logical
register operations (`AND`/`ORR`/`EOR`/`ANDS`), shifted/inverted
logical forms (`LSL`/`LSR`/`ASR` operands, `BIC`, `MVN`), `TST`
aliases (register and shifted), conditional
select `CSEL`/`CSINC`/`CSINV`/`CSNEG` and
`CSET`/`CSETM`/`CINC`/`CINV`/`CNEG`/`CMN`/`NEGS` aliases, register `ADD`/`SUB` and
flag-setting `ADDS`/`SUBS`/`CMP` (including shifted operands),
`MUL`/`NEG`, bitfield extract `UBFX`/`SBFX` (W and X) and extend aliases
`SXTB`/`SXTH`/`SXTW`/`UXTB`/`UXTH`, variable register
shifts (`LSL`/`LSR`/`ASR`, immediate and register; `ROR` register), `REV`/`REV16`, multiply-accumulate
`MADD`/`MSUB`, unsigned/signed divide `UDIV`/`SDIV`, byte/halfword `LDR`/`STR` forms, signed loads `LDRSB`/`LDRSH`/`LDRSW`,
W/X and byte/halfword pre/post-index plus unscaled `LDUR`/`STUR`
forms and `STP`/`LDP`/`STNP`/`LDNP`/`LDPSW` register pairs with
signed-offset, pre-index and post-index addressing,
indexed-register `LDR`/`STR` (W, X, byte and halfword with the scaled
index, plus signed indexed loads),
system counter reads `MRS` (`cntfrq_el0`/`cntvct_el0`), and
unconditional/conditional register and relative branches
(`BR`/`BLR`/`B`/`BL`/`CBZ`/`CBNZ`/`B.cond`, including negative `B`
displacements), `NOP`, `WFI` and `RET`, plus
byte-smoke checks against the AArch64 draft stream.
`MinskyNaN16LiteralA64Exec.v` adds a first executable `A64State` and
`a64_exec` semantics for that subset with NZCV flag semantics and basic
register/memory update lemmas, and `MinskyNaN16LiteralA64Decode.v` adds a word-level decoder
with concrete round-trip smoke checks.  `MinskyNaN16LiteralA64Step.v`
adds little-endian 32-bit instruction fetch (using `unpack_word_le`),
proves that fetching from encoded instruction bytes yields the masked
word and connects to `a64_decode_word` via
`a64_fetch_instr_encoded` / `a64_fetch_instr_encoded_some`, and
appended-program fetch lemmas (`a64_fetch32_append_left`,
`a64_fetch32_append_second`, `a64_fetch_instr_program2_zero`,
`a64_fetch_instr_program2_four`) for locating two consecutive encoded
instructions in a larger byte stream, a symbolic two-step encoded-program
theorem (`a64_step_program2_nop`, `a64_step_program2_wfi_second`,
`a64_run2_program_nop_wfi_smoke`) showing `NOP; WFI` halts at PC=4 with
arbitrary trailing bytes, a three-instruction extension
(`a64_fetch_instr_program3_eight`, `a64_step_program3_nop_second`,
`a64_step_program3_wfi_third`, `a64_run3_program_nop_nop_wfi_smoke`, with arbitrary-state extension
`a64_run3_program_nop_nop_wfi_any_state`), and a symbolic indirect-jump
program (`a64_step_branch_program_adr`, `a64_step_branch_program_br`,
`a64_step_branch_program_wfi`, `a64_run3_branch_program_adr_br_wfi_smoke`)
showing encoded `ADR X0,#8; BR X0; WFI` computes 8, branches indirectly
to PC=8, and halts there.
locating the third instruction at offset 8 and showing
`NOP; NOP; WFI` halts at PC=8, generic state-relative fetch/step lemmas
(`a64_fetch_instr_mem_pc0`, `a64_fetch_instr_mem_program2_zero`,
`a64_fetch_instr_mem_program2_four`, `a64_fetch_instr_mem_program3_eight`,
`a64_step_program2_nop_state`, `a64_step_program2_wfi_second_state`,
`a64_run2_program_nop_wfi_any_state`) for arbitrary initial registers,
and adds a
PC-indexed `fetch -> decode -> exec` step, and concrete two-instruction smoke
runs against the AArch64 draft bytes, including an eight-instruction
sequence that exercises MOVZ and STR and checks PC, registers and
memory, plus NOP/RET/BR/B step smoke checks, conditional branch and
register-move smoke checks, a signed SUBS/B.NE countdown loop smoke
run, a full execution of the 14-word draft smoke program (81 steps,
including `ADR`, post-index `LDRB`, the countdown loop and the final
self-branch, ending with `x4 = 0x4A`, `w5 = 0`, `ZF = true` and the
last byte written to `0x09000000`), verifies the recorded UART output
list equals the full `"NaN/0S A64 READY\r\n"` byte sequence, and has
fetch-to-step lemmas for NOP, RET and BR, and step smoke tests for the
indexed-register load/store forms, `UBFX`, variable register shifts and
`REV`/`REV16`, `MADD`/`MSUB`, `UDIV` (including divide-by-zero),
`SBFX` sign-extension, `MOVN` inverted immediates, `BL`/`BLR` link and negative `B` smoke paths,
`ADR`/`ADRP` PC-relative page addressing,
`SXTB`/`SXTH`/`SXTW`/`UXTB`/`UXTH` extend
aliases, byte/halfword immediate and halfword indexed
load/store smoke paths (with corrected W/X scaled-index semantics), and
`ADDS`/`SUBS`/`CMP` register flag-setting smoke paths, signed-load
sign-extension smoke paths (`LDRSB`/`LDRSH`/`LDRSW`, immediate and
indexed), byte/halfword pre/post-index and unscaled `LDUR`/`STUR` smoke paths
(including negative `imm9`), `STP`/`LDP`/`STNP`/`LDNP`/`LDPSW` pair smoke paths, and immediate
`LSL`/`LSR`/`ASR` encode/decode/step smoke paths sharing the UBFM/SBFM
bitfield encodings with `UBFX`/`SBFX`, plus W/X post-index
load/store smoke paths (including negative `imm9`), byte-indexed
`LDRB`/`STRB` smoke paths, and shifted/inverted
logical-register smoke paths (`ORR ... LSL`, `BIC`, `MVN`),
`TST`/`CMN`/`NEGS`/`CSETM`/`CINC`/`CINV`/`CNEG` alias smoke paths, `ADC`/`SBC`
carry/overflow smoke paths, and
conditional-select/`CSET`/`CSINV`/`CSNEG` smoke paths, and shifted register
`ADD`/`SUB`, shifted flag-setting `ADDS`/`SUBS`/`CMP` and
signed-divide smoke paths, signed-condition NZCV smoke
paths (`CMP` overflow/sign flags and `B.LT`/`B.GE`), a `WFI`
halted-state smoke check that freezes further `a64_run` steps, and
generic `a64_run` algebra lemmas (step decomposition, addition,
commutation with `a64_step`, halted freezing, and post-halt extension),
state-carried counter reads via `MRS`, register rotate `ROR`, and
encoded-word step characterizations (`a64_step_encoded_some`, plus control/noncontrol
specializations), plus first encode-decode round-trip and symbolic
encoded NOP/WFI fetch/step/run lemmas (`a64_decode_encode_nop`,
`a64_decode_encode_wfi`, `a64_decode_encode_ret`, plus bounded-register
round-trips `a64_decode_encode_br`, `a64_decode_encode_mrs_cntfrq`,
`a64_decode_encode_mrs_cntvct`, `a64_decode_encode_mov_w_reg`,
`a64_decode_encode_mov_x_reg`, `a64_decode_encode_rev16`,
`a64_decode_encode_rev`, `a64_decode_encode_neg_reg`,
`a64_decode_encode_cmn_reg`, `a64_decode_encode_negs`,
`a64_decode_encode_tst_reg`,
`a64_step_encode_nop`, `a64_step_encode_wfi`,
`a64_run_encode_wfi_after_step`).
It also defines arbitrary encoded instruction lists
(`a64_program_bytes`/`a64_program_mem`), proves the general
byte/nth and PC=4k fetch theorems
(`a64_byte_program_nth`, `a64_fetch32_program_nth`,
`a64_fetch_instr_program_nth`), packages a generic decode-indexed
step theorem (`a64_step_program_nth` and its control/noncontrol
specializations), and uses it to prove the symbolic
`MOVZ W1,#0x09000000; MOVZ W0,#0x4F; STR W0,[X1]; WFI` program
(`a64_run4_uart_program_any_state`) writes `0x4F` to the UART
output/memory and halts at PC=12 from any nonhalting state with a
matching program image, including after the intervening memory store.
It further proves the symbolic countdown loop
`CBZ W5,+12; SUB W5,W5,#1; B -8; WFI`
(`a64_run_countdown_program`): from any nonhalting state at PC=0 whose
register 5 holds `k < 2^32` and whose memory is the encoded loop plus
arbitrary trailing bytes, `3*k+2` steps halt at PC=12 with register 5
equal to zero, preserving memory and UART output.  This includes the
32-bit decrement arithmetic (`a64_sub_w_pred`), branch-target
evaluation, and zero-test semantics.
It also proves the symbolic accumulator loop
`CBZ W5,+16; ADD W6,W6,#1; SUB W5,W5,#1; B -12; WFI`
(`a64_run_sum_program`): from any nonhalting state at PC=0 with
registers 5 and 6 holding `k` and `m`, with `m+k < 2^32`, `4*k+2`
steps halt at PC=16 with register 5 zero, register 6 equal to `m+k`,
and memory/UART output preserved.  This adds `a64_add_w_succ` for
the 32-bit increment path alongside the decrement and branch lemmas.
It also proves the symbolic UART output loop
`CBZ W5,+16; STR W6,[X1]; SUB W5,W5,#1; B -12; WFI`
(`a64_run_output_program`): from any nonhalting state at PC=0 with
`X1 = 0x09000000`, register 5 holding `k < 2^32`, register 6 holding
a byte `b < 256`, and memory agreeing with the encoded loop everywhere
except the UART word, `4*k+2` steps halt at PC=16, append `b` to the
UART output exactly `k` times (`repeat b k`), preserve the UART-word
overwrite invariant (`a64_uart_overwrite_ok`), and clear register 5.
This adds `a64_fetch32_output_nth`/`a64_fetch_instr_output_nth` to
keep instruction fetch intact across repeated stores to `0x09000000`.
It also proves a counting output loop
`CBZ W5,+20; STR W6,[X1]; ADD W6,W6,#1; SUB W5,W5,#1; B -16; WFI`
(`a64_run_count_program`): from a nonhalting state at PC=0 with
`X1 = 0x09000000`, counter `k`, byte register `m`, and `m+k <= 256`,
`5*k+2` steps halt at PC=20 with counter zero, register 6 equal to
`m+k`, and output extended by the sequence
`a64_counting_output m k = [m; m+1; ...]`; the UART-overwrite invariant
is preserved.  This adds the generic seven-instruction fetch helper
`a64_fetch32_program_uart_overwrite` and its decoder bridge
`a64_fetch_instr_program_uart_nth`.
It further proves a memory-blob output loop
`CBZ W5,+20; LDRB W6,[X2],#1; STR W6,[X1]; SUB W5,W5,#1; B -16; WFI`
(`a64_run_blob_program`): from a nonhalting state at PC=0 with
`X1 = 0x09000000`, `X2 = 24 + off`, counter `k` starting at an offset
`off` into a byte list `data` embedded after the 24-byte program,
with `k < 2^32`, `24 + off + k < 2^64`, all touched addresses avoiding
`0x09000000`, and every data byte below 256, `5*k+2` steps halt at
PC=20, advance `X2` to `24 + off + k`, and append
`a64_blob_output data off k` (`nth off`, `nth (off+1)`, ...) to the
UART output while preserving the UART-overwrite invariant.  This
includes the post-index pointer increment lemma `a64_add_signed9_one`,
64-bit masked-address bound lemmas, and byte-list extraction
`a64_load_bytes_append_nth` / `a64_blob_mem_nth`.
It also proves a flag-setting countdown loop
`SUBS W5,W5,#1; B.NE -4; WFI`
(`a64_run_flag_loop`): from a nonhalting state at PC=0 with
register 5 holding `0 < n < 2^32`, exactly `2*n+1` steps halt at
PC=8 with register 5 zero, ZF true, and memory/output preserved.
This exercises the `SUBS` immediate NZCV path
(`a64_step_flag_subs`), the conditional branch condition and backward
target (`a64_step_flag_bne_taken`/`..._not_taken`), and the `ZF`
zero tests `a64_step_flag_sub_one_zf`/`a64_step_flag_sub_succ_zf`.
A concrete blob-loop capstone (`a64_blob_demo_run`) proves that the
24-byte loop plus the 18-byte embedded message
`"NaN/0S A64 READY\r\n"` halts at PC=20 after `5*18+2` steps and
outputs exactly that message, with register 5 zero and the UART
invariant preserved.
It also proves a symbolic byte-fill loop
`CBZ W5,+16; STRB W6,[X2],#1; SUB W5,W5,#1; B -12; WFI`
(`a64_run_fill_program`): from a nonhalting state at PC=0 with code
memory preserved on the 20-byte program prefix, counter `k`, byte
`b < 256`, `X2 = 20 + off`, and safety bound
`20 + off + k < 2^64`, `4*k+2` steps halt at PC=16, leave register 5
zero, advance `X2` to `20 + off + k`, write `b` into every address
`20 + off + j` for `j < k`, leave all other addresses unchanged, and
preserve the code-prefix invariant.  This adds
`a64_fetch32_code_ok`/`a64_code_ok_set_fill_byte` for code-fetch
preservation across stores outside the program prefix.
A concrete fill capstone (`a64_fill_demo_run`) runs the loop for
`k = 8`, `b = 0x2A`, `off = 0`, proving PC=16, counter zero, pointer
`X2 = 28`, bytes `20..27` all `0x2A`, and preservation outside that
range from any trailing memory list.
It also proves a symbolic byte-copy loop
`CBZ W5,+20; LDRB W6,[X2],#1; STRB W6,[X3],#1; SUB W5,W5,#1; B -16; WFI`
(`a64_run_copy_program`): from a nonhalting state at PC=0 with source
pointer `X2 = 24+src_off`, destination pointer `X3 = 24+len(data)+dst_off`,
counter `k`, source memory agreeing with `data` on the source range,
bytes below 256, and bounds `src_off+k <= len(data)` and
`24+len(data)+dst_off+k < 2^64`, `5*k+2` steps halt at PC=20, clear
register 5, advance both pointers by `k`, copy the source range to
`24+len(data)+dst_off .. +k-1`, preserve all bytes outside the
destination range, and preserve the 24-byte code-prefix invariant.
This adds `a64_fetch32_copy_code_ok`, `a64_fetch_instr_copy_nth`, and
`a64_copy_code_ok_set_byte`.
A concrete copy capstone (`a64_copy_demo_run`) copies the first four
bytes of the embedded list `[11;22;33;44;55;66;77;88]` from `24..27`
to `32..35`, with output registers `X2 = 28`, `X3 = 36`, and all
outside-destination bytes preserved.
The unsigned-offset X-form memory addressing scaling was also corrected:
`LDR X`/`STR X` now use `a64_offset_addr_x` with `imm12 << 3` scaling
(instead of the W-form `<< 2`), with new `a64_exec_ldr_x_reg` /
`a64_exec_str_x_mem` lemmas and concrete `LDR/STR X` unsigned-offset
step smokes.
WZR/XZR source semantics were added for logic/logical-shift, CSEL/CSINC/
CSINV/CSNEG aliases, CBZ/CBNZ tests, and all store forms via
`a64_read_zr` (`if r = 31 then 0 else a64_reg s r`); stores of `WZR`
now write zero instead of the SP cell, and `MVN Wd,WZR`/`CSET` are
tested with a nonzero SP cell (`a64_step_mvn_w_sp_smoke`,
`a64_step_cset_eq_sp_smoke`), while `a64_str_w_idx_smoke` verifies a
`WZR` store writes zero. SP-context base addressing/writeback remains
represented by the register-31 cell.
The immediate `STRB` form now mirrors writes to `0x09000000` into the
UART output list through `a64_store_byte`, matching the native
`strb w13,[x24]` UART path (post/pre/unscaled/indexed `STRB` retain
memory-only semantics). `a64_store_byte_mem_eq`/`a64_store_byte_other` give the memory
semantics and `a64_step_strb_uart_smoke` verifies one-byte output and
memory update.
The `UBFX` immediate encoder/decoder was corrected to match the
`UBFM` field layout: `imms = lsb + width - 1`, decoded width
`imms - lsb + 1`, with the `imms+1 = immr` LSL alias and registered
`UBFX` well-formedness bound `lsb + width <= width-of-register`.
New smokes cover a nonzero-`lsb`, non-32 `UBFX`
(`a64_encode_ubfx_lsb_smoke`, `a64_decode_ubfx_lsb_smoke`,
`a64_step_ubfx_lsb_smoke`, and the corrected X-word encoding).
A new helper module (`MinskyNaN16LiteralA64Helpers.v`) starts the
native dispatcher tower: it encodes the native `mkhead` leaf routine as
an A64 program (`a64_mkhead_program`) and proves the symbolic run
`a64_run_mkhead_program`, showing that seven steps compute the header
word from the two extracted class bits, preserve memory/output/halted
state, and return through register 30.
The follow-up helper module (`MinskyNaN16LiteralA64Cls.v`) encodes
the native `cls` leaf routine as `a64_cls_program` and proves the
symbolic ten-step run `a64_run_cls_program`: it extracts bits 3 and 15,
reconstructs the expected 16-bit header, compares it with the input,
and branches either to the two-bit class result or to `0xFFFFFFFF`,
preserving memory, output, halted status, and returning through x30.
`MinskyNaN16LiteralA64HeadClass.v` closes the algebraic loop between
the two helpers: `a64_head_class_roundtrip` proves every class below
four maps through `a64_mkhead_head` to a valid header and back through
`a64_cls_success`, while `a64_class_head_roundtrip` proves each of the
four valid headers classifies to its class and reconstructs the same
header; two invalid-header checks (`0x7FF0`, `0x7FFF`) yield `false`.
`MinskyNaN16LiteralA64Guest.v` begins the native dispatcher memory
layout layer: it fixes the native guest register-table base
`0x43F00000` (with guest memory base `0x44000000` and UART base
`0x09000000`), proves the scaled index address formula
`a64_guest_reg_idx_addr` and injectivity of the 16 slots, and proves
the exact `ldr w?, [x21, x9, lsl #2]` / `str w?, [x21, x9, lsl #2]`
read, write, and frame lemmas used by the dispatcher handlers.  It
also defines the register-table invariant `A64GuestRegsOk` linking
the A64 memory cells to a 16-word guest register list, proves the
load projection `a64_guest_regs_ok_ldr_w_idx_value`, load frame
preservation, and the exact `lset_word` update relation
`a64_guest_regs_ok_str_w_idx`.  The guest-memory half of the layout is
scaffolded by `a64_guest_cell_addr`, the indexed `ldr x` / `str x`
read/write/frame lemmas for `[x19, rm, lsl #3]`, and the bounded
memory invariant `A64GuestMemOk` with its cell-load projection and
load-frame preservation.  For bounded 64-bit cells, `a64_guest_cell_addr_of_nat`
expresses the native address as `0x44000000 + 8*a` and
`a64_guest_cell_addr_inj` proves injectivity on the 4366-word image
range; `a64_guest_mem_ok_str_x_idx` gives the exact frame/update
relation for storing a 64-bit cell.  `A64GuestStateOk` combines the
native guest-memory base, guest PC and flag cells, register table, and
bounded memory cells into one dispatcher-state invariant relative to
`LPState`; projection lemmas expose loads of guest registers and memory
cells, and `a64_guest_state_ok_str_w_guest_reg` proves that a
`str w?,[x21,x9,lsl#2]` step preserves the invariant while updating
exactly one `lset_word` guest register slot (using disjointness of the
register and memory layouts).  `MinskyNaN16LiteralA64Handlers.v`
begins handler-level proofs with the native `h_jmp` fragment
(`mov w20, w11; b loop`): `a64_run_h_jmp_program` proves a two-step
symbolic run updates the guest PC field, preserves `A64GuestStateOk`,
and reaches the branch target while leaving memory/output/halted state
unchanged.  It also proves the native `h_movi` handler fragment
(`str w11,[x21,x9,lsl#2]; b loop`): fetch preservation across the
guest-register-table store (`a64_guest_str_w_idx_fetch32_4`) supports
`a64_run_h_movi_program`, which updates the selected guest register
via `lset_word`, preserves `A64GuestStateOk`, reaches the branch
target, and leaves halted/output state unchanged.  It also proves the
five-instruction native `h_movhi` handler
(`ldr w13,[x21,x9,lsl#2]; ubfx w13,w13,#0,#16;
orr w13,w13,w11,lsl#16; str w13,[x21,x9,lsl#2]; b loop`) via
`a64_run_h_movhi_program`, using the generic small-code fetch
preservation lemma and updating the guest register slot with the
composed extract/orr value.  `a64_run_fin_z_program` proves the native
`fin_z` tail (`str w2,[x21,x9,lsl#2]; cmp w2,#0; cset w22,eq;
lsl w22,w22,#1; b loop`): it stores the low-32 result, evaluates the
comparison through `a64_zf`, packs the new `k = 2*Z` flag byte via
`a64_guest_lp_set_k`, and reaches the branch target with the state
invariant preserved.  `a64_run_fin_zl_program` proves the native shared
`fin_zl` tail (`str w2; cmp w2,#0; cset w4,eq; lsl w4,w4,#1;
orr w22,w4,w3; b loop`), updating the guest register and packing the
new flags cell as `k = 2*Z + L` where `L` is the tested bit 0 of `w3`.
`MinskyNaN16LiteralA64Handlers.v` also proves the three native shift
handlers (`ubfx w14,w11,#0,#5; ldr w13,[x21,x10,lsl#2];
lsl/lsr/asr w2,w13,w14; b fin_z`) in one parametric theorem
`a64_run_h_shift_program`, which computes the low-32 shifted guest
register value and preserves the dispatcher state invariant.
`a64_run_h_addsub_program` covers the native `h_add` / `h_sub` prefix
(`ldr w13; ldr w14; adds/subs w2,w13,w14; cset w3,cs/cc; b fin_zl`),
proving the low-32 add/sub result, the carry-derived `w3` bit, and
preservation of `A64GuestStateOk`.  `a64_run_h_cmp_program` proves
the native unsigned `h_cmp` handler (`ldr w13; ldr w14; cmp w13,w14;
cset w3,eq; lsl w3,#1; cset w4,lo; orr w22,w3,w4; b loop`),
packing the comparison flags as `k = 2*Z + (a < b)` in the guest
flag cell and preserving the dispatcher state invariant.
`a64_run_h_ld_program` proves the native guest-memory load handler
(`ldr w13; add w13,w13,w11; and w13,w13,w23; ldr x1; ubfx x1,x1,#16,#32;
str w1,[x21,x9,lsl#2]; b loop`): it computes the masked guest cell
index, projects the cell through `A64GuestMemOk`, extracts bits 16–47,
stores the result into the destination guest register, and preserves
the dispatcher invariant.  The storage-side counterparts are prepared:
`a64_guest_cell_addr_nat_neq_small`,
`a64_guest_str_x_idx_fetch32_of_nat`, and
`a64_guest_mem_ok_str_x_idx` prove code-fetch preservation and the
`A64GuestMemOk` update relation for 64-bit guest-cell stores.
`a64_run_h_tick_program` proves the native timer handler (`mrs` counter
and frequency, `movz`/`mul`/`udiv`, `str w13,[x21,x9,lsl#2]`, `b loop`),
writing the low-32 scaled counter value into the selected guest register
while preserving the dispatcher invariant.
`a64_run_h_jmpf_program` proves the native far-jump handler
(`ubfx w2,w6,#0,#24; and w20,w2,w25; b loop`) and updates the guest PC
field to the masked 24-bit immediate target while preserving the rest
of the dispatcher state invariant.  `a64_run_h_cmps_program` covers
the signed-comparison twin `h_cmps`, packing
`k = 2*Z + (N != V)` from the `CSET w4,lt` path while preserving the
same invariant.  `a64_run_h_st_program` proves the native guest-memory
store handler (`ldr w13; add w13,w13,w11; and w13,w13,w23;
ldr w2,[x21,x9,lsl#2]; movz x1,#0x7FF8,lsl#48; movk x1,#0xF87F;
orr x1,x1,x2,lsl#16; str x1,[x19,x13,lsl#3]; b loop`): it reconstructs
the class-10 NaN word `nan_mkwordN (r[d]) 10`, updates the selected guest
memory cell through `mem_setN`, preserves the guest register table and
code fetch, and maintains the dispatcher invariant.
`a64_run_h_ret_program` and `a64_run_h_jmpr_program` prove the native
return and register-jump handlers: they load the saved PC (from slot 15
or the selected guest register), mask it through `w25`, update the guest
PC field, and reach the branch target while preserving the dispatcher
state invariant.  The fixed slot-15 store helper
`a64_guest_state_ok_str_w_guest15` underpins calls and call-through-
registers as well.  `a64_run_h_call_program` proves the native call
handler (`str w20,[x21,#60]; mov w20,w11; b loop`): it saves the current
guest PC into register slot 15, switches the guest PC to the target
immediate, preserves dispatch state, and holds up under the code fetch
after the store.  `a64_run_h_nop_program` proves the one-instruction
`h_nop` branch handler.  `a64_run_h_callr_program` proves the native
call-through-register handler (`str w20,[x21,#60];
ldr w20,[x21,x10,lsl#2]; and w20,w20,w25; b loop`), combining the
return-slot store with the masked register jump while preserving the
dispatcher invariant and code fetch after the store.
`a64_run_h_addi_program` proves the native signed-16 immediate add
prefix (`ldr w13; sbfx w14,w11,#0,#16; adds w2,w13,w14; cset w3,cs;
b fin_zl`).  `a64_run_h_mul_program`, `a64_run_h_mulhu_program`, and
`a64_run_h_mulh_program` prove the native multiply family prefixes
(low-32 multiply, high-32 unsigned multiply with `lsr`, and signed
high-32 multiply with two `sbfx` and `asr`), leaving the shared `fin_z`
tail to the later dispatcher composition.  `a64_run_h_bswapm_program`
proves the native indexed-memory byte-swap operation
(`ldr w13; add; and; ldr x1; rev x1,x1; str x1; b loop`): it reads the
selected guest word, reverses all eight bytes, writes it back through
`mem_setN`, preserves the guest register table and code fetch, and
maintains the dispatcher invariant.  `a64_run_h_putc_program` proves
the native single-character UART output handler when the busy bit is
clear: it reads the selected guest register byte, polls the UART status
word, writes the byte through `a64_store_byte`, appends it to the output
stream, and preserves the guest-state invariant and branch target
despite the UART store.  `a64_run_h_bool_program` proves the 24-step
native boolean truth-table handler: loading two guest words, building
complements and the four table-selected product terms (`ubfx`/`neg`/
`and`) and combining them with `orr` into register `w2` before branching
to `fin_z`, while preserving the dispatcher state invariant.
`a64_run_h_vpeek_in` and `a64_run_h_vpeek_out` prove both paths of the
native console-cell peek handler: in-range indices load the indexed
halfword from the console memory, store it into the destination guest
register and branch back to the loop, while out-of-range indices take
the bounds-check branch without touching state; both preserve the
dispatcher invariant and code fetch.  `a64_run_h_keyq_busy` proves the
busy-status path of the native nonblocking key/status handler: when the
UART status bit 4 is set, it stores zero into the destination guest
register, preserves the dispatcher invariant and code fetch across the
store, and branches to PC 48.  `a64_run_h_keyq_eq` and
`a64_run_h_keyq_neq` prove the ready-read branches: the selected UART
byte is compared against `0x7F`, storing either the constant `8` or the
raw byte into the destination guest register, preserving the dispatcher
invariant and code fetch across the guest-table store.  Together these
cover all three paths of the native nonblocking key/status handler.
`a64_run_h_key_eq` and `a64_run_h_key_neq` prove the ready-read paths of
the blocking native key handler: once the UART status bit 4 is clear,
it branches into the shared read sequence, compares the byte with
`0x7F`, and stores either the constant `8` or the raw byte into the
destination guest register while preserving the dispatcher invariant
and code fetch; the busy wait loop is left unmodelled like the UART
busy loops above.  `a64_run_h_vpoke_out` and
`a64_run_h_vpoke_eq` prove the two no-op branches of the native virtual
console poke prefix: out-of-range cell indices branch directly back to
the dispatcher, and an in-range cell whose stored halfword already
equals the low 16 bits of the source guest word takes the equality
branch without changing memory or output; the foreground path that
stores a changed cell and calls `emit_cell` is left to subroutine
composition.  `a64_run_h_dispset_high` and
`a64_run_h_dispset_not_sentinel` prove the two no-op exits of the native
display-reset prefix: a selector word with any nonzero upper sixteen
bits branches immediately to the dispatcher, and a selector whose high
half is zero but whose low byte is not the `0x13` sentinel skips the
clear/emit sequence and branches back as well; the foreground clear
loop and escape-sequence output are left to subroutine composition.
`a64_run_h_bcopy_zero` and `a64_run_h_bfill_zero` prove the common
zero-length exit of the native bulk-copy and bulk-fill handlers: after
loading the destination, source, and count words into scratch registers,
a zero count branches directly back to the dispatcher without touching
guest memory or output; nonzero loop bodies are left for later loop
induction.  The native word-store handler program
(`a64_h_stw_program`) embeds the `mkhead` routine after its main code,
and `a64_run_h_stw_mkhead` re-proves the seven-step `mkhead` call at
that non-zero code offset, returning to the saved link register while
preserving the handler scratch state and code memory.  The prefix and
between-call lemmas `a64_run_h_stw_to_call1` and
`a64_run_h_stw_after_call1` execute the surrounding handler instructions
with the callee effects abstracted, computing the masked guest address,
the class nibble halves, the payload word, and the shifted high header
while preserving `A64GuestStateOk` and code memory.
`a64_run_h_stw_tail` executes the post-call path that byte-reverses the
low class head, combines it with the shifted high head and the payload,
stores the resulting 64-bit cell through the guest-memory update helper,
and branches to the dispatcher while preserving code fetch across the
guest store.  Composing the three phases with both embedded `mkhead`
calls, `a64_run_h_stw_program` proves the full 29-step native word-store
handler: it computes the masked guest address and two-header word,
updates the guest memory at that cell, and preserves `LPState` layout,
halt status, and output.  The native load-normal handler program
(`a64_h_ldn_program`) embeds the `cls` routine after its main code, and
`a64_run_h_ldn_cls` re-proves the ten-step `cls` call at that non-zero
code offset, including both valid and invalid classification returns,
while preserving the handler's address, saved class, destination index,
and guest-layout registers.  The phase lemmas
`a64_run_h_ldn_to_call1` and `a64_run_h_ldn_after_call1` execute the
surrounding load-normal instructions around the two `cls` calls: they
compute the masked guest cell address, load the guest cell, extract the
high and byte-swapped low header halves, save the high-width register,
and preserve `A64GuestStateOk` and code memory.
`a64_run_h_ldn_post_success` executes the valid-class branch after the
second `cls` return: both `<= 3` comparisons fall through, the high
class is shifted into bits 2–3, OR-ed with the low class, stored into
the destination guest register, and the branch back to the dispatcher
is taken while preserving code fetch across the guest-table store.
`a64_run_h_ldn_bad_block` proves the shared invalid-class block that
materializes `0xFFFFFFFF`, stores it into the destination guest
register, and branches back.  `a64_run_h_ldn_post_bad_high` covers the
direct branch to that block from a high-half classification result of
`0xFFFFFFFF`, and `a64_run_h_ldn_post_bad_low` covers the fall-through
first comparison followed by a low-half result of `0xFFFFFFFF`; both
preserve the guest state layout, halt status, and output.
`a64_run_h_ldn_after_both_calls` composes the prefix, both embedded
`cls` calls, and the between-call phase to reach the post-second-call
state at PC 40 with the saved high class and computed low class.
`a64_run_h_ldn_success` then proves the full 38-step valid-class
handler run: it classifies both 16-bit header halves, combines them
into the class nibble, stores it in the destination guest register,
and branches back; `a64_run_h_ldn_bad_high` and
`a64_run_h_ldn_bad_low` prove the 35-step and 37-step invalid-class
paths that store `0xFFFFFFFF`, preserving guest layout, halt status,
and output in every branch.  `a64_run_h_ldb_program` proves the
native byte-load handler (`ldr w13; add w2; lsr w3,#2; and w3,w23;
ldr x1; ubfx x1,#16,#32; ubfx w4,w2,#0,#2; lsl w4,#3;
lsr w1,w1,w4; ubfx w1,#0,#8; str w1,[x21,x9,lsl#2]; b loop`): it
computes the masked cell index, extracts the selected byte of the
payload, stores it into the destination guest register, and preserves
the dispatcher state invariant.  `a64_run_h_divu_nz` and
`a64_run_h_divu_z` prove both paths of the native unsigned-division
handler: the nonzero branch computes `udiv w2,w13,w14` before branching
to `fin_z`, while the zero-divisor branch stores zero into the
destination guest register, sets the guest flags cell to `3`, and
returns to the dispatcher loop, with code fetch preserved across the
guest-table store.  `a64_run_h_modu_nz` and `a64_run_h_modu_z` cover
the unsigned-remainder handler analogously: the nonzero path computes
`udiv w3,w13,w14` and `msub w2,w3,w14,w13`, while the zero-divisor path
stores the dividend into the destination guest register, sets the
guest flag word to `3`, and branches back to the dispatcher.
`a64_run_h_dispq_program` proves the small console-query handler
(`movz w2,#3,lsl#16; movz w3,#0x1950; orr w2,w2,w3;
str w2,[x21,x9,lsl#2]; b loop`), writing the constant display query
word into the destination guest register while preserving the state
invariant and code fetch.  `a64_run_h_stb_program` proves the 20-step
native byte-store handler (`ldr w13; add; lsr; and; ldr x1;
ubfx x1; ubfx w4; lsl w4; movz w5,#255; lsl w5; bic w1; ldr w6;
ubfx w6; lsl w6; orr w1; movz/movk head; orr x7; str x7; b loop`):
it loads the guest word, clears and inserts the selected byte in bits
16–47, rewrites the class-10 head, stores the updated 64-bit cell via
`mem_setN`, preserves the guest register table and code fetch, and
maintains the dispatcher invariant.
`a64_run_uart_c_program` starts the shared native console helper
proofs.  It proves the ready-status path of the five-instruction
`uart_c` routine (`ldr w14,[x24,#0x18]; ubfx w14,w14,#5,#1;
cbnz w14,uart_c; strb w0,[x24]; ret`): it writes the low byte of `w0`
to the UART, appends it to the output stream, preserves the guest state
invariant, code fetch, `x0`, `x24`, `x29`, and the link register `x30`
(and every register other than the scratch `w14`), and returns through
`x30`.  `a64_store_byte_fetch32_of_nat` records
code-fetch preservation across the UART byte store.
`a64_fetch32_program_uart_nth_at`, `a64_fetch_instr_program_uart_nth_at`,
`a64_step_program_uart_nth_noncontrol`, and
`a64_step_program_uart_nth_control` generalize program fetch and stepping
under the UART-overwrite invariant, so embedded helpers remain executable
after earlier UART output stores; the `uart_c` ready-path theorem is
proved under that invariant rather than exact program memory.
The embedded `esc_br` layout (`a64_uart_c_program` followed by the
six-instruction `esc_br` body) is introduced with
`a64_program_bytes_app`/`a64_program_mem_app` layout lemmas.
`a64_run_esc_br_to_call1` executes the initial `mov x29,x30`, `movz
w0,#0x1B`, and backward `bl` to the embedded UART helper, and
`a64_run_esc_br_between_calls` executes the second `movz w0,#0x5B` and
backward `bl`, preserving the UART-overwrite invariant across the
helper calls.  `a64_run_esc_br_program` composes both embedded `uart_c`
calls with the two save/jump phases and the final `br x29`, proving the
complete 16-step escape-prefix helper: it emits `0x1B` and `0x5B`
through the UART, preserves `A64GuestStateOk`, halt status, the
UART-overwrite invariant, and `x24`, and returns through the saved
caller link while leaving `x29` holding the masked entry return
address.  For checking economy the composition is split into
`a64_run_esc_br_after_call1` (first three code steps plus the first
`uart_c` call and status preservation) and
`a64_run_esc_br_second_call` (the second two code steps plus the second
`uart_c` call), with `a64_run_esc_br_final_step` isolating the final
`br x29` step and `a64_run_esc_br_16_eq` relating the 16-step run to
the expanded `a64_step (a64_run 7 (a64_run 8 s))` form used by
`a64_run_esc_br_program`; `a64_run_esc_br_program_16` restates the
same result directly in terms of `a64_run 16%nat s`, and
`a64_run_esc_br_total_split` records an earlier split form used during
checking.  `a64_run_vga2ansi_program` proves the eight-instruction
`vga2ansi` leaf helper: it extracts and repositions the low three VGA
colour bits (`ubfx`/`lsl`/`orr`), returns through `x30`, preserves
`A64GuestStateOk`, memory, output, and all registers other than the
scratch `w2`, `w4`, and `w5`, and leaves `w2` equal to
`a64_vga2ansi_value` of its input.
The embedded `pdec` helper (`a64_pdec_program`, with `uart_c` first and
the eleven-instruction decimal-print body after it) is proved by
`a64_run_pdec_program_zero` and `a64_run_pdec_program_nonzero`.  The
five-step `a64_run_pdec_prefix` executes the prologue, division by ten,
and conditional branch; the zero-tens path completes in 14 steps and
the nonzero-tens path in 21, emitting one or two ASCII digits defined
by `a64_pdec_tens`, `a64_pdec_ones`, and `a64_pdec_digit` through the
embedded `uart_c` calls.  `a64_run_pdec_suffix_pre`,
`a64_run_pdec_final_step`, and `a64_run_pdec_suffix` isolate the common
remainder/add/return-call suffix and final `br x29`; both main proofs
preserve `A64GuestStateOk`, halt status, the UART-overwrite invariant,
`x24`, the saved return address in `x29`, the final link value `x30=60`,
and UART readiness across the emitted digits.
`a64_pdec_tens_of_nat`, `a64_pdec_ones_of_nat`, and
`a64_pdec_digit_of_nat_small` identify those values for inputs `n<100`
with floor division by ten, remainder modulo ten, and ASCII digit
`n+48` for single digits, respectively.
It does not yet have a general decode/encode theorem, a refinement
layer to `lp_execN`, or a full dispatcher tower; those remain the next
A64 steps.

Thus the remaining gap to an unrestricted all-source theorem is the
existence of such a finite physical budget for every halting source.
For the current 32-bit literal block, the two bounds are genuine:
`LPReadyN_x64_embedded_loop_init_Sm_iff` proves readiness of the
embedded loop initializer is equivalent to `S m < 2^32`, while the
tape/address envelope retains `tape_lo + tn <= 2^32` (and the fixed
264-cell main-exit layout requirement).  Closing the unrestricted
statement therefore requires extending the current 32-bit counter and
addressed-block encoding rather than another residual-side checker
proof.

## Fast debug

`.github/workflows/nan0s-formal-utm-debug.yml` downloads the complete
`.vo` object graph from a successful main run and compiles
`MinskyNaN16LiteralExec`, `MinskyNaN16LiteralMemory`,
`MinskyNaN16LiteralBridge` and `MinskyNaN16LiteralStepBridge`.
`.github/workflows/nan0s-formal-utm-value-debug.yml` restores the same
object graph and compiles only `MinskyNaN16LiteralValue.v` under a
short timeout, which isolates kernel blow-ups in the named-state
certificate from the rest of the cone.
