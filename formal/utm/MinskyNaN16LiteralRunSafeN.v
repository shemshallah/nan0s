(** * Tape-size-parameterized safety certificates

    [lp_run_safeN tn] is [lp_run_safe] over [mem_getN tn]/[lp_execN tn].
    The per-instruction side condition [LPInstrSide] is memory-free, so
    the scan-head safety certificates replay with [ScanGInvN] and the
    [N] projections of the scan stages. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue
  MinskyTableData MinskyTable MinskyNaN16Lookup MinskyNaN16Words
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralExecN
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralScanGenericN.

Fixpoint lp_run_safeN
    (tn : nat) (fuel : nat) (L : LPState) (prog : list InstrP) : Prop :=
  match fuel with
  | 0 => True
  | S f =>
      if lp_halted L then True
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            nth_error prog (lp_pc L) = Some ins /\
            LPInstrSide L ins /\
            lp_run_safeN tn f (lp_execN tn L ins) prog
        | None => False
        end
  end.

Lemma lp_run_safe_stepN :
  forall tn fuel L prog,
    lp_halted L = false ->
    lp_run_safeN tn (S fuel) L prog =
      match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
      | Some ins =>
          nth_error prog (lp_pc L) = Some ins /\
          LPInstrSide L ins /\
          lp_run_safeN tn fuel (lp_execN tn L ins) prog
      | None => False
      end.
Proof.
  intros. cbn [lp_run_safeN]. rewrite H. reflexivity.
Qed.

Lemma lp_run_safe_one_stepN :
  forall tn L prog ins,
    lp_halted L = false ->
    decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) = Some ins ->
    nth_error prog (lp_pc L) = Some ins ->
    LPInstrSide L ins ->
    lp_run_safeN tn 1 L prog.
Proof.
  intros tn L prog ins Hh Hd Hn Hs.
  cbn [lp_run_safeN].
  rewrite Hh, Hd.
  cbn.
  split; [exact Hn | split; [exact Hs | exact I]].
Qed.

Lemma ScanG_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG_halted.
  - rewrite ScanG_pc, ScanG_mem, (SGIN_code tn L j H 47 ltac:(lia)). reflexivity.
  - rewrite ScanG_pc. reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanG1_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG1 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG1_halted.
  - rewrite ScanG1_pc, ScanG1_mem, (SGIN_code tn L j H 48 ltac:(lia)). reflexivity.
  - rewrite ScanG1_pc. reflexivity.
  - apply LPInstrSide_jmp. rewrite (ScanG1_k_lt184N tn L st s j r7 r9 H). lia.
Qed.

Lemma ScanG2_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG2 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG2_halted.
  - rewrite (ScanG2_pcN tn L st s j r7 r9 H), (ScanG2_mem L st s j r7 r9).
    rewrite (SGIN_code tn L j H 49 ltac:(lia)). reflexivity.
  - rewrite (ScanG2_pcN tn L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
    rewrite (ScanG2_regN8N tn L st s j r7 r9 H). rewrite Nat2N.id.
    change (j * 8 < 2 ^ 32). apply scan_mul8_lt_two32_184. exact (SGIN_j tn L j H).
Qed.

Lemma ScanG3_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG3 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG3_halted.
  - rewrite (ScanG3_pcN tn L st s j r7 r9 H), (ScanG3_mem L st s j r7 r9).
    rewrite (SGIN_code tn L j H 50 ltac:(lia)). reflexivity.
  - rewrite (ScanG3_pcN tn L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanG3_regN7N tn L st s j r7 r9 H).
    rewrite (ScanG3_regN5N tn L st s j r7 r9 H).
    rewrite (SGIN_reg5 tn L j H).
    rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGIN_j tn L j H).
Qed.

Lemma ScanG4_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG4 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG4_halted.
  - rewrite (ScanG4_pcN tn L st s j r7 r9 H), (ScanG4_mem L st s j r7 r9).
    rewrite (SGIN_code tn L j H 51 ltac:(lia)). reflexivity.
  - rewrite (ScanG4_pcN tn L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma ScanG5_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG5N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG5_haltedN.
  - rewrite (ScanG5_pcN tn L st s j r7 r9 H), (ScanG5_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 52 ltac:(lia)). reflexivity.
  - rewrite (ScanG5_pcN tn L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanG6_k_neq3N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (ScanG6N tn L st s j r7 r9) <> 3.
Proof.
  intros. rewrite (ScanG6_kN tn L st s j r7 r9 H).
  destruct (N.eqb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2.
    + cbn. intro H3. apply N.eqb_eq in E. apply N.ltb_lt in E2.
      rewrite E in E2. exact (N.lt_irrefl _ E2).
    + cbn. intro H3. discriminate H3.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2;
      cbn; intro H3; discriminate H3.
Qed.

Lemma ScanG6_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_run_safeN tn 1 (ScanG6N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG6_haltedN.
  - rewrite (ScanG6_pcN tn L st s j r7 r9 H), (ScanG6_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 53 ltac:(lia)). reflexivity.
  - rewrite (ScanG6_pcN tn L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_jmp.
    apply (ScanG6_k_neq3N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_run_safeN tn 1 (ScanG7N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG7_haltedN.
  - rewrite (ScanG7_pc_neqN tn L st s j r7 r9 H H0), (ScanG7_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 79 ltac:(lia)). reflexivity.
  - rewrite (ScanG7_pc_neqN tn L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanG7_regN8N tn L st s j r7 r9 H).
    rewrite (ScanG7_regN13N tn L st s j r7 r9 H).
    rewrite Nat2N.id.
    change (j + 1 < 2 ^ 32).
    apply Nat.le_lt_trans with 256.
    + pose proof (SGIN_j tn L j H). lia.
    + exact two32_gt_256.
Qed.

Lemma ScanG8_safeN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_run_safeN tn 1 (ScanG8N tn L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_stepN.
  - apply ScanG8_haltedN.
  - rewrite (ScanG8_pcN tn L st s j r7 r9 H H0), (ScanG8_memN tn L st s j r7 r9).
    rewrite (SGIN_code tn L j H 80 ltac:(lia)). reflexivity.
  - rewrite (ScanG8_pcN tn L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (ScanG8_kN tn L st s j r7 r9 H). lia.
Qed.

Print Assumptions ScanG5_safeN.
Print Assumptions ScanG8_safeN.
