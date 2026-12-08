(** * Generic skip-phase safety for the literal scan loop

    This module keeps the skip-phase induction out of
    [MinskyNaN16LiteralValue.v].  It uses only the nine-step safety
    certificate and the run equality of one scan block; no iterated-state
    Fixpoint is needed for safety. *)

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
  MinskyChartEncoding MinskyNaN16Universality.

Open Scope nat_scope.

Lemma scan_iter_safe :
  forall c K j r7 r9 n,
    j + n <= 40 ->
    lp_run_safe (9 * n) (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 n. revert j r7 r9.
  induction n as [|n IH]; intros j r7 r9 Hle.
  - simpl. exact I.
  - assert (Hj : j < 40) by lia.
    assert (Hle' : j + 1 + n <= 40) by lia.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 9) (b := 9 * n).
    + apply (Scan_run_safe_nine c K j r7 r9 Hj).
    + destruct (Scan_step_full c K j r7 r9 Hj) as [Hrun _].
      rewrite Hrun.
      apply (IH (j + 1) _ _ Hle').
Qed.

Print Assumptions scan_iter_safe.

(** ** The skip phase reaches a loop head at row 40 *)

Lemma scan_iter_run_exists :
  forall c K j r7 r9 n,
    j + n <= 40 ->
    exists r7' r9',
      lp_run (9 * n) (Scan c K j r7 r9) =
      Scan c K (j + n) r7' r9'.
Proof.
  intros c K j r7 r9 n. revert j r7 r9.
  induction n as [|n IH]; intros j r7 r9 Hle.
  - exists r7, r9.
    replace (j + 0) with j by lia.
    reflexivity.
  - assert (Hj : j < 40) by lia.
    assert (Hle' : j + 1 + n <= 40) by lia.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 9 (9 * n) (Scan c K j r7 r9)).
    2: { rewrite (Scan_run_nine c K j r7 r9 Hj).
         exact (Scan9_halted c K j r7 r9). }
    rewrite (Scan_run_nine c K j r7 r9 Hj).
    rewrite (Scan9_eq_Scan_succ c K j r7 r9 Hj).
    destruct (IH (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) Hle')
      as [r7' [r9' Heq]].
    exists r7', r9'.
    rewrite Heq.
    replace (j + S n) with (j + 1 + n) by lia.
    reflexivity.
Qed.

Print Assumptions scan_iter_run_exists.
(** ** Concrete run equality S10 -> S39 *)

Lemma S10_step :
  forall c K, lp_step (S10 c K) = S11 c K.
Proof.
  intros. unfold lp_step, S11.
  rewrite (pc_S10 c K).
  rewrite (S10_decode c K 36) by lia.
  reflexivity.
Qed.
Lemma S11_step :
  forall c K, lp_step (S11 c K) = S12 c K.
Proof.
  intros. unfold lp_step, S12.
  rewrite (pc_S11 c K).
  rewrite (S11_decode c K 37) by lia.
  reflexivity.
Qed.
Lemma S12_step :
  forall c K, lp_step (S12 c K) = S13 c K.
Proof.
  intros. unfold lp_step, S13.
  rewrite (pc_S12 c K).
  rewrite (S12_decode c K 38) by lia.
  reflexivity.
Qed.
Lemma S13_step :
  forall c K, lp_step (S13 c K) = S14 c K.
Proof.
  intros. unfold lp_step, S14.
  rewrite (S13_pc c K).
  rewrite (S13_decode c K 39) by lia.
  reflexivity.
Qed.
Lemma S14_step :
  forall c K, lp_step (S14 c K) = S15 c K.
Proof.
  intros. unfold lp_step, S15.
  rewrite (pc_S14 c K).
  rewrite (S14_decode c K 40) by lia.
  reflexivity.
Qed.
Lemma S15_step :
  forall c K, lp_step (S15 c K) = S16 c K.
Proof.
  intros. unfold lp_step, S16.
  rewrite (pc_S15 c K).
  rewrite (S15_decode c K 41) by lia.
  reflexivity.
Qed.
Lemma S16_step :
  forall c K, lp_step (S16 c K) = S17 c K.
Proof.
  intros. unfold lp_step, S17.
  rewrite (pc_S16 c K).
  rewrite (S16_decode c K 42) by lia.
  reflexivity.
Qed.
Lemma S17_step :
  forall c K, lp_step (S17 c K) = S18 c K.
Proof.
  intros. unfold lp_step, S18.
  rewrite (pc_S17 c K).
  rewrite (S17_decode c K 43) by lia.
  reflexivity.
Qed.
Lemma S18_step :
  forall c K, lp_step (S18 c K) = S19 c K.
Proof.
  intros. unfold lp_step, S19.
  rewrite (pc_S18 c K).
  rewrite (S18_decode c K 44) by lia.
  reflexivity.
Qed.
Lemma S19_step :
  forall c K, lp_step (S19 c K) = S20 c K.
Proof.
  intros. unfold lp_step, S20.
  rewrite (pc_S19 c K).
  rewrite (S19_decode c K 45) by lia.
  reflexivity.
Qed.
Lemma S20_step :
  forall c K, lp_step (S20 c K) = S21 c K.
Proof.
  intros. unfold lp_step, S21.
  rewrite (pc_S20 c K).
  rewrite (S20_decode c K 46) by lia.
  reflexivity.
Qed.
Lemma S21_step :
  forall c K, lp_step (S21 c K) = S22 c K.
Proof.
  intros. unfold lp_step, S22.
  rewrite (pc_S21 c K).
  rewrite (S21_decode c K 47) by lia.
  reflexivity.
Qed.
Lemma S22_step :
  forall c K, lp_step (S22 c K) = S23 c K.
Proof.
  intros. unfold lp_step, S23.
  rewrite (pc_S22 c K).
  rewrite (S22_decode c K 48) by lia.
  reflexivity.
Qed.
Lemma S23_step :
  forall c K, lp_step (S23 c K) = S24 c K.
Proof.
  intros. unfold lp_step, S24.
  rewrite (pc_S23 c K).
  rewrite (S23_decode c K 49) by lia.
  reflexivity.
Qed.
Lemma S24_step :
  forall c K, lp_step (S24 c K) = S25 c K.
Proof.
  intros. unfold lp_step, S25.
  rewrite (pc_S24 c K).
  rewrite (S24_decode c K 50) by lia.
  reflexivity.
Qed.
Lemma S25_step :
  forall c K, lp_step (S25 c K) = S26 c K.
Proof.
  intros. unfold lp_step, S26.
  rewrite (pc_S25 c K).
  rewrite (S25_decode c K 51) by lia.
  reflexivity.
Qed.
Lemma S26_step :
  forall c K, lp_step (S26 c K) = S27 c K.
Proof.
  intros. unfold lp_step, S27.
  rewrite (pc_S26 c K).
  rewrite (S26_decode c K 52) by lia.
  reflexivity.
Qed.
Lemma S27_step :
  forall c K, lp_step (S27 c K) = S28 c K.
Proof.
  intros. unfold lp_step, S28.
  rewrite (pc_S27 c K).
  rewrite (S27_decode c K 53) by lia.
  reflexivity.
Qed.
Lemma S28_step :
  forall c K, lp_step (S28 c K) = S29 c K.
Proof.
  intros. unfold lp_step, S29.
  rewrite (pc_S28 c K).
  rewrite (S28_decode c K 79) by lia.
  reflexivity.
Qed.
Lemma S29_step :
  forall c K, lp_step (S29 c K) = S30 c K.
Proof.
  intros. unfold lp_step, S30.
  rewrite (pc_S29 c K).
  rewrite (S29_decode c K 80) by lia.
  reflexivity.
Qed.
Lemma S30_step :
  forall c K, lp_step (S30 c K) = S31 c K.
Proof.
  intros. unfold lp_step, S31.
  rewrite (pc_S30 c K).
  rewrite (S30_decode c K 47) by lia.
  reflexivity.
Qed.
Lemma S31_step :
  forall c K, lp_step (S31 c K) = S32 c K.
Proof.
  intros. unfold lp_step, S32.
  rewrite (pc_S31 c K).
  rewrite (S31_decode c K 48) by lia.
  reflexivity.
Qed.
Lemma S32_step :
  forall c K, lp_step (S32 c K) = S33 c K.
Proof.
  intros. unfold lp_step, S33.
  rewrite (pc_S32 c K).
  rewrite (S32_decode c K 49) by lia.
  reflexivity.
Qed.
Lemma S33_step :
  forall c K, lp_step (S33 c K) = S34 c K.
Proof.
  intros. unfold lp_step, S34.
  rewrite (pc_S33 c K).
  rewrite (S33_decode c K 50) by lia.
  reflexivity.
Qed.
Lemma S34_step :
  forall c K, lp_step (S34 c K) = S35 c K.
Proof.
  intros. unfold lp_step, S35.
  rewrite (pc_S34 c K).
  rewrite (S34_decode c K 51) by lia.
  reflexivity.
Qed.
Lemma S35_step :
  forall c K, lp_step (S35 c K) = S36 c K.
Proof.
  intros. unfold lp_step, S36.
  rewrite (pc_S35 c K).
  rewrite (S35_decode c K 52) by lia.
  reflexivity.
Qed.
Lemma S36_step :
  forall c K, lp_step (S36 c K) = S37 c K.
Proof.
  intros. unfold lp_step, S37.
  rewrite (pc_S36 c K).
  rewrite (S36_decode c K 53) by lia.
  reflexivity.
Qed.
Lemma S37_step :
  forall c K, lp_step (S37 c K) = S38 c K.
Proof.
  intros. unfold lp_step, S38.
  rewrite (pc_S37 c K).
  rewrite (S37_decode c K 79) by lia.
  reflexivity.
Qed.
Lemma S38_step :
  forall c K, lp_step (S38 c K) = S39 c K.
Proof.
  intros. unfold lp_step, S39.
  rewrite (pc_S38 c K).
  rewrite (S38_decode c K 80) by lia.
  reflexivity.
Qed.

Lemma lp_run_29_S10_S39 :
  forall c K, lp_run 29 (S10 c K) = S39 c K.
Proof.
  intros.
  rewrite (lp_run_succ 28 (S10 c K) ltac:(reflexivity)).
  rewrite (S10_step c K).
  rewrite (lp_run_succ 27 (S11 c K) ltac:(reflexivity)).
  rewrite (S11_step c K).
  rewrite (lp_run_succ 26 (S12 c K) ltac:(reflexivity)).
  rewrite (S12_step c K).
  rewrite (lp_run_succ 25 (S13 c K) ltac:(reflexivity)).
  rewrite (S13_step c K).
  rewrite (lp_run_succ 24 (S14 c K) ltac:(reflexivity)).
  rewrite (S14_step c K).
  rewrite (lp_run_succ 23 (S15 c K) ltac:(reflexivity)).
  rewrite (S15_step c K).
  rewrite (lp_run_succ 22 (S16 c K) ltac:(reflexivity)).
  rewrite (S16_step c K).
  rewrite (lp_run_succ 21 (S17 c K) ltac:(reflexivity)).
  rewrite (S17_step c K).
  rewrite (lp_run_succ 20 (S18 c K) ltac:(reflexivity)).
  rewrite (S18_step c K).
  rewrite (lp_run_succ 19 (S19 c K) ltac:(reflexivity)).
  rewrite (S19_step c K).
  rewrite (lp_run_succ 18 (S20 c K) ltac:(reflexivity)).
  rewrite (S20_step c K).
  rewrite (lp_run_succ 17 (S21 c K) ltac:(reflexivity)).
  rewrite (S21_step c K).
  rewrite (lp_run_succ 16 (S22 c K) ltac:(reflexivity)).
  rewrite (S22_step c K).
  rewrite (lp_run_succ 15 (S23 c K) ltac:(reflexivity)).
  rewrite (S23_step c K).
  rewrite (lp_run_succ 14 (S24 c K) ltac:(reflexivity)).
  rewrite (S24_step c K).
  rewrite (lp_run_succ 13 (S25 c K) ltac:(reflexivity)).
  rewrite (S25_step c K).
  rewrite (lp_run_succ 12 (S26 c K) ltac:(reflexivity)).
  rewrite (S26_step c K).
  rewrite (lp_run_succ 11 (S27 c K) ltac:(reflexivity)).
  rewrite (S27_step c K).
  rewrite (lp_run_succ 10 (S28 c K) ltac:(reflexivity)).
  rewrite (S28_step c K).
  rewrite (lp_run_succ 9 (S29 c K) ltac:(reflexivity)).
  rewrite (S29_step c K).
  rewrite (lp_run_succ 8 (S30 c K) ltac:(reflexivity)).
  rewrite (S30_step c K).
  rewrite (lp_run_succ 7 (S31 c K) ltac:(reflexivity)).
  rewrite (S31_step c K).
  rewrite (lp_run_succ 6 (S32 c K) ltac:(reflexivity)).
  rewrite (S32_step c K).
  rewrite (lp_run_succ 5 (S33 c K) ltac:(reflexivity)).
  rewrite (S33_step c K).
  rewrite (lp_run_succ 4 (S34 c K) ltac:(reflexivity)).
  rewrite (S34_step c K).
  rewrite (lp_run_succ 3 (S35 c K) ltac:(reflexivity)).
  rewrite (S35_step c K).
  rewrite (lp_run_succ 2 (S36 c K) ltac:(reflexivity)).
  rewrite (S36_step c K).
  rewrite (lp_run_succ 1 (S37 c K) ltac:(reflexivity)).
  rewrite (S37_step c K).
  rewrite (lp_run_succ 0 (S38 c K) ltac:(reflexivity)).
  rewrite (S38_step c K).
  reflexivity.
Qed.

Lemma lp_run_39_loader :
  forall c K, lp_run 39 (lp_load_window c K) = S39 c K.
Proof.
  intros.
  change (lp_run (10 + 29) (lp_load_window c K) = S39 c K).
  rewrite (lp_run_add 10 29 (lp_load_window c K)).
  - rewrite (lp_run_ten_S10 c K). apply lp_run_29_S10_S39.
  - rewrite (lp_run_ten_S10 c K). reflexivity.
Qed.

Print Assumptions lp_run_39_loader.


(** ** Concrete frontier S39 as a scan loop head *)

Lemma S38_length :
  forall c K, List.length (lp_reg (S38 c K)) = 16.
Proof.
  intros. unfold S38. rewrite lp_exec_reg_length.
  exact (S37_length c K).
Qed.

Lemma S39_length :
  forall c K, List.length (lp_reg (S39 c K)) = 16.
Proof.
  intros. unfold S39. rewrite lp_exec_reg_length.
  exact (S38_length c K).
Qed.

Lemma S39_halted :
  forall c K, lp_halted (S39 c K) = false.
Proof. intros. reflexivity. Qed.

Lemma S39_k :
  forall c K, lp_k (S39 c K) = 0.
Proof.
  intros. unfold S39. rewrite lp_exec_jmp_k.
  exact (S38_k c K).
Qed.

Lemma S39_mem :
  forall c K, lp_mem (S39 c K) = lp_mem (S30 c K).
Proof.
  intros. unfold S39. rewrite literal_lp_mem_pJMP.
  unfold S38. rewrite literal_lp_mem_pADD.
  unfold S37. rewrite literal_lp_mem_pJMP.
  unfold S36. rewrite literal_lp_mem_pCMP.
  unfold S35. rewrite literal_lp_mem_pLD.
  unfold S34. rewrite literal_lp_mem_pADD.
  unfold S33. rewrite literal_lp_mem_pSHL.
  unfold S32. rewrite literal_lp_mem_pJMP.
  unfold S31. rewrite literal_lp_mem_pCMP.
  reflexivity.
Qed.

Lemma S39_out :
  forall c K, lp_out (S39 c K) = lp_out (S30 c K).
Proof.
  intros. unfold S39. rewrite lp_exec_jmp_out.
  unfold S38. rewrite lp_exec_add_out.
  unfold S37. rewrite lp_exec_jmp_out.
  unfold S36. rewrite lp_exec_cmp_out.
  unfold S35. rewrite lp_exec_ld_out.
  unfold S34. rewrite lp_exec_add_out.
  unfold S33. rewrite lp_exec_shl_out.
  unfold S32. rewrite lp_exec_jmp_out.
  unfold S31. rewrite lp_exec_cmp_out.
  reflexivity.
Qed.

Lemma S39_regN_other :
  forall c K i,
    i <> 7 -> i <> 8 -> i <> 9 ->
    lget_regN (lp_reg (S39 c K)) i = lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros c K i H7 H8 H9.
  unfold S39. rewrite lp_exec_jmp_regN.
  unfold S38. rewrite (lp_exec_add_regN_neq _ 8 8 13 i) by exact H8.
  unfold S37. rewrite lp_exec_jmp_regN.
  unfold S36. rewrite lp_exec_cmp_regN.
  unfold S35. rewrite (lp_exec_ld_regN_neq _ 9 7 0 i) by exact H9.
  unfold S34. rewrite (lp_exec_add_regN_neq _ 7 7 5 i) by exact H7.
  unfold S33. rewrite (lp_exec_shl_regN_neq _ 7 8 3 i) by exact H7.
  unfold S32. rewrite lp_exec_jmp_regN.
  unfold S31. rewrite lp_exec_cmp_regN.
  reflexivity.
Qed.

Lemma S39_reg_eq :
  forall c K,
    lp_reg (S39 c K) =
    lp_reg (Scan c K 2
      (lget_regN (lp_reg (S39 c K)) 7)
      (lget_regN (lp_reg (S39 c K)) 9)).
Proof.
  intros c K. apply reg_ext.
  - exact (eq_trans (S39_length c K)
      (eq_sym (Scan_length c K 2 _ _))).
  - intro i.
    destruct (Nat.eq_dec i 7) as [-> | Hi7].
    + apply eq_trans with (y := lget_regN (lp_reg (S39 c K)) 7).
      * reflexivity.
      * symmetry. apply (Scan_regN7 c K 2 _ _).
    + destruct (Nat.eq_dec i 8) as [-> | Hi8].
      * apply eq_trans with (y := 2%N).
        -- apply (S39_regN8 c K).
        -- apply eq_trans with (y := N.of_nat 2).
           ++ reflexivity.
           ++ symmetry. apply (Scan_regN8 c K 2 _ _).
      * destruct (Nat.eq_dec i 9) as [-> | Hi9].
        -- apply eq_trans with (y := lget_regN (lp_reg (S39 c K)) 9).
           ++ reflexivity.
           ++ symmetry. apply (Scan_regN9 c K 2 _ _).
        -- exact (eq_trans (S39_regN_other c K i Hi7 Hi8 Hi9)
             (eq_sym (Scan_regN_other c K 2 _ _ i Hi7 Hi8 Hi9))).
Qed.

Lemma S39_eq_Scan :
  forall c K,
    S39 c K = Scan c K 2
      (lget_regN (lp_reg (S39 c K)) 7)
      (lget_regN (lp_reg (S39 c K)) 9).
Proof.
  intros c K. apply lp_state_eq.
  - exact (eq_trans (pc_S39 c K)
      (eq_sym (Scan_pc c K 2 _ _))).
  - apply S39_reg_eq.
  - exact (eq_trans (S39_mem c K)
      (eq_sym (Scan_mem c K 2 _ _))).
  - exact (eq_trans (S39_k c K)
      (eq_sym (Scan_k c K 2 _ _))).
  - exact (eq_trans (S39_halted c K)
      (eq_sym (Scan_halted c K 2 _ _))).
  - exact (eq_trans (S39_out c K)
      (eq_sym (Scan_out c K 2 _ _))).
Qed.

(** ** First 381 instructions are safe for every loaded window *)

Lemma lp_run_safe_39_plus_scan :
  forall c K, lp_run_safe 381 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (39 + 9 * 38) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append with (a := 39) (b := 9 * 38).
  - apply lp_run_safe_thirty_nine.
  - rewrite (lp_run_39_loader c K).
    rewrite (S39_eq_Scan c K).
    apply (scan_iter_safe c K 2
      (lget_regN (lp_reg (S39 c K)) 7)
      (lget_regN (lp_reg (S39 c K)) 9) 38).
    lia.
Qed.

Theorem bounded_window_bridge_381 :
  forall c K,
    Rlp (lp_run 381 (lp_load_window c K))
        (vm_run_p 381 fixture_prog_full (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run 381 (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run 381 (lp_load_window c K))).
Proof.
  intros c K. apply bounded_window_bridge.
  apply lp_run_safe_39_plus_scan.
Qed.

Print Assumptions bounded_window_bridge_381.

Lemma lp_run_381_exists :
  forall c K, exists r7 r9,
    lp_run 381 (lp_load_window c K) = Scan c K 40 r7 r9.
Proof.
  intros c K.
  destruct (scan_iter_run_exists c K 2
    (lget_regN (lp_reg (S39 c K)) 7)
    (lget_regN (lp_reg (S39 c K)) 9) 38) as [r7 [r9 Heq]].
  - lia.
  - exists r7, r9.
    change (lp_run (39 + 9 * 38) (lp_load_window c K) =
            Scan c K (2 + 38) r7 r9).
    rewrite (lp_run_add 39 (9 * 38) (lp_load_window c K)).
    2: { rewrite (lp_run_39_loader c K). exact (S39_halted c K). }
    rewrite (lp_run_39_loader c K).
    rewrite (S39_eq_Scan c K).
    rewrite Heq.
    replace (2 + 38) with 40 by lia.
    reflexivity.
Qed.

Print Assumptions lp_run_381_exists.


(** ** State-5 rows 40..47: state field 5 and symbol field j-40 *)

Lemma fixture_state_field_5_40_47 :
  forall j, 40 <= j -> j < 48 -> nth 0 (nth j fixture_table []) 0 = 5.
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma fixture_symbol_field_40_47 :
  forall j, 40 <= j -> j < 48 ->
    nth 1 (nth j fixture_table []) 0 = j - 40.
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma table_payload_state5_40_47 :
  forall j, 40 <= j -> j < 48 ->
    payload_word (literal_word_at (fixture_table_base + 8 * j)) = 5.
Proof.
  intros j H40 H48.
  replace (fixture_table_base + 8 * j)
    with (fixture_table_base + 8 * j + 0) by lia.
  assert (Hrow := literal_table_payload_row j 0
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_state_field_5_40_47 j H40 H48).
Qed.

Lemma table_word_payload_state5_40_47 :
  forall j, 40 <= j -> j < 48 ->
    word_payload (literal_word_at (fixture_table_base + 8 * j)) = 5%N.
Proof.
  intros j H40 H48.
  apply N2Nat.inj.
  change (payload_word (literal_word_at (fixture_table_base + 8 * j)) = 5).
  apply (table_payload_state5_40_47 j H40 H48).
Qed.

Lemma scan_table_word_state5_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j)) = 5%N.
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8 * j))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8 * j)) = 5%N).
  apply (table_word_payload_state5_40_47 j H40 H48).
Qed.

(** ** 48-bounded arithmetic and pc lemmas for the state-5 block *)

Lemma scan_mul8_lt_two32_48 :
  forall j, j < 48 -> j * 8 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_add104_lt_two32_48 :
  forall j, j < 48 -> j * 8 + 104 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_succ_lt_two32_48 :
  forall j, j < 48 -> j + 1 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_to_nat_shl_48 :
  forall j, j < 48 -> N.to_nat (shl32N (N.of_nat j) 3) = j * 8.
Proof.
  intros j Hj.
  rewrite to_nat_shl32N.
  - rewrite Nat2N.id.
    rewrite Nat.shiftl_mul_pow2.
    change (j * 8 = j * 8). reflexivity.
  - apply N_lt_two32_of_nat.
    rewrite Nat2N.id.
    apply scan_lt_512_lt_two32. lia.
  - rewrite Nat2N.id.
    change (j * 2 ^ 3 < 2 ^ 32).
    change (j * 8 < 2 ^ 32).
    apply scan_mul8_lt_two32_48. exact Hj.
Qed.

Lemma Scan1_k_48 :
  forall c K j r7 r9, j < 48 -> lp_k (Scan1 c K j r7 r9) = 1.
Proof.
  intros c K j r7 r9 Hj. unfold Scan1.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (Scan c K j r7 r9)) 8)
           (lget_regN (lp_reg (Scan c K j r7 r9)) 6))
    (N.ltb (lget_regN (lp_reg (Scan c K j r7 r9)) 8)
           (lget_regN (lp_reg (Scan c K j r7 r9)) 6)) = 1).
  rewrite (Scan_regN8 c K j r7 r9).
  rewrite (Scan_regN6 c K j r7 r9).
  assert (Hlt : (N.of_nat j < 184%N)%N).
  { apply N_lt_of_to_nat_lt. rewrite Nat2N.id. change (j < 184). lia. }
  assert (Heqb : N.eqb (N.of_nat j) 184%N = false).
  { apply N.eqb_neq. intro Heq. rewrite Heq in Hlt.
    exact (N.lt_irrefl _ Hlt). }
  assert (Hltb : N.ltb (N.of_nat j) 184%N = true).
  { exact (proj2 (N.ltb_lt _ _) Hlt). }
  rewrite Heqb, Hltb. reflexivity.
Qed.

Lemma Scan2_pc_48 :
  forall c K j r7 r9, j < 48 -> lp_pc (Scan2 c K j r7 r9) = 49.
Proof.
  intros c K j r7 r9 Hj. unfold Scan2.
  change ((if pred_passes (pred_nat pGE) (lp_k (Scan1 c K j r7 r9))
           then 81 else S (lp_pc (Scan1 c K j r7 r9))) = 49).
  rewrite (Scan1_k_48 c K j r7 r9 Hj).
  rewrite (Scan1_pc c K j r7 r9). reflexivity.
Qed.

Lemma Scan3_pc_48 :
  forall c K j r7 r9, j < 48 -> lp_pc (Scan3 c K j r7 r9) = 50.
Proof.
  intros c K j r7 r9 Hj. unfold Scan3.
  change (S (lp_pc (Scan2 c K j r7 r9)) = 50).
  rewrite (Scan2_pc_48 c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan4_pc_48 :
  forall c K j r7 r9, j < 48 -> lp_pc (Scan4 c K j r7 r9) = 51.
Proof.
  intros c K j r7 r9 Hj. unfold Scan4.
  change (S (lp_pc (Scan3 c K j r7 r9)) = 51).
  rewrite (Scan3_pc_48 c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan5_pc_48 :
  forall c K j r7 r9, j < 48 -> lp_pc (Scan5 c K j r7 r9) = 52.
Proof.
  intros c K j r7 r9 Hj. unfold Scan5.
  change (S (lp_pc (Scan4 c K j r7 r9)) = 52).
  rewrite (Scan4_pc_48 c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan6_pc_48 :
  forall c K j r7 r9, j < 48 -> lp_pc (Scan6 c K j r7 r9) = 53.
Proof.
  intros c K j r7 r9 Hj. unfold Scan6.
  change (S (lp_pc (Scan5 c K j r7 r9)) = 53).
  rewrite (Scan5_pc_48 c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan4_reg7_48 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (Scan4 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 Hj. unfold lget_reg.
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_48 j Hj). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_48 j Hj). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_48. exact Hj.
Qed.

Lemma Scan5_regN9_48 :
  forall c K j r7 r9, j < 48 ->
    lget_regN (lp_reg (Scan5 c K j r7 r9)) 9 =
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j)).
Proof.
  intros c K j r7 r9 Hj. unfold Scan5.
  change (lget_regN
    (lset_word (lp_reg (Scan4 c K j r7 r9)) 9
      (word_payload (mem_get (lp_mem (Scan4 c K j r7 r9))
        (lget_reg (lp_reg (Scan4 c K j r7 r9)) 7 + 0)))) 9 =
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j))).
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (rewrite Scan4_length; lia).
  rewrite (Scan4_reg7_48 c K j r7 r9 Hj).
  change (word_payload
    (mem_get (lp_mem (Scan4 c K j r7 r9)) (j * 8 + 104 + 0)) =
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j))).
  replace (j * 8 + 104 + 0)
    with (fixture_table_base + 8 * j) by (unfold fixture_table_base; lia).
  rewrite (Scan4_mem c K j r7 r9 (fixture_table_base + 8 * j)).
  reflexivity.
Qed.

Lemma Scan6_k_state5 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_k (Scan6 c K j r7 r9) = 2.
Proof.
  intros c K j r7 r9 H40 H48. unfold Scan6.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Scan5 c K j r7 r9)) 1))
    (N.ltb (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Scan5 c K j r7 r9)) 1)) = 2).
  rewrite (Scan5_regN9_48 c K j r7 r9 ltac:(lia)).
  rewrite (Scan5_regN1 c K j r7 r9).
  rewrite (scan_table_word_state5_40_47 c K j H40 H48).
  reflexivity.
Qed.

Lemma Scan7_pc_state5 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_pc (Scan7 c K j r7 r9) = 54.
Proof.
  intros c K j r7 r9 H40 H48. unfold Scan7.
  change ((if pred_passes (pred_nat pNE) (lp_k (Scan6 c K j r7 r9))
           then 79 else S (lp_pc (Scan6 c K j r7 r9))) = 54).
  rewrite (Scan6_k_state5 c K j r7 r9 H40 H48).
  rewrite (Scan6_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
Qed.

Print Assumptions Scan6_k_state5.
Print Assumptions Scan7_pc_state5.


(** ** Symbol-test frontier for the state-5 rows *)

Definition Sym1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan7 c K j r7 r9) (pLD 9 7 1).
Definition Sym2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Sym1 c K j r7 r9) (pCMP 9 4).

Lemma Scan7_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan7 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7.
Proof.
  intros. unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 7) by lia.
  reflexivity.
Qed.

Lemma Scan7_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (Scan7 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 H48. unfold lget_reg.
  rewrite (Scan7_regN7 c K j r7 r9).
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_48. exact H48.
Qed.

Lemma Scan7_mem :
  forall c K j r7 r9, lp_mem (Scan7 c K j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold Scan7. rewrite literal_lp_mem_pJMP.
  unfold Scan6. rewrite literal_lp_mem_pCMP.
  unfold Scan5. rewrite literal_lp_mem_pLD.
  unfold Scan4. rewrite literal_lp_mem_pADD.
  unfold Scan3. rewrite literal_lp_mem_pSHL.
  unfold Scan2. rewrite literal_lp_mem_pJMP.
  unfold Scan1. rewrite literal_lp_mem_pCMP.
  unfold Scan. reflexivity.
Qed.

Lemma Sym1_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_pc (Sym1 c K j r7 r9) = 55.
Proof.
  intros. unfold Sym1.
  change (S (lp_pc (Scan7 c K j r7 r9)) = 55).
  rewrite (Scan7_pc_state5 c K j r7 r9 H H0). reflexivity.
Qed.

Lemma Sym1_halted :
  forall c K j r7 r9, lp_halted (Sym1 c K j r7 r9) = false.
Proof.
  intros. unfold Sym1. rewrite lp_exec_ld_halted.
  exact (Scan7_halted c K j r7 r9).
Qed.

Lemma Sym1_length :
  forall c K j r7 r9, List.length (lp_reg (Sym1 c K j r7 r9)) = 16.
Proof.
  intros. unfold Sym1. rewrite lp_exec_reg_length.
  exact (Scan7_length c K j r7 r9).
Qed.

Lemma Sym1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Sym1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Sym1. rewrite literal_lp_mem_pLD.
  exact (Scan7_decode c K j r7 r9 pc H).
Qed.

Lemma Sym1_regN9 :
  forall c K j r7 r9, j < 48 ->
    lget_regN (lp_reg (Sym1 c K j r7 r9)) 9 =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1)).
Proof.
  intros c K j r7 r9 Hj. unfold Sym1.
  change (lget_regN
    (lset_word (lp_reg (Scan7 c K j r7 r9)) 9
      (word_payload (mem_get (lp_mem (Scan7 c K j r7 r9))
        (lget_reg (lp_reg (Scan7 c K j r7 r9)) 7 + 1)))) 9 =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1))).
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (rewrite Scan7_length; lia).
  rewrite (Scan7_reg7 c K j r7 r9 Hj).
  change (word_payload
    (mem_get (lp_mem (Scan7 c K j r7 r9)) (j * 8 + 104 + 1)) =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1))).
  replace (j * 8 + 104 + 1)
    with (fixture_table_base + 8 * j + 1)
    by (unfold fixture_table_base; lia).
  rewrite (Scan7_mem c K j r7 r9).
  reflexivity.
Qed.

Lemma Sym2_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_pc (Sym2 c K j r7 r9) = 56.
Proof.
  intros c K j r7 r9 H40 H48. unfold Sym2.
  change (S (lp_pc (Sym1 c K j r7 r9)) = 56).
  rewrite (Sym1_pc c K j r7 r9 H40 H48). reflexivity.
Qed.

Lemma Sym2_halted :
  forall c K j r7 r9, lp_halted (Sym2 c K j r7 r9) = false.
Proof.
  intros. unfold Sym2. rewrite lp_exec_cmp_halted.
  exact (Sym1_halted c K j r7 r9).
Qed.

Lemma Sym2_length :
  forall c K j r7 r9, List.length (lp_reg (Sym2 c K j r7 r9)) = 16.
Proof.
  intros. unfold Sym2. rewrite lp_exec_reg_length.
  exact (Sym1_length c K j r7 r9).
Qed.

Lemma Sym2_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Sym2 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Sym2. rewrite literal_lp_mem_pCMP.
  exact (Sym1_decode c K j r7 r9 pc H).
Qed.

Print Assumptions Sym1_regN9.

(** ** Nine-step state-5 certificate through the symbol test *)

Lemma Scan_match_nine_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_run_safe 9 (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48.
  change (lp_run_safe (S 8) (Scan c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_S.
  - exact (Scan_halted c K j r7 r9).
  - rewrite (Scan_pc c K j r7 r9).
    rewrite (Scan_decode c K j r7 r9 47) by lia. reflexivity.
  - rewrite (Scan_pc c K j r7 r9). reflexivity.
  - apply LPInstrSide_cmp; lia.
  - change (lp_run_safe 8 (Scan1 c K j r7 r9) fixture_prog_full).
    eapply lp_run_safe_S.
    -- exact (Scan1_halted c K j r7 r9).
    -- rewrite (Scan1_pc c K j r7 r9).
      rewrite (Scan1_decode c K j r7 r9 48) by lia. reflexivity.
    -- rewrite (Scan1_pc c K j r7 r9). reflexivity.
    -- apply LPInstrSide_jmp.
      rewrite (Scan1_k_48 c K j r7 r9 H48). lia.
    -- change (lp_run_safe 7 (Scan2 c K j r7 r9) fixture_prog_full).
      eapply lp_run_safe_S.
      --- exact (Scan2_halted c K j r7 r9).
      --- rewrite (Scan2_pc_48 c K j r7 r9 ltac:(lia)).
        rewrite (Scan2_decode c K j r7 r9 49) by lia. reflexivity.
      --- rewrite (Scan2_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
      --- apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
        rewrite (Scan2_regN8 c K j r7 r9).
        rewrite Nat2N.id.
        change (j * 8 < 2 ^ 32).
        apply scan_mul8_lt_two32_48. exact H48.
      --- change (lp_run_safe 6 (Scan3 c K j r7 r9) fixture_prog_full).
        eapply lp_run_safe_S.
        ---- exact (Scan3_halted c K j r7 r9).
        ---- rewrite (Scan3_pc_48 c K j r7 r9 ltac:(lia)).
          rewrite (Scan3_decode c K j r7 r9 50) by lia. reflexivity.
        ---- rewrite (Scan3_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
        ---- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
          rewrite (Scan3_regN7 c K j r7 r9).
          rewrite (Scan3_regN5 c K j r7 r9).
          rewrite (scan_to_nat_shl_48 j H48).
          rewrite Nat2N.id.
          change (j * 8 + 104 < 2 ^ 32).
          apply scan_add104_lt_two32_48. exact H48.
        ---- change (lp_run_safe 5 (Scan4 c K j r7 r9) fixture_prog_full).
          eapply lp_run_safe_S.
          ----- exact (Scan4_halted c K j r7 r9).
          ----- rewrite (Scan4_pc_48 c K j r7 r9 ltac:(lia)).
            rewrite (Scan4_decode c K j r7 r9 51) by lia. reflexivity.
          ----- rewrite (Scan4_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
          ----- apply LPInstrSide_ld; lia.
          ----- change (lp_run_safe 4 (Scan5 c K j r7 r9) fixture_prog_full).
            eapply lp_run_safe_S.
            ------ exact (Scan5_halted c K j r7 r9).
            ------ rewrite (Scan5_pc_48 c K j r7 r9 ltac:(lia)).
              rewrite (Scan5_decode c K j r7 r9 52) by lia. reflexivity.
            ------ rewrite (Scan5_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
            ------ apply LPInstrSide_cmp; lia.
            ------ change (lp_run_safe 3 (Scan6 c K j r7 r9) fixture_prog_full).
              eapply lp_run_safe_S.
              ------- exact (Scan6_halted c K j r7 r9).
              ------- rewrite (Scan6_pc_48 c K j r7 r9 ltac:(lia)).
                rewrite (Scan6_decode c K j r7 r9 53) by lia. reflexivity.
              ------- rewrite (Scan6_pc_48 c K j r7 r9 ltac:(lia)). reflexivity.
              ------- apply LPInstrSide_jmp.
                rewrite (Scan6_k_state5 c K j r7 r9 H40 H48). lia.
              ------- change (lp_run_safe 2 (Scan7 c K j r7 r9) fixture_prog_full).
                eapply lp_run_safe_S.
                -------- exact (Scan7_halted c K j r7 r9).
                -------- rewrite (Scan7_pc_state5 c K j r7 r9 H40 H48).
                  rewrite (Scan7_decode c K j r7 r9 54) by lia. reflexivity.
                -------- rewrite (Scan7_pc_state5 c K j r7 r9 H40 H48). reflexivity.
                -------- apply LPInstrSide_ld; lia.
                -------- change (lp_run_safe 1 (Sym1 c K j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_S.
                  --------- exact (Sym1_halted c K j r7 r9).
                  --------- rewrite (Sym1_pc c K j r7 r9 H40 H48).
                    rewrite (Sym1_decode c K j r7 r9 55) by lia. reflexivity.
                  --------- rewrite (Sym1_pc c K j r7 r9 H40 H48). reflexivity.
                  --------- apply LPInstrSide_cmp; lia.
                  --------- change (lp_run_safe 0 (Sym2 c K j r7 r9) fixture_prog_full).
                    cbn. exact I.
Qed.

Lemma lp_run_safe_390 :
  forall c K, lp_run_safe 390 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  destruct (lp_run_381_exists c K) as [r7 [r9 Heq]].
  change (lp_run_safe (381 + 9) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append with (a := 381) (b := 9).
  - apply lp_run_safe_39_plus_scan.
  - rewrite Heq.
    apply (Scan_match_nine_safe c K 40 r7 r9); lia.
Qed.

Theorem bounded_window_bridge_390 :
  forall c K,
    Rlp (lp_run 390 (lp_load_window c K))
        (vm_run_p 390 fixture_prog_full (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run 390 (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run 390 (lp_load_window c K))).
Proof.
  intros c K. apply bounded_window_bridge.
  apply lp_run_safe_390.
Qed.

Print Assumptions bounded_window_bridge_390.

Corollary bounded_window_halted_390 :
  forall c K,
    lp_halted (lp_run 390 (lp_load_window c K)) =
    vm_halted (vm_run_p 390 fixture_prog_full
      (vm_of_lp (lp_load_window c K))).
Proof.
  intros c K.
  apply bounded_window_halted_bridge.
  apply lp_run_safe_390.
Qed.

Corollary bounded_window_halted_381 :
  forall c K,
    lp_halted (lp_run 381 (lp_load_window c K)) =
    vm_halted (vm_run_p 381 fixture_prog_full
      (vm_of_lp (lp_load_window c K))).
Proof.
  intros c K.
  apply bounded_window_halted_bridge.
  apply lp_run_safe_39_plus_scan.
Qed.

Print Assumptions bounded_window_halted_390.
Print Assumptions bounded_window_halted_381.


(** ** Branch decision at the symbol-test jump *)

Definition Sym3 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Sym2 c K j r7 r9) (pJMP pNE 79).

Lemma table_payload_symbol_40_47 :
  forall j, 40 <= j -> j < 48 ->
    payload_word (literal_word_at (fixture_table_base + 8 * j + 1)) = j - 40.
Proof.
  intros j H40 H48.
  assert (Hrow := literal_table_payload_row j 1
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_symbol_field_40_47 j H40 H48).
Qed.

Lemma table_word_payload_symbol_40_47 :
  forall j, 40 <= j -> j < 48 ->
    word_payload (literal_word_at (fixture_table_base + 8 * j + 1)) =
    N.of_nat (j - 40).
Proof.
  intros j H40 H48.
  apply N2Nat.inj.
  rewrite Nat2N.id.
  change (payload_word
    (literal_word_at (fixture_table_base + 8 * j + 1)) = j - 40).
  apply (table_payload_symbol_40_47 j H40 H48).
Qed.

Lemma scan_table_symbol_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1)) =
    N.of_nat (j - 40).
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8 * j + 1))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload
    (literal_word_at (fixture_table_base + 8 * j + 1)) = N.of_nat (j - 40)).
  apply (table_word_payload_symbol_40_47 j H40 H48).
Qed.

Lemma Scan7_regN4 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan7 c K j r7 r9)) 4 =
    lget_regN (lp_reg (S30 c K)) 4.
Proof.
  intros. unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 4) by lia.
  unfold Scan4. rewrite (lp_exec_add_regN_neq _ 7 7 5 4) by lia.
  unfold Scan3. rewrite (lp_exec_shl_regN_neq _ 7 8 3 4) by lia.
  unfold Scan2. rewrite lp_exec_jmp_regN.
  unfold Scan1. rewrite lp_exec_cmp_regN.
  reflexivity.
Qed.

Lemma Sym1_regN4 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Sym1 c K j r7 r9)) 4 =
    lget_regN (lp_reg (S30 c K)) 4.
Proof.
  intros. unfold Sym1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 4) by lia.
  apply (Scan7_regN4 c K j r7 r9).
Qed.

Lemma Sym2_k :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_k (Sym2 c K j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j - 40))
             (lget_regN (lp_reg (S30 c K)) 4))
      (N.ltb (N.of_nat (j - 40))
             (lget_regN (lp_reg (S30 c K)) 4)).
Proof.
  intros c K j r7 r9 H40 H48. unfold Sym2.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Sym1 c K j r7 r9)) 4))
    (N.ltb (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Sym1 c K j r7 r9)) 4)) =
    pack_k
      (N.eqb (N.of_nat (j - 40))
             (lget_regN (lp_reg (S30 c K)) 4))
      (N.ltb (N.of_nat (j - 40))
             (lget_regN (lp_reg (S30 c K)) 4))).
  rewrite (Sym1_regN9 c K j r7 r9 ltac:(lia)).
  rewrite (Sym1_regN4 c K j r7 r9).
  rewrite (scan_table_symbol_40_47 c K j H40 H48).
  reflexivity.
Qed.

Lemma N_eqb_self : forall x : N, N.eqb x x = true.
Proof. intros. apply N.eqb_eq. reflexivity. Qed.

Lemma N_ltb_self : forall x : N, N.ltb x x = false.
Proof.
  intros x. destruct (N.ltb x x) eqn:E; [|reflexivity].
  apply (proj1 (N.ltb_lt x x)) in E.
  exfalso. exact (N.lt_irrefl _ E).
Qed.

Lemma Sym3_pc_eq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Sym3 c K j r7 r9) = 57.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Sym3.
  change ((if pred_passes (pred_nat pNE) (lp_k (Sym2 c K j r7 r9))
           then 79 else S (lp_pc (Sym2 c K j r7 r9))) = 57).
  rewrite (Sym2_k c K j r7 r9 H40 H48).
  rewrite Hsym.
  rewrite N_eqb_self, N_ltb_self.
  rewrite (Sym2_pc c K j r7 r9 H40 H48).
  reflexivity.
Qed.

Lemma Sym3_pc_neq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_pc (Sym3 c K j r7 r9) = 79.
Proof.
  intros c K j r7 r9 H40 H48 Hneq. unfold Sym3.
  change ((if pred_passes (pred_nat pNE) (lp_k (Sym2 c K j r7 r9))
           then 79 else S (lp_pc (Sym2 c K j r7 r9))) = 79).
  rewrite (Sym2_k c K j r7 r9 H40 H48).
  assert (Heqb : N.eqb (N.of_nat (j - 40))
      (lget_regN (lp_reg (S30 c K)) 4) = false).
  { apply N.eqb_neq. intro H; apply Hneq. symmetry. exact H. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j - 40))
              (lget_regN (lp_reg (S30 c K)) 4)); reflexivity.
Qed.

Print Assumptions Sym3_pc_eq.
Print Assumptions Sym3_pc_neq.


(** ** Non-equality return path to the next scan row *)

Definition Ret1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Sym3 c K j r7 r9) (pADD 8 8 13).
Definition Ret2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Ret1 c K j r7 r9) (pJMP pALWAYS 47).

Lemma scan_succ_lt_two32N_48 :
  forall j, j < 48 ->
    (N.add (N.of_nat j) (N.of_nat 1) < two32)%N.
Proof.
  intros j Hj.
  apply N_lt_two32_of_nat.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id.
  change (j + 1 < 2 ^ 32).
  apply scan_succ_lt_two32_48. exact Hj.
Qed.

Lemma scan_mod32N_succ_48 :
  forall j, j < 48 ->
    mod32N (N.add (N.of_nat j) (N.of_nat 1)) = N.of_nat (j + 1).
Proof.
  intros j Hj.
  pose proof (scan_succ_lt_two32N_48 j Hj) as Hs.
  unfold mod32N.
  rewrite (N_land_mask_small _ Hs).
  apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id, Nat2N.id.
  reflexivity.
Qed.

Lemma scan_add_k_zero_48 :
  forall j, j < 48 ->
    pack_k
      (N.eqb (mod32N (N.add (N.of_nat j) (N.of_nat 1))) 0%N)
      (N.leb two32 (N.add (N.of_nat j) (N.of_nat 1))) = 0.
Proof.
  intros j Hj.
  rewrite (scan_mod32N_succ_48 j Hj).
  assert (Hle : N.leb two32 (N.add (N.of_nat j) (N.of_nat 1)) = false).
  { apply (proj2 (N.leb_gt two32
      (N.add (N.of_nat j) (N.of_nat 1)))).
    exact (scan_succ_lt_two32N_48 j Hj). }
  rewrite Hle.
  assert (Heq : N.eqb (N.of_nat (j + 1)) 0%N = false).
  { apply N.eqb_neq. intro H0.
    apply (f_equal N.to_nat) in H0.
    rewrite Nat2N.id in H0. cbn in H0. lia. }
  rewrite Heq.
  reflexivity.
Qed.

Lemma Sym3_halted :
  forall c K j r7 r9, lp_halted (Sym3 c K j r7 r9) = false.
Proof.
  intros. unfold Sym3. rewrite lp_exec_jmp_halted.
  exact (Sym2_halted c K j r7 r9).
Qed.

Lemma Sym3_length :
  forall c K j r7 r9, List.length (lp_reg (Sym3 c K j r7 r9)) = 16.
Proof.
  intros. unfold Sym3. rewrite lp_exec_reg_length.
  exact (Sym2_length c K j r7 r9).
Qed.

Lemma Sym3_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Sym3 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Sym3. rewrite literal_lp_mem_pJMP.
  exact (Sym2_decode c K j r7 r9 pc H).
Qed.

Lemma Sym3_regN8 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Sym3 c K j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold Sym3. rewrite lp_exec_jmp_regN.
  unfold Sym2. rewrite lp_exec_cmp_regN.
  unfold Sym1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 8) by lia.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 8) by lia.
  unfold Scan4. rewrite (lp_exec_add_regN_neq _ 7 7 5 8) by lia.
  unfold Scan3. rewrite (lp_exec_shl_regN_neq _ 7 8 3 8) by lia.
  unfold Scan2. rewrite lp_exec_jmp_regN.
  unfold Scan1. rewrite lp_exec_cmp_regN.
  exact (Scan_regN8 c K j r7 r9).
Qed.

Lemma Sym3_regN13 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Sym3 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold Sym3, Sym2, Sym1, Scan7, Scan6, Scan5, Scan4, Scan3, Scan2, Scan1, Scan.
  change (lget_regN (lp_reg (S30 c K)) 13 = 1%N).
  exact (S30_regN13 c K).
Qed.

Lemma Ret1_regN8 :
  forall c K j r7 r9, j < 48 ->
    lget_regN (lp_reg (Ret1 c K j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros c K j r7 r9 Hj. unfold Ret1.
  change (lget_regN
    (lset_word (lp_reg (Sym3 c K j r7 r9)) 8
      (mod32N (N.add (lget_regN (lp_reg (Sym3 c K j r7 r9)) 8)
                      (lget_regN (lp_reg (Sym3 c K j r7 r9)) 13)))) 8 =
    N.of_nat (j + 1)).
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (rewrite Sym3_length; lia).
  rewrite (Sym3_regN8 c K j r7 r9).
  rewrite (Sym3_regN13 c K j r7 r9).
  apply scan_mod32N_succ_48. exact Hj.
Qed.

Lemma Ret1_k :
  forall c K j r7 r9, j < 48 -> lp_k (Ret1 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 Hj. unfold Ret1.
  change (pack_k
    (N.eqb (mod32N (N.add
      (lget_regN (lp_reg (Sym3 c K j r7 r9)) 8)
      (lget_regN (lp_reg (Sym3 c K j r7 r9)) 13))) 0%N)
    (N.leb two32 (N.add
      (lget_regN (lp_reg (Sym3 c K j r7 r9)) 8)
      (lget_regN (lp_reg (Sym3 c K j r7 r9)) 13))) = 0).
  rewrite (Sym3_regN8 c K j r7 r9).
  rewrite (Sym3_regN13 c K j r7 r9).
  apply scan_add_k_zero_48. exact Hj.
Qed.

Lemma Ret1_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_pc (Ret1 c K j r7 r9) = 80.
Proof.
  intros c K j r7 r9 H40 H48 Hneq. unfold Ret1.
  change (S (lp_pc (Sym3 c K j r7 r9)) = 80).
  rewrite (Sym3_pc_neq c K j r7 r9 H40 H48 Hneq). reflexivity.
Qed.

Lemma Ret1_halted :
  forall c K j r7 r9, lp_halted (Ret1 c K j r7 r9) = false.
Proof.
  intros. unfold Ret1. rewrite lp_exec_add_halted.
  exact (Sym3_halted c K j r7 r9).
Qed.

Lemma Ret1_length :
  forall c K j r7 r9, List.length (lp_reg (Ret1 c K j r7 r9)) = 16.
Proof.
  intros. unfold Ret1. rewrite lp_exec_reg_length.
  exact (Sym3_length c K j r7 r9).
Qed.

Lemma Ret1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Ret1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Ret1. rewrite literal_lp_mem_pADD.
  exact (Sym3_decode c K j r7 r9 pc H).
Qed.

Lemma Ret2_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_pc (Ret2 c K j r7 r9) = 47.
Proof.
  intros c K j r7 r9 H40 H48 Hneq. unfold Ret2.
  change ((if pred_passes (pred_nat pALWAYS) (lp_k (Ret1 c K j r7 r9))
           then 47 else S (lp_pc (Ret1 c K j r7 r9))) = 47).
  rewrite (Ret1_k c K j r7 r9 H48).
  rewrite (Ret1_pc c K j r7 r9 H40 H48 Hneq). reflexivity.
Qed.

Lemma Ret2_halted :
  forall c K j r7 r9, lp_halted (Ret2 c K j r7 r9) = false.
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_halted.
  exact (Ret1_halted c K j r7 r9).
Qed.

Lemma Ret2_length :
  forall c K j r7 r9, List.length (lp_reg (Ret2 c K j r7 r9)) = 16.
Proof.
  intros. unfold Ret2. rewrite lp_exec_reg_length.
  exact (Ret1_length c K j r7 r9).
Qed.


Lemma Ret2_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Ret2 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7.
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_regN.
  unfold Ret1. rewrite (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  unfold Sym3. rewrite lp_exec_jmp_regN.
  unfold Sym2. rewrite lp_exec_cmp_regN.
  unfold Sym1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 7) by lia.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 7) by lia.
  reflexivity.
Qed.

Lemma Ret2_regN9 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Ret2 c K j r7 r9)) 9 =
    lget_regN (lp_reg (Sym1 c K j r7 r9)) 9.
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_regN.
  unfold Ret1. rewrite (lp_exec_add_regN_neq _ 8 8 13 9) by lia.
  unfold Sym3. rewrite lp_exec_jmp_regN.
  unfold Sym2. rewrite lp_exec_cmp_regN.
  reflexivity.
Qed.

Lemma Ret2_regN8 :
  forall c K j r7 r9, j < 48 ->
    lget_regN (lp_reg (Ret2 c K j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_regN.
  apply (Ret1_regN8 c K j r7 r9 H).
Qed.

Lemma Ret2_regN_other :
  forall c K j r7 r9 i,
    i <> 7 -> i <> 8 -> i <> 9 ->
    lget_regN (lp_reg (Ret2 c K j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros c K j r7 r9 i H7 H8 H9.
  unfold Ret2. rewrite lp_exec_jmp_regN.
  unfold Ret1. rewrite (lp_exec_add_regN_neq _ 8 8 13 i) by exact H8.
  unfold Sym3. rewrite lp_exec_jmp_regN.
  unfold Sym2. rewrite lp_exec_cmp_regN.
  unfold Sym1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 i) by exact H9.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 i) by exact H9.
  unfold Scan4. rewrite (lp_exec_add_regN_neq _ 7 7 5 i) by exact H7.
  unfold Scan3. rewrite (lp_exec_shl_regN_neq _ 7 8 3 i) by exact H7.
  unfold Scan2. rewrite lp_exec_jmp_regN.
  unfold Scan1. rewrite lp_exec_cmp_regN.
  unfold Scan.
  change (lget_regN
    (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9)
      8 (N.of_nat j)) i = lget_regN (lp_reg (S30 c K)) i).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ i) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ i) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ i) by lia.
  reflexivity.
Qed.

Lemma Ret2_mem :
  forall c K j r7 r9, lp_mem (Ret2 c K j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold Ret2. rewrite literal_lp_mem_pJMP.
  unfold Ret1. rewrite literal_lp_mem_pADD.
  unfold Sym3. rewrite literal_lp_mem_pJMP.
  unfold Sym2. rewrite literal_lp_mem_pCMP.
  unfold Sym1. rewrite literal_lp_mem_pLD.
  unfold Scan7. rewrite literal_lp_mem_pJMP.
  unfold Scan6. rewrite literal_lp_mem_pCMP.
  unfold Scan5. rewrite literal_lp_mem_pLD.
  unfold Scan4. rewrite literal_lp_mem_pADD.
  unfold Scan3. rewrite literal_lp_mem_pSHL.
  unfold Scan2. rewrite literal_lp_mem_pJMP.
  unfold Scan1. rewrite literal_lp_mem_pCMP.
  unfold Scan. reflexivity.
Qed.

Lemma Ret2_out :
  forall c K j r7 r9, lp_out (Ret2 c K j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_out.
  unfold Ret1. rewrite lp_exec_add_out.
  unfold Sym3. rewrite lp_exec_jmp_out.
  unfold Sym2. rewrite lp_exec_cmp_out.
  unfold Sym1. rewrite lp_exec_ld_out.
  unfold Scan7. rewrite lp_exec_jmp_out.
  unfold Scan6. rewrite lp_exec_cmp_out.
  unfold Scan5. rewrite lp_exec_ld_out.
  unfold Scan4. rewrite lp_exec_add_out.
  unfold Scan3. rewrite lp_exec_shl_out.
  unfold Scan2. rewrite lp_exec_jmp_out.
  unfold Scan1. rewrite lp_exec_cmp_out.
  unfold Scan. reflexivity.
Qed.

Lemma Ret2_k :
  forall c K j r7 r9, j < 48 -> lp_k (Ret2 c K j r7 r9) = 0.
Proof.
  intros. unfold Ret2. rewrite lp_exec_jmp_k.
  exact (Ret1_k c K j r7 r9 H).
Qed.

Lemma Ret2_reg_eq :
  forall c K j r7 r9, j < 48 ->
    lp_reg (Ret2 c K j r7 r9) =
    lp_reg (Scan c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9)).
Proof.
  intros c K j r7 r9 H48. apply reg_ext.
  - exact (eq_trans (Ret2_length c K j r7 r9)
      (eq_sym (Scan_length c K (j+1) _ _))).
  - intro i.
    destruct (Nat.eq_dec i 7) as [-> | Hi7].
    + apply eq_trans with
        (y := lget_regN (lp_reg (Scan4 c K j r7 r9)) 7).
      * apply (Ret2_regN7 c K j r7 r9).
      * symmetry. apply (Scan_regN7 c K (j+1) _ _).
    + destruct (Nat.eq_dec i 8) as [-> | Hi8].
      * apply eq_trans with (y := N.of_nat (j + 1)).
        -- apply (Ret2_regN8 c K j r7 r9 H48).
        -- symmetry. apply (Scan_regN8 c K (j+1) _ _).
      * destruct (Nat.eq_dec i 9) as [-> | Hi9].
        -- apply eq_trans with
             (y := lget_regN (lp_reg (Sym1 c K j r7 r9)) 9).
           ++ apply (Ret2_regN9 c K j r7 r9).
           ++ symmetry. apply (Scan_regN9 c K (j+1) _ _).
        -- exact (eq_trans (Ret2_regN_other c K j r7 r9 i Hi7 Hi8 Hi9)
             (eq_sym (Scan_regN_other c K (j+1) _ _ i Hi7 Hi8 Hi9))).
Qed.

Lemma Ret2_eq_Scan :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    Ret2 c K j r7 r9 =
    Scan c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9).
Proof.
  intros c K j r7 r9 H40 H48 Hneq. apply lp_state_eq.
  - exact (eq_trans (Ret2_pc c K j r7 r9 H40 H48 Hneq)
      (eq_sym (Scan_pc c K (j+1) _ _))).
  - apply (Ret2_reg_eq c K j r7 r9 H48).
  - exact (eq_trans (Ret2_mem c K j r7 r9)
      (eq_sym (Scan_mem c K (j+1) _ _))).
  - exact (eq_trans (Ret2_k c K j r7 r9 H48)
      (eq_sym (Scan_k c K (j+1) _ _))).
  - exact (eq_trans (Ret2_halted c K j r7 r9)
      (eq_sym (Scan_halted c K (j+1) _ _))).
  - exact (eq_trans (Ret2_out c K j r7 r9)
      (eq_sym (Scan_out c K (j+1) _ _))).
Qed.

Lemma Sym2_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_step (Sym2 c K j r7 r9) = Sym3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48. unfold lp_step, Sym3.
  rewrite (Sym2_pc c K j r7 r9 H40 H48).
  rewrite (Sym2_decode c K j r7 r9 56) by lia. reflexivity.
Qed.

Lemma Sym3_step_neq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_step (Sym3 c K j r7 r9) = Ret1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hneq. unfold lp_step, Ret1.
  rewrite (Sym3_pc_neq c K j r7 r9 H40 H48 Hneq).
  rewrite (Sym3_decode c K j r7 r9 79) by lia. reflexivity.
Qed.

Lemma Ret1_step_neq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_step (Ret1 c K j r7 r9) = Ret2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hneq. unfold lp_step, Ret2.
  rewrite (Ret1_pc c K j r7 r9 H40 H48 Hneq).
  rewrite (Ret1_decode c K j r7 r9 80) by lia. reflexivity.
Qed.

Lemma Sym2_run_3_neq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_run 3 (Sym2 c K j r7 r9) = Ret2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hneq.
  rewrite (lp_run_succ 2 (Sym2 c K j r7 r9)
    (Sym2_halted c K j r7 r9)).
  rewrite (Sym2_step c K j r7 r9 H40 H48).
  rewrite (lp_run_succ 1 (Sym3 c K j r7 r9)
    (Sym3_halted c K j r7 r9)).
  rewrite (Sym3_step_neq c K j r7 r9 H40 H48 Hneq).
  rewrite (lp_run_succ 0 (Ret1 c K j r7 r9)
    (Ret1_halted c K j r7 r9)).
  rewrite (Ret1_step_neq c K j r7 r9 H40 H48 Hneq).
  reflexivity.
Qed.

Lemma Sym2_k_neq3 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_k (Sym2 c K j r7 r9) <> 3.
Proof.
  intros c K j r7 r9 H40 H48 Hneq.
  rewrite (Sym2_k c K j r7 r9 H40 H48).
  assert (Heqb : N.eqb (N.of_nat (j - 40))
      (lget_regN (lp_reg (S30 c K)) 4) = false).
  { apply N.eqb_neq. intro H; apply Hneq. symmetry. exact H. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j - 40))
              (lget_regN (lp_reg (S30 c K)) 4));
    intro H; discriminate H.
Qed.

Lemma Sym2_safe_3_neq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_run_safe 3 (Sym2 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hneq.
  change (lp_run_safe (S 2) (Sym2 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_S.
  - exact (Sym2_halted c K j r7 r9).
  - rewrite (Sym2_pc c K j r7 r9 H40 H48).
    rewrite (Sym2_decode c K j r7 r9 56) by lia. reflexivity.
  - rewrite (Sym2_pc c K j r7 r9 H40 H48). reflexivity.
  - apply LPInstrSide_jmp.
    apply (Sym2_k_neq3 c K j r7 r9 H40 H48 Hneq).
  - change (lp_run_safe 2 (Sym3 c K j r7 r9) fixture_prog_full).
    eapply lp_run_safe_S.
    + exact (Sym3_halted c K j r7 r9).
    + rewrite (Sym3_pc_neq c K j r7 r9 H40 H48 Hneq).
      rewrite (Sym3_decode c K j r7 r9 79) by lia. reflexivity.
    + rewrite (Sym3_pc_neq c K j r7 r9 H40 H48 Hneq). reflexivity.
    + apply LPInstrSide_add_local; [lia|lia|lia|lia|].
      rewrite (Sym3_regN8 c K j r7 r9).
      rewrite (Sym3_regN13 c K j r7 r9).
      rewrite Nat2N.id.
      change (j + 1 < 2 ^ 32).
      apply scan_succ_lt_two32_48. exact H48.
    + change (lp_run_safe 1 (Ret1 c K j r7 r9) fixture_prog_full).
      eapply lp_run_safe_S.
      * exact (Ret1_halted c K j r7 r9).
      * rewrite (Ret1_pc c K j r7 r9 H40 H48 Hneq).
        rewrite (Ret1_decode c K j r7 r9 80) by lia. reflexivity.
      * rewrite (Ret1_pc c K j r7 r9 H40 H48 Hneq). reflexivity.
      * apply LPInstrSide_jmp.
        rewrite (Ret1_k c K j r7 r9 H48). lia.
      * change (lp_run_safe 0 (Ret2 c K j r7 r9) fixture_prog_full).
        cbn. exact I.
Qed.

Print Assumptions Sym2_run_3_neq.
Print Assumptions Sym2_safe_3_neq.


(** ** Run equalities for the state-5 block and the matching branch *)

Lemma Scan_step3_48 :
  forall c K j r7 r9, j < 48 ->
    lp_step (Scan2 c K j r7 r9) = Scan3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H48. unfold lp_step, Scan3.
  rewrite (Scan2_pc_48 c K j r7 r9 H48).
  rewrite (Scan2_decode c K j r7 r9 49) by lia. reflexivity.
Qed.

Lemma Scan_step4_48 :
  forall c K j r7 r9, j < 48 ->
    lp_step (Scan3 c K j r7 r9) = Scan4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H48. unfold lp_step, Scan4.
  rewrite (Scan3_pc_48 c K j r7 r9 H48).
  rewrite (Scan3_decode c K j r7 r9 50) by lia. reflexivity.
Qed.

Lemma Scan_step5_48 :
  forall c K j r7 r9, j < 48 ->
    lp_step (Scan4 c K j r7 r9) = Scan5 c K j r7 r9.
Proof.
  intros c K j r7 r9 H48. unfold lp_step, Scan5.
  rewrite (Scan4_pc_48 c K j r7 r9 H48).
  rewrite (Scan4_decode c K j r7 r9 51) by lia. reflexivity.
Qed.

Lemma Scan_step6_48 :
  forall c K j r7 r9, j < 48 ->
    lp_step (Scan5 c K j r7 r9) = Scan6 c K j r7 r9.
Proof.
  intros c K j r7 r9 H48. unfold lp_step, Scan6.
  rewrite (Scan5_pc_48 c K j r7 r9 H48).
  rewrite (Scan5_decode c K j r7 r9 52) by lia. reflexivity.
Qed.

Lemma Scan_step7_state5 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_step (Scan6 c K j r7 r9) = Scan7 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48. unfold lp_step, Scan7.
  rewrite (Scan6_pc_48 c K j r7 r9 H48).
  rewrite (Scan6_decode c K j r7 r9 53) by lia. reflexivity.
Qed.

Lemma Scan_step8_sym :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_step (Scan7 c K j r7 r9) = Sym1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48. unfold lp_step, Sym1.
  rewrite (Scan7_pc_state5 c K j r7 r9 H40 H48).
  rewrite (Scan7_decode c K j r7 r9 54) by lia. reflexivity.
Qed.

Lemma Scan_step9_sym :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_step (Sym1 c K j r7 r9) = Sym2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48. unfold lp_step, Sym2.
  rewrite (Sym1_pc c K j r7 r9 H40 H48).
  rewrite (Sym1_decode c K j r7 r9 55) by lia. reflexivity.
Qed.

Lemma Scan_step2_any :
  forall c K j r7 r9,
    lp_step (Scan1 c K j r7 r9) = Scan2 c K j r7 r9.
Proof.
  intros c K j r7 r9. unfold lp_step, Scan2.
  rewrite (Scan1_pc c K j r7 r9).
  rewrite (Scan1_decode c K j r7 r9 48) by lia. reflexivity.
Qed.

Lemma Scan_match_run_nine :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_run 9 (Scan c K j r7 r9) = Sym2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (lp_run_succ 8 (Scan c K j r7 r9)
    (Scan_halted c K j r7 r9)).
  rewrite (Scan_step1 c K j r7 r9).
  rewrite (lp_run_succ 7 (Scan1 c K j r7 r9)
    (Scan1_halted c K j r7 r9)).
  rewrite (Scan_step2_any c K j r7 r9).
  rewrite (lp_run_succ 6 (Scan2 c K j r7 r9)
    (Scan2_halted c K j r7 r9)).
  rewrite (Scan_step3_48 c K j r7 r9 H48).
  rewrite (lp_run_succ 5 (Scan3 c K j r7 r9)
    (Scan3_halted c K j r7 r9)).
  rewrite (Scan_step4_48 c K j r7 r9 H48).
  rewrite (lp_run_succ 4 (Scan4 c K j r7 r9)
    (Scan4_halted c K j r7 r9)).
  rewrite (Scan_step5_48 c K j r7 r9 H48).
  rewrite (lp_run_succ 3 (Scan5 c K j r7 r9)
    (Scan5_halted c K j r7 r9)).
  rewrite (Scan_step6_48 c K j r7 r9 H48).
  rewrite (lp_run_succ 2 (Scan6 c K j r7 r9)
    (Scan6_halted c K j r7 r9)).
  rewrite (Scan_step7_state5 c K j r7 r9 H40 H48).
  rewrite (lp_run_succ 1 (Scan7 c K j r7 r9)
    (Scan7_halted c K j r7 r9)).
  rewrite (Scan_step8_sym c K j r7 r9 H40 H48).
  rewrite (lp_run_succ 0 (Sym1 c K j r7 r9)
    (Sym1_halted c K j r7 r9)).
  rewrite (Scan_step9_sym c K j r7 r9 H40 H48).
  reflexivity.
Qed.

Lemma Sym2_k_eq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_k (Sym2 c K j r7 r9) = 2.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (Sym2_k c K j r7 r9 H40 H48).
  rewrite Hsym.
  rewrite N_eqb_self, N_ltb_self.
  reflexivity.
Qed.

Lemma Sym2_run_1_eq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lp_run 1 (Sym2 c K j r7 r9) = Sym3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (lp_run_succ 0 (Sym2 c K j r7 r9)
    (Sym2_halted c K j r7 r9)).
  apply (Sym2_step c K j r7 r9 H40 H48).
Qed.

Lemma Sym2_safe_1_eq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Sym2 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  change (lp_run_safe (S 0) (Sym2 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_S.
  - exact (Sym2_halted c K j r7 r9).
  - rewrite (Sym2_pc c K j r7 r9 H40 H48).
    rewrite (Sym2_decode c K j r7 r9 56) by lia. reflexivity.
  - rewrite (Sym2_pc c K j r7 r9 H40 H48). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (Sym2_k_eq c K j r7 r9 H40 H48 Hsym). lia.
  - change (lp_run_safe 0 (Sym3 c K j r7 r9) fixture_prog_full).
    cbn. exact I.
Qed.

Lemma Scan_match_run_ten_eq :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 10 (Scan c K j r7 r9) = Sym3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  change (lp_run (9 + 1) (Scan c K j r7 r9) = Sym3 c K j r7 r9).
  rewrite (lp_run_add 9 1 (Scan c K j r7 r9)).
  2: { rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
       exact (Sym2_halted c K j r7 r9). }
  rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
  apply (Sym2_run_1_eq c K j r7 r9 H40 H48).
Qed.

Print Assumptions Scan_match_run_nine.
Print Assumptions Scan_match_run_ten_eq.
Print Assumptions Sym2_safe_1_eq.


(** ** Searching rows 40..47 for the source symbol *)

Lemma Scan_state5_cycle_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    exists r7' r9',
      lp_run 12 (Scan c K j r7 r9) = Scan c K (j + 1) r7' r9'.
Proof.
  intros c K j r7 r9 H40 H48 Hneq.
  exists (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7),
         (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9).
  change (lp_run (9 + 3) (Scan c K j r7 r9) =
          Scan c K (j + 1)
            (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
            (lget_regN (lp_reg (Sym1 c K j r7 r9)) 9)).
  rewrite (lp_run_add 9 3 (Scan c K j r7 r9)).
  2: { rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
       exact (Sym2_halted c K j r7 r9). }
  rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
  rewrite (Sym2_run_3_neq c K j r7 r9 H40 H48 Hneq).
  apply (Ret2_eq_Scan c K j r7 r9 H40 H48 Hneq).
Qed.

Lemma Scan_state5_cycle_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat (j - 40) ->
    lp_run_safe 12 (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hneq.
  change (lp_run_safe (9 + 3) (Scan c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 9) (b := 3).
  - apply (Scan_match_nine_safe c K j r7 r9 H40 H48).
  - rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
    apply (Sym2_safe_3_neq c K j r7 r9 H40 H48 Hneq).
Qed.

Lemma Scan_match_safe_ten :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 10 (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  change (lp_run_safe (9 + 1) (Scan c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 9) (b := 1).
  - apply (Scan_match_nine_safe c K j r7 r9 H40 H48).
  - rewrite (Scan_match_run_nine c K j r7 r9 H40 H48).
    apply (Sym2_safe_1_eq c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma lp_run_safe_append_Scan :
  forall a b c K j r7 r9,
    lp_run_safe a (Scan c K j r7 r9) fixture_prog_full ->
    lp_run_safe b (lp_run a (Scan c K j r7 r9)) fixture_prog_full ->
    lp_run_safe (a + b) (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_append.
  - exact H.
  - exact H0.
Qed.

(** ** Concrete eight-symbol search certificates *)

Lemma scan_row_neq :
  forall c K s k,
    k < s ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat ((40 + k) - 40).
Proof.
  intros c K s k Hk Hsym. rewrite Hsym.
  replace ((40 + k) - 40) with k by lia.
  intro H. apply (f_equal N.to_nat) in H.
  rewrite Nat2N.id in H. rewrite Nat2N.id in H. lia.
Qed.

Lemma scan_row_eq :
  forall c K s,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat ((40 + s) - 40).
Proof.
  intros c K s Hsym. rewrite Hsym.
  replace ((40 + s) - 40) with s by lia. reflexivity.
Qed.

Lemma scan_search_0 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 0 ->
    lp_run_safe 10 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  apply (Scan_match_safe_ten c K 40 r7 r9);
    [lia|lia| apply (scan_row_eq c K 0 Hsym)].
Qed.

Lemma scan_search_1 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 1 ->
    lp_run_safe 22 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 10) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 10 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 1 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 1 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    apply (Scan_match_safe_ten c K 41 r7_1 r9_1);
      [lia|lia| apply (scan_row_eq c K 1 Hsym)].
Qed.

Lemma scan_search_2 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 2 ->
    lp_run_safe 34 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 22) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 22 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 2 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 2 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 10) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 10 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 2 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 2 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      apply (Scan_match_safe_ten c K 42 r7_2 r9_2);
        [lia|lia| apply (scan_row_eq c K 2 Hsym)].
Qed.

Lemma scan_search_3 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 3 ->
    lp_run_safe 46 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 34) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 34 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 3 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 3 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 22) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 22 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 3 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 3 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      change (lp_run_safe (12 + 10) (Scan c K 42 r7_2 r9_2) fixture_prog_full).
      apply (lp_run_safe_append_Scan 12 10 c K 42 r7_2 r9_2).
      --- apply (Scan_state5_cycle_safe c K 42 r7_2 r9_2);
          [lia|lia| apply (scan_row_neq c K 3 2 ltac:(lia) Hsym)].
      --- destruct (Scan_state5_cycle_run c K 42 r7_2 r9_2 ltac:(lia) ltac:(lia)
          (scan_row_neq c K 3 2 ltac:(lia) Hsym)) as [r7_3 [r9_3 Heq_3]].
        rewrite Heq_3.
        apply (Scan_match_safe_ten c K 43 r7_3 r9_3);
          [lia|lia| apply (scan_row_eq c K 3 Hsym)].
Qed.

Lemma scan_search_4 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 4 ->
    lp_run_safe 58 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 46) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 46 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 4 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 4 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 34) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 34 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 4 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 4 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      change (lp_run_safe (12 + 22) (Scan c K 42 r7_2 r9_2) fixture_prog_full).
      apply (lp_run_safe_append_Scan 12 22 c K 42 r7_2 r9_2).
      --- apply (Scan_state5_cycle_safe c K 42 r7_2 r9_2);
          [lia|lia| apply (scan_row_neq c K 4 2 ltac:(lia) Hsym)].
      --- destruct (Scan_state5_cycle_run c K 42 r7_2 r9_2 ltac:(lia) ltac:(lia)
          (scan_row_neq c K 4 2 ltac:(lia) Hsym)) as [r7_3 [r9_3 Heq_3]].
        rewrite Heq_3.
        change (lp_run_safe (12 + 10) (Scan c K 43 r7_3 r9_3) fixture_prog_full).
        apply (lp_run_safe_append_Scan 12 10 c K 43 r7_3 r9_3).
        ---- apply (Scan_state5_cycle_safe c K 43 r7_3 r9_3);
            [lia|lia| apply (scan_row_neq c K 4 3 ltac:(lia) Hsym)].
        ---- destruct (Scan_state5_cycle_run c K 43 r7_3 r9_3 ltac:(lia) ltac:(lia)
            (scan_row_neq c K 4 3 ltac:(lia) Hsym)) as [r7_4 [r9_4 Heq_4]].
          rewrite Heq_4.
          apply (Scan_match_safe_ten c K 44 r7_4 r9_4);
            [lia|lia| apply (scan_row_eq c K 4 Hsym)].
Qed.

Lemma scan_search_5 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 5 ->
    lp_run_safe 70 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 58) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 58 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 5 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 5 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 46) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 46 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 5 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 5 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      change (lp_run_safe (12 + 34) (Scan c K 42 r7_2 r9_2) fixture_prog_full).
      apply (lp_run_safe_append_Scan 12 34 c K 42 r7_2 r9_2).
      --- apply (Scan_state5_cycle_safe c K 42 r7_2 r9_2);
          [lia|lia| apply (scan_row_neq c K 5 2 ltac:(lia) Hsym)].
      --- destruct (Scan_state5_cycle_run c K 42 r7_2 r9_2 ltac:(lia) ltac:(lia)
          (scan_row_neq c K 5 2 ltac:(lia) Hsym)) as [r7_3 [r9_3 Heq_3]].
        rewrite Heq_3.
        change (lp_run_safe (12 + 22) (Scan c K 43 r7_3 r9_3) fixture_prog_full).
        apply (lp_run_safe_append_Scan 12 22 c K 43 r7_3 r9_3).
        ---- apply (Scan_state5_cycle_safe c K 43 r7_3 r9_3);
            [lia|lia| apply (scan_row_neq c K 5 3 ltac:(lia) Hsym)].
        ---- destruct (Scan_state5_cycle_run c K 43 r7_3 r9_3 ltac:(lia) ltac:(lia)
            (scan_row_neq c K 5 3 ltac:(lia) Hsym)) as [r7_4 [r9_4 Heq_4]].
          rewrite Heq_4.
          change (lp_run_safe (12 + 10) (Scan c K 44 r7_4 r9_4) fixture_prog_full).
          apply (lp_run_safe_append_Scan 12 10 c K 44 r7_4 r9_4).
          ----- apply (Scan_state5_cycle_safe c K 44 r7_4 r9_4);
              [lia|lia| apply (scan_row_neq c K 5 4 ltac:(lia) Hsym)].
          ----- destruct (Scan_state5_cycle_run c K 44 r7_4 r9_4 ltac:(lia) ltac:(lia)
              (scan_row_neq c K 5 4 ltac:(lia) Hsym)) as [r7_5 [r9_5 Heq_5]].
            rewrite Heq_5.
            apply (Scan_match_safe_ten c K 45 r7_5 r9_5);
              [lia|lia| apply (scan_row_eq c K 5 Hsym)].
Qed.

Lemma scan_search_6 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 6 ->
    lp_run_safe 82 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 70) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 70 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 6 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 6 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 58) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 58 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 6 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 6 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      change (lp_run_safe (12 + 46) (Scan c K 42 r7_2 r9_2) fixture_prog_full).
      apply (lp_run_safe_append_Scan 12 46 c K 42 r7_2 r9_2).
      --- apply (Scan_state5_cycle_safe c K 42 r7_2 r9_2);
          [lia|lia| apply (scan_row_neq c K 6 2 ltac:(lia) Hsym)].
      --- destruct (Scan_state5_cycle_run c K 42 r7_2 r9_2 ltac:(lia) ltac:(lia)
          (scan_row_neq c K 6 2 ltac:(lia) Hsym)) as [r7_3 [r9_3 Heq_3]].
        rewrite Heq_3.
        change (lp_run_safe (12 + 34) (Scan c K 43 r7_3 r9_3) fixture_prog_full).
        apply (lp_run_safe_append_Scan 12 34 c K 43 r7_3 r9_3).
        ---- apply (Scan_state5_cycle_safe c K 43 r7_3 r9_3);
            [lia|lia| apply (scan_row_neq c K 6 3 ltac:(lia) Hsym)].
        ---- destruct (Scan_state5_cycle_run c K 43 r7_3 r9_3 ltac:(lia) ltac:(lia)
            (scan_row_neq c K 6 3 ltac:(lia) Hsym)) as [r7_4 [r9_4 Heq_4]].
          rewrite Heq_4.
          change (lp_run_safe (12 + 22) (Scan c K 44 r7_4 r9_4) fixture_prog_full).
          apply (lp_run_safe_append_Scan 12 22 c K 44 r7_4 r9_4).
          ----- apply (Scan_state5_cycle_safe c K 44 r7_4 r9_4);
              [lia|lia| apply (scan_row_neq c K 6 4 ltac:(lia) Hsym)].
          ----- destruct (Scan_state5_cycle_run c K 44 r7_4 r9_4 ltac:(lia) ltac:(lia)
              (scan_row_neq c K 6 4 ltac:(lia) Hsym)) as [r7_5 [r9_5 Heq_5]].
            rewrite Heq_5.
            change (lp_run_safe (12 + 10) (Scan c K 45 r7_5 r9_5) fixture_prog_full).
            apply (lp_run_safe_append_Scan 12 10 c K 45 r7_5 r9_5).
            ------ apply (Scan_state5_cycle_safe c K 45 r7_5 r9_5);
                [lia|lia| apply (scan_row_neq c K 6 5 ltac:(lia) Hsym)].
            ------ destruct (Scan_state5_cycle_run c K 45 r7_5 r9_5 ltac:(lia) ltac:(lia)
                (scan_row_neq c K 6 5 ltac:(lia) Hsym)) as [r7_6 [r9_6 Heq_6]].
              rewrite Heq_6.
              apply (Scan_match_safe_ten c K 46 r7_6 r9_6);
                [lia|lia| apply (scan_row_eq c K 6 Hsym)].
Qed.

Lemma scan_search_7 :
  forall c K r7 r9,
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat 7 ->
    lp_run_safe 94 (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K r7 r9 Hsym.
  change (lp_run_safe (12 + 82) (Scan c K 40 r7 r9) fixture_prog_full).
  apply (lp_run_safe_append_Scan 12 82 c K 40 r7 r9).
  - apply (Scan_state5_cycle_safe c K 40 r7 r9);
      [lia|lia| apply (scan_row_neq c K 7 0 ltac:(lia) Hsym)].
  - destruct (Scan_state5_cycle_run c K 40 r7 r9 ltac:(lia) ltac:(lia)
      (scan_row_neq c K 7 0 ltac:(lia) Hsym)) as [r7_1 [r9_1 Heq_1]].
    rewrite Heq_1.
    change (lp_run_safe (12 + 70) (Scan c K 41 r7_1 r9_1) fixture_prog_full).
    apply (lp_run_safe_append_Scan 12 70 c K 41 r7_1 r9_1).
    -- apply (Scan_state5_cycle_safe c K 41 r7_1 r9_1);
        [lia|lia| apply (scan_row_neq c K 7 1 ltac:(lia) Hsym)].
    -- destruct (Scan_state5_cycle_run c K 41 r7_1 r9_1 ltac:(lia) ltac:(lia)
        (scan_row_neq c K 7 1 ltac:(lia) Hsym)) as [r7_2 [r9_2 Heq_2]].
      rewrite Heq_2.
      change (lp_run_safe (12 + 58) (Scan c K 42 r7_2 r9_2) fixture_prog_full).
      apply (lp_run_safe_append_Scan 12 58 c K 42 r7_2 r9_2).
      --- apply (Scan_state5_cycle_safe c K 42 r7_2 r9_2);
          [lia|lia| apply (scan_row_neq c K 7 2 ltac:(lia) Hsym)].
      --- destruct (Scan_state5_cycle_run c K 42 r7_2 r9_2 ltac:(lia) ltac:(lia)
          (scan_row_neq c K 7 2 ltac:(lia) Hsym)) as [r7_3 [r9_3 Heq_3]].
        rewrite Heq_3.
        change (lp_run_safe (12 + 46) (Scan c K 43 r7_3 r9_3) fixture_prog_full).
        apply (lp_run_safe_append_Scan 12 46 c K 43 r7_3 r9_3).
        ---- apply (Scan_state5_cycle_safe c K 43 r7_3 r9_3);
            [lia|lia| apply (scan_row_neq c K 7 3 ltac:(lia) Hsym)].
        ---- destruct (Scan_state5_cycle_run c K 43 r7_3 r9_3 ltac:(lia) ltac:(lia)
            (scan_row_neq c K 7 3 ltac:(lia) Hsym)) as [r7_4 [r9_4 Heq_4]].
          rewrite Heq_4.
          change (lp_run_safe (12 + 34) (Scan c K 44 r7_4 r9_4) fixture_prog_full).
          apply (lp_run_safe_append_Scan 12 34 c K 44 r7_4 r9_4).
          ----- apply (Scan_state5_cycle_safe c K 44 r7_4 r9_4);
              [lia|lia| apply (scan_row_neq c K 7 4 ltac:(lia) Hsym)].
          ----- destruct (Scan_state5_cycle_run c K 44 r7_4 r9_4 ltac:(lia) ltac:(lia)
              (scan_row_neq c K 7 4 ltac:(lia) Hsym)) as [r7_5 [r9_5 Heq_5]].
            rewrite Heq_5.
            change (lp_run_safe (12 + 22) (Scan c K 45 r7_5 r9_5) fixture_prog_full).
            apply (lp_run_safe_append_Scan 12 22 c K 45 r7_5 r9_5).
            ------ apply (Scan_state5_cycle_safe c K 45 r7_5 r9_5);
                [lia|lia| apply (scan_row_neq c K 7 5 ltac:(lia) Hsym)].
            ------ destruct (Scan_state5_cycle_run c K 45 r7_5 r9_5 ltac:(lia) ltac:(lia)
                (scan_row_neq c K 7 5 ltac:(lia) Hsym)) as [r7_6 [r9_6 Heq_6]].
              rewrite Heq_6.
              change (lp_run_safe (12 + 10) (Scan c K 46 r7_6 r9_6) fixture_prog_full).
              apply (lp_run_safe_append_Scan 12 10 c K 46 r7_6 r9_6).
              ------- apply (Scan_state5_cycle_safe c K 46 r7_6 r9_6);
                  [lia|lia| apply (scan_row_neq c K 7 6 ltac:(lia) Hsym)].
              ------- destruct (Scan_state5_cycle_run c K 46 r7_6 r9_6 ltac:(lia) ltac:(lia)
                  (scan_row_neq c K 7 6 ltac:(lia) Hsym)) as [r7_7 [r9_7 Heq_7]].
                rewrite Heq_7.
                apply (Scan_match_safe_ten c K 47 r7_7 r9_7);
                  [lia|lia| apply (scan_row_eq c K 7 Hsym)].
Qed.

Theorem scan_state5_search_safe_all :
  forall c K s r7 r9,
    s < 8 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lp_run_safe (12 * s + 10) (Scan c K 40 r7 r9) fixture_prog_full.
Proof.
  intros c K s.
  destruct s as [|[|[|[|[|[|[|[|s]]]]]]]];
    intros r7 r9 H8 Hsym.
  - apply scan_search_0; exact Hsym.
  - apply scan_search_1; exact Hsym.
  - apply scan_search_2; exact Hsym.
  - apply scan_search_3; exact Hsym.
  - apply scan_search_4; exact Hsym.
  - apply scan_search_5; exact Hsym.
  - apply scan_search_6; exact Hsym.
  - apply scan_search_7; exact Hsym.
  - exfalso; lia.
Qed.

Print Assumptions scan_state5_search_safe_all.


Lemma lp_run_safe_39_plus_search :
  forall c K s,
    s < 8 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lp_run_safe (381 + (12 * s + 10)) (lp_load_window c K)
      fixture_prog_full.
Proof.
  intros c K s H8 Hsym.
  destruct (lp_run_381_exists c K) as [r7 [r9 Heq]].
  change (lp_run_safe (381 + (12 * s + 10)) (lp_load_window c K)
          fixture_prog_full).
  eapply lp_run_safe_append with (a := 381) (b := 12 * s + 10).
  - apply lp_run_safe_39_plus_scan.
  - rewrite Heq.
    apply (scan_state5_search_safe_all c K s r7 r9 H8 Hsym).
Qed.

Theorem bounded_window_bridge_search :
  forall c K s,
    s < 8 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    Rlp (lp_run (381 + (12 * s + 10)) (lp_load_window c K))
        (vm_run_p (381 + (12 * s + 10)) fixture_prog_full
           (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run (381 + (12 * s + 10))
                           (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run (381 + (12 * s + 10))
                        (lp_load_window c K))).
Proof.
  intros c K s H8 Hsym.
  apply bounded_window_bridge.
  apply (lp_run_safe_39_plus_search c K s H8 Hsym).
Qed.

Print Assumptions lp_run_safe_39_plus_search.
Print Assumptions bounded_window_bridge_search.


(** ** Action-block fields of the state-5 rows *)

Definition action_write (s : nat) : nat :=
  match s with
  | 0 => 2 | 1 => 3 | 2 => 2 | 3 => 3
  | 4 => 4 | 5 => 5 | 6 => 6 | 7 => 7
  | _ => 0
  end.

Definition action_move (s : nat) : nat :=
  match s with 5 => 2 | _ => 0 end.

Definition action_next (s : nat) : nat :=
  match s with 5 => 1 | _ => 5 end.

Lemma fixture_field2_40_47 :
  forall j, 40 <= j -> j < 48 ->
    nth 2 (nth j fixture_table []) 0 = action_write (j - 40).
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma fixture_field3_40_47 :
  forall j, 40 <= j -> j < 48 ->
    nth 3 (nth j fixture_table []) 0 = action_move (j - 40).
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma fixture_field4_40_47 :
  forall j, 40 <= j -> j < 48 ->
    nth 4 (nth j fixture_table []) 0 = action_next (j - 40).
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma fixture_field5_40_47 :
  forall j, 40 <= j -> j < 48 ->
    nth 5 (nth j fixture_table []) 0 = 0.
Proof.
  intros j H40 H48.
  do 40 (destruct j as [|j]; [exfalso; lia |]).
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  destruct j as [|j]; [vm_compute; reflexivity |].
  exfalso; lia.
Qed.

Lemma scan_table_field2_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8*j + 2)) =
    N.of_nat (action_write (j - 40)).
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8*j + 2))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8*j + 2)) =
          N.of_nat (action_write (j - 40))).
  apply N2Nat.inj. rewrite Nat2N.id.
  change (payload_word (literal_word_at (fixture_table_base + 8*j + 2)) =
          action_write (j - 40)).
  assert (Hrow := literal_table_payload_row j 2
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_field2_40_47 j H40 H48).
Qed.

Lemma scan_table_field3_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8*j + 3)) =
    N.of_nat (action_move (j - 40)).
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8*j + 3))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8*j + 3)) =
          N.of_nat (action_move (j - 40))).
  apply N2Nat.inj. rewrite Nat2N.id.
  change (payload_word (literal_word_at (fixture_table_base + 8*j + 3)) =
          action_move (j - 40)).
  assert (Hrow := literal_table_payload_row j 3
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_field3_40_47 j H40 H48).
Qed.

Lemma scan_table_field4_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8*j + 4)) =
    N.of_nat (action_next (j - 40)).
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8*j + 4))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8*j + 4)) =
          N.of_nat (action_next (j - 40))).
  apply N2Nat.inj. rewrite Nat2N.id.
  change (payload_word (literal_word_at (fixture_table_base + 8*j + 4)) =
          action_next (j - 40)).
  assert (Hrow := literal_table_payload_row j 4
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_field4_40_47 j H40 H48).
Qed.

Lemma scan_table_field5_40_47 :
  forall c K j, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8*j + 5)) =
    0%N.
Proof.
  intros c K j H40 H48.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8*j + 5))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8*j + 5)) = 0%N).
  apply N2Nat.inj.
  change (payload_word (literal_word_at (fixture_table_base + 8*j + 5)) = 0).
  assert (Hrow := literal_table_payload_row j 5
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply (fixture_field5_40_47 j H40 H48).
Qed.

Print Assumptions scan_table_field2_40_47.
Print Assumptions scan_table_field5_40_47.


(** ** Concrete frontier register values for the action block *)

Lemma Sym3_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (Sym3 c K j r7 r9)) 2 = 166%N.
Proof. intros. reflexivity. Qed.

Lemma Sym3_regN3 :
  forall c K j r7 r9, lget_regN (lp_reg (Sym3 c K j r7 r9)) 3 = 4262%N.
Proof. intros. reflexivity. Qed.

Lemma Sym3_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (Sym3 c K j r7 r9)) 15 = 32%N.
Proof. intros. reflexivity. Qed.

Print Assumptions Sym3_regN2.
Print Assumptions Sym3_regN3.
Print Assumptions Sym3_regN15.


Lemma Sym3_reg2 :
  forall c K j r7 r9, lget_reg (lp_reg (Sym3 c K j r7 r9)) 2 = 166.
Proof.
  intros. unfold lget_reg. rewrite (Sym3_regN2 c K j r7 r9). reflexivity.
Qed.

Lemma Sym3_reg3 :
  forall c K j r7 r9, lget_reg (lp_reg (Sym3 c K j r7 r9)) 3 = 4262.
Proof.
  intros. unfold lget_reg. rewrite (Sym3_regN3 c K j r7 r9). reflexivity.
Qed.

Lemma Sym3_reg15 :
  forall c K j r7 r9, lget_reg (lp_reg (Sym3 c K j r7 r9)) 15 = 32.
Proof.
  intros. unfold lget_reg. rewrite (Sym3_regN15 c K j r7 r9). reflexivity.
Qed.

Lemma Sym3_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (Sym3 c K j r7 r9)) 0 = 0%N.
Proof. intros. reflexivity. Qed.

Lemma MemP_wf_S30 :
  forall c K, MemP_wf (lp_mem (S30 c K)).
Proof.
  intros.
  unfold S30, S29, S28, S27, S26, S25, S24, S23, S22, S21, S20, S19,
    S18, S17, S16, S15, S14, S13, S12, S11, S10, S9, S8, S7.
  repeat apply lp_exec_mem_wf.
  apply MemP_wf_S7.
Qed.

Lemma MemP_wf_Sym3 :
  forall c K j r7 r9, MemP_wf (lp_mem (Sym3 c K j r7 r9)).
Proof.
  intros. change (MemP_wf (lp_mem (S30 c K))).
  apply MemP_wf_S30.
Qed.

Lemma mem_get_after_action_st :
  forall c K j v, 40 <= j -> j < 48 ->
    mem_get (mem_set (lp_mem (S30 c K)) 4262 v)
      (fixture_table_base + 8*j + 3) =
    mem_get (lp_mem (S30 c K)) (fixture_table_base + 8*j + 3).
Proof.
  intros. apply mem_get_mem_set_neq_all.
  - apply MemP_wf_S30.
  - lia.
  - unfold fixture_table_base; lia.
Qed.

Print Assumptions Sym3_reg3.
Print Assumptions MemP_wf_Sym3.
Print Assumptions mem_get_after_action_st.


(** ** Action prelude and move-branch decision *)

Lemma lp_exec_st_halted :
  forall L d a imm, lp_halted (lp_exec L (pST d a imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_movi_halted :
  forall L d imm, lp_halted (lp_exec L (pMOVI d imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_ld_pc :
  forall L d a imm, lp_pc (lp_exec L (pLD d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_st_pc :
  forall L d a imm, lp_pc (lp_exec L (pST d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_movi_pc :
  forall L d imm, lp_pc (lp_exec L (pMOVI d imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_cmp_pc :
  forall L a b, lp_pc (lp_exec L (pCMP a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_jmp_pc :
  forall L p t,
    lp_pc (lp_exec L (pJMP p t)) =
    (if pred_passes (pred_nat p) (lp_k L) then t else S (lp_pc L)).
Proof. reflexivity. Qed.

Lemma lp_exec_ld_reg :
  forall L d a imm,
    lp_reg (lp_exec L (pLD d a imm)) =
    lset_word (lp_reg L) d
      (word_payload
         (mem_get (lp_mem L) (lget_reg (lp_reg L) a + imm))).
Proof. reflexivity. Qed.

Lemma lp_exec_st_reg :
  forall L d a imm, lp_reg (lp_exec L (pST d a imm)) = lp_reg L.
Proof. reflexivity. Qed.

Lemma lp_exec_movi_reg :
  forall L d imm,
    lp_reg (lp_exec L (pMOVI d imm)) = lset_word (lp_reg L) d (N.of_nat imm).
Proof. reflexivity. Qed.

Lemma lp_exec_cmp_reg :
  forall L a b, lp_reg (lp_exec L (pCMP a b)) = lp_reg L.
Proof. reflexivity. Qed.

Lemma lp_exec_jmp_reg :
  forall L p t, lp_reg (lp_exec L (pJMP p t)) = lp_reg L.
Proof. reflexivity. Qed.

Lemma lp_exec_cmp_k :
  forall L a b,
    lp_k (lp_exec L (pCMP a b)) =
    pack_k
      (N.eqb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))
      (N.ltb (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)).
Proof. reflexivity. Qed.

Lemma lp_exec_ld_regN_eq :
  forall L d a imm, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_exec L (pLD d a imm))) d =
    word_payload
      (mem_get (lp_mem L) (lget_reg (lp_reg L) a + imm)).
Proof.
  intros L d a imm Hlen.
  change (lget_regN
    (lset_word (lp_reg L) d
      (word_payload
         (mem_get (lp_mem L) (lget_reg (lp_reg L) a + imm)))) d =
    word_payload
      (mem_get (lp_mem L) (lget_reg (lp_reg L) a + imm))).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_exec_movi_regN_eq :
  forall L d imm, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_exec L (pMOVI d imm))) d = N.of_nat imm.
Proof.
  intros L d imm Hlen.
  change (lget_regN (lset_word (lp_reg L) d (N.of_nat imm)) d =
          N.of_nat imm).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_exec_movi_regN_neq :
  forall L d imm i, i <> d ->
    lget_regN (lp_reg (lp_exec L (pMOVI d imm))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros L d imm i Hneq.
  change (lget_regN (lset_word (lp_reg L) d (N.of_nat imm)) i =
          lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Definition Act1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Sym3 c K j r7 r9) (pLD 9 7 2).
Definition Act2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act1 c K j r7 r9) (pST 9 3 0).
Definition Act3 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act2 c K j r7 r9) (pLD 9 7 3).
Definition Act4 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act3 c K j r7 r9) (pMOVI 10 0).
Definition Act5 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act4 c K j r7 r9) (pCMP 9 10).
Definition Act6 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act5 c K j r7 r9) (pJMP pEQ 67).

Lemma Sym3_mem :
  forall c K j r7 r9, lp_mem (Sym3 c K j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold Sym3. rewrite literal_lp_mem_pJMP.
  unfold Sym2. rewrite literal_lp_mem_pCMP.
  unfold Sym1. rewrite literal_lp_mem_pLD.
  apply (Scan7_mem c K j r7 r9).
Qed.

Lemma Sym3_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Sym3 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7.
Proof.
  intros. unfold Sym3. rewrite lp_exec_jmp_regN.
  unfold Sym2. rewrite lp_exec_cmp_regN.
  unfold Sym1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 7) by lia.
  apply (Scan7_regN7 c K j r7 r9).
Qed.

Lemma Sym3_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (Sym3 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 H48. unfold lget_reg.
  rewrite (Sym3_regN7 c K j r7 r9).
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_48. exact H48.
Qed.

Lemma MemP_wf_Act1 :
  forall c K j r7 r9, MemP_wf (lp_mem (Act1 c K j r7 r9)).
Proof.
  intros. unfold Act1. rewrite literal_lp_mem_pLD.
  apply (MemP_wf_Sym3 c K j r7 r9).
Qed.

Lemma Act1_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Act1 c K j r7 r9) = 58.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Act1.
  rewrite lp_exec_ld_pc.
  rewrite (Sym3_pc_eq c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act1_halted :
  forall c K j r7 r9, lp_halted (Act1 c K j r7 r9) = false.
Proof.
  intros. unfold Act1. rewrite lp_exec_ld_halted.
  exact (Sym3_halted c K j r7 r9).
Qed.

Lemma Act1_length :
  forall c K j r7 r9, List.length (lp_reg (Act1 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act1. rewrite lp_exec_reg_length.
  exact (Sym3_length c K j r7 r9).
Qed.

Lemma Act1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act1. rewrite literal_lp_mem_pLD.
  exact (Sym3_decode c K j r7 r9 pc H).
Qed.

Lemma Act1_mem :
  forall c K j r7 r9, lp_mem (Act1 c K j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold Act1. rewrite literal_lp_mem_pLD.
  apply (Sym3_mem c K j r7 r9).
Qed.

Lemma Act1_reg3 :
  forall c K j r7 r9, lget_reg (lp_reg (Act1 c K j r7 r9)) 3 = 4262.
Proof.
  intros. unfold Act1, lget_reg.
  rewrite (lp_exec_ld_regN_neq _ 9 7 2 3) by lia.
  rewrite (Sym3_regN3 c K j r7 r9). reflexivity.
Qed.

Lemma Act1_regN9 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (Act1 c K j r7 r9)) 9 =
    N.of_nat (action_write (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48. unfold Act1.
  rewrite (lp_exec_ld_regN_eq (Sym3 c K j r7 r9) 9 7 2)
    by (rewrite Sym3_length; lia).
  rewrite (Sym3_reg7 c K j r7 r9 ltac:(lia)).
  replace (j * 8 + 104 + 2)
    with (fixture_table_base + 8*j + 2) by (unfold fixture_table_base; lia).
  rewrite (Sym3_mem c K j r7 r9).
  apply (scan_table_field2_40_47 c K j H40 H48).
Qed.

Lemma Act2_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Act2 c K j r7 r9) = 59.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Act2.
  rewrite lp_exec_st_pc.
  rewrite (Act1_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act2_halted :
  forall c K j r7 r9, lp_halted (Act2 c K j r7 r9) = false.
Proof.
  intros. unfold Act2. rewrite lp_exec_st_halted.
  exact (Act1_halted c K j r7 r9).
Qed.

Lemma Act2_length :
  forall c K j r7 r9, List.length (lp_reg (Act2 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act2. rewrite lp_exec_reg_length.
  exact (Act1_length c K j r7 r9).
Qed.

Lemma Act2_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act2 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act2.
  rewrite (lp_exec_st_code (Act1 c K j r7 r9) 9 3 0 pc
    (MemP_wf_Act1 c K j r7 r9) H
    ltac:(rewrite (Act1_reg3 c K j r7 r9); lia)
    ltac:(rewrite (Act1_reg3 c K j r7 r9); lia)).
  apply (Act1_decode c K j r7 r9 pc H).
Qed.

Lemma Act1_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Act1 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Sym3 c K j r7 r9)) 7.
Proof.
  intros. unfold Act1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 2 7) by lia. reflexivity.
Qed.

Lemma Act2_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Act2 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Act1 c K j r7 r9)) 7.
Proof.
  intros. unfold Act2. rewrite lp_exec_st_reg. reflexivity.
Qed.

Lemma Act2_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (Act2 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 H48. unfold lget_reg.
  rewrite (Act2_regN7 c K j r7 r9).
  rewrite (Act1_regN7 c K j r7 r9).
  rewrite (Sym3_regN7 c K j r7 r9).
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_48. exact H48.
Qed.

Lemma Act2_mem :
  forall c K j r7 r9,
    lp_mem (Act2 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold Act2. rewrite literal_lp_mem_pST.
  rewrite (Act1_reg3 c K j r7 r9).
  rewrite (Act1_mem c K j r7 r9). reflexivity.
Qed.

Lemma Act3_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Act3 c K j r7 r9) = 60.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Act3.
  rewrite lp_exec_ld_pc.
  rewrite (Act2_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act3_halted :
  forall c K j r7 r9, lp_halted (Act3 c K j r7 r9) = false.
Proof.
  intros. unfold Act3. rewrite lp_exec_ld_halted.
  exact (Act2_halted c K j r7 r9).
Qed.

Lemma Act3_length :
  forall c K j r7 r9, List.length (lp_reg (Act3 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act3. rewrite lp_exec_reg_length.
  exact (Act2_length c K j r7 r9).
Qed.

Lemma Act3_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act3 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act3. rewrite literal_lp_mem_pLD.
  apply (Act2_decode c K j r7 r9 pc H).
Qed.

Lemma Act3_regN9 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (Act3 c K j r7 r9)) 9 =
    N.of_nat (action_move (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48. unfold Act3.
  rewrite (lp_exec_ld_regN_eq (Act2 c K j r7 r9) 9 7 3)
    by (rewrite Act2_length; lia).
  rewrite (Act2_reg7 c K j r7 r9 ltac:(lia)).
  replace (j * 8 + 104 + 3)
    with (fixture_table_base + 8*j + 3) by (unfold fixture_table_base; lia).
  rewrite (Act2_mem c K j r7 r9).
  rewrite (mem_get_after_action_st c K j
    (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10) H40 H48).
  apply (scan_table_field3_40_47 c K j H40 H48).
Qed.

Lemma Act4_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Act4 c K j r7 r9) = 61.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Act4.
  rewrite lp_exec_movi_pc.
  rewrite (Act3_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act4_halted :
  forall c K j r7 r9, lp_halted (Act4 c K j r7 r9) = false.
Proof.
  intros. unfold Act4. rewrite lp_exec_movi_halted.
  exact (Act3_halted c K j r7 r9).
Qed.

Lemma Act4_length :
  forall c K j r7 r9, List.length (lp_reg (Act4 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act4. rewrite lp_exec_reg_length.
  exact (Act3_length c K j r7 r9).
Qed.

Lemma Act4_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act4 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act4. rewrite literal_lp_mem_pMOVI.
  apply (Act3_decode c K j r7 r9 pc H).
Qed.

Lemma Act4_regN9 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Act4 c K j r7 r9)) 9 =
    lget_regN (lp_reg (Act3 c K j r7 r9)) 9.
Proof.
  intros. unfold Act4.
  rewrite (lp_exec_movi_regN_neq (Act3 c K j r7 r9) 10 0 9) by lia.
  reflexivity.
Qed.

Lemma Act4_regN10 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Act4 c K j r7 r9)) 10 = 0%N.
Proof.
  intros. unfold Act4.
  rewrite (lp_exec_movi_regN_eq (Act3 c K j r7 r9) 10 0)
    by (rewrite Act3_length; lia).
  reflexivity.
Qed.

Lemma Act5_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_pc (Act5 c K j r7 r9) = 62.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold Act5.
  rewrite lp_exec_cmp_pc.
  rewrite (Act4_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act5_halted :
  forall c K j r7 r9, lp_halted (Act5 c K j r7 r9) = false.
Proof.
  intros. unfold Act5. rewrite lp_exec_cmp_halted.
  exact (Act4_halted c K j r7 r9).
Qed.

Lemma Act5_length :
  forall c K j r7 r9, List.length (lp_reg (Act5 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act5. rewrite lp_exec_reg_length.
  exact (Act4_length c K j r7 r9).
Qed.

Lemma Act5_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act5 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act5. rewrite literal_lp_mem_pCMP.
  apply (Act4_decode c K j r7 r9 pc H).
Qed.

Lemma Act5_k_left :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    action_move (j - 40) = 0 ->
    lp_k (Act5 c K j r7 r9) = 2.
Proof.
  intros c K j r7 r9 H40 H48 Hmove. unfold Act5.
  rewrite lp_exec_cmp_k.
  rewrite (Act4_regN9 c K j r7 r9).
  rewrite (Act4_regN10 c K j r7 r9).
  rewrite (Act3_regN9 c K j r7 r9 H40 H48).
  rewrite Hmove.
  rewrite N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma Act5_k_right :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    action_move (j - 40) = 2 ->
    lp_k (Act5 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 H40 H48 Hmove. unfold Act5.
  rewrite lp_exec_cmp_k.
  rewrite (Act4_regN9 c K j r7 r9).
  rewrite (Act4_regN10 c K j r7 r9).
  rewrite (Act3_regN9 c K j r7 r9 H40 H48).
  rewrite Hmove.
  reflexivity.
Qed.

Lemma Act6_pc_left :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_pc (Act6 c K j r7 r9) = 67.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold Act6.
  rewrite lp_exec_jmp_pc.
  rewrite (Act5_k_left c K j r7 r9 H40 H48 Hmove).
  rewrite (Act5_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Lemma Act6_pc_right :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (Act6 c K j r7 r9) = 63.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold Act6.
  rewrite lp_exec_jmp_pc.
  rewrite (Act5_k_right c K j r7 r9 H40 H48 Hmove).
  rewrite (Act5_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
Qed.

Print Assumptions Act1_regN9.
Print Assumptions Act2_reg7.
Print Assumptions Act3_regN9.
Print Assumptions Act4_regN10.
Print Assumptions Act5_k_left.
Print Assumptions Act5_k_right.
Print Assumptions Act6_pc_left.
Print Assumptions Act6_pc_right.

(** ** Branch and writeback step projections *)

Lemma lp_exec_sub_pc :
  forall L d a b, lp_pc (lp_exec L (pSUB d a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_add_pc :
  forall L d a b, lp_pc (lp_exec L (pADD d a b)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_sub_halted :
  forall L d a b, lp_halted (lp_exec L (pSUB d a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_add_halted :
  forall L d a b, lp_halted (lp_exec L (pADD d a b)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_sub_mem :
  forall L d a b, lp_mem (lp_exec L (pSUB d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_exec_add_mem :
  forall L d a b, lp_mem (lp_exec L (pADD d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_exec_sub_k :
  forall L d a b,
    lp_k (lp_exec L (pSUB d a b)) =
    pack_k
      (N.eqb (sub32N (lget_regN (lp_reg L) a)
                       (lget_regN (lp_reg L) b)) 0%N)
      (N.ltb (lget_regN (lp_reg L) a)
             (lget_regN (lp_reg L) b)).
Proof. reflexivity. Qed.

Lemma lp_exec_add_k :
  forall L d a b,
    lp_k (lp_exec L (pADD d a b)) =
    pack_k
      (N.eqb (mod32N (N.add (lget_regN (lp_reg L) a)
                            (lget_regN (lp_reg L) b))) 0%N)
      (N.leb two32 (N.add (lget_regN (lp_reg L) a)
                          (lget_regN (lp_reg L) b))).
Proof. reflexivity. Qed.

Lemma lp_exec_jmp_k :
  forall L p t, lp_k (lp_exec L (pJMP p t)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_exec_st_regN :
  forall L d a imm i,
    lget_regN (lp_reg (lp_exec L (pST d a imm))) i =
    lget_regN (lp_reg L) i.
Proof. intros. rewrite lp_exec_st_reg. reflexivity. Qed.

Lemma lp_exec_sub_regN_eq :
  forall L d a b, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_exec L (pSUB d a b))) d =
    sub32N (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b).
Proof.
  intros L d a b Hlen.
  change (lget_regN (lset_word (lp_reg L) d
    (sub32N (lget_regN (lp_reg L) a)
            (lget_regN (lp_reg L) b))) d =
    sub32N (lget_regN (lp_reg L) a)
           (lget_regN (lp_reg L) b)).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma lp_exec_sub_regN_neq :
  forall L d a b i, i <> d ->
    lget_regN (lp_reg (lp_exec L (pSUB d a b))) i =
    lget_regN (lp_reg L) i.
Proof.
  intros L d a b i Hneq.
  change (lget_regN (lset_word (lp_reg L) d
    (sub32N (lget_regN (lp_reg L) a)
            (lget_regN (lp_reg L) b))) i =
    lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact Hneq.
  reflexivity.
Qed.

Lemma lp_exec_add_regN_eq :
  forall L d a b, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_exec L (pADD d a b))) d =
    mod32N (N.add (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b)).
Proof.
  intros L d a b Hlen.
  change (lget_regN (lset_word (lp_reg L) d
    (mod32N (N.add (lget_regN (lp_reg L) a)
                   (lget_regN (lp_reg L) b)))) d =
    mod32N (N.add (lget_regN (lp_reg L) a)
                  (lget_regN (lp_reg L) b))).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma LPInstrSide_sub_local :
  forall L d a b,
    d < 16 -> d <> 15 -> a < 16 -> b < 16 ->
    N.to_nat (lget_regN (lp_reg L) b) <=
      N.to_nat (lget_regN (lp_reg L) a) ->
    LPInstrSide L (pSUB d a b).
Proof. intros. unfold LPInstrSide. repeat split; assumption. Qed.

Lemma lget_reg_eq_of_regN_eq :
  forall r1 r2 i n,
    lget_regN r1 i = lget_regN r2 i ->
    lget_reg r2 i = n -> lget_reg r1 i = n.
Proof.
  intros r1 r2 i n Hreg Hval. unfold lget_reg in *.
  rewrite Hreg. exact Hval.
Qed.

(** ** Frontier projections at Act6 *)

Lemma Act6_halted :
  forall c K j r7 r9, lp_halted (Act6 c K j r7 r9) = false.
Proof.
  intros. unfold Act6. rewrite lp_exec_jmp_halted.
  unfold Act5. rewrite lp_exec_cmp_halted.
  unfold Act4. rewrite lp_exec_movi_halted.
  unfold Act3. rewrite lp_exec_ld_halted.
  unfold Act2. rewrite lp_exec_st_halted.
  unfold Act1. rewrite lp_exec_ld_halted.
  exact (Sym3_halted c K j r7 r9).
Qed.

Lemma Act6_length :
  forall c K j r7 r9, List.length (lp_reg (Act6 c K j r7 r9)) = 16.
Proof.
  intros. unfold Act6. rewrite lp_exec_reg_length.
  unfold Act5. rewrite lp_exec_reg_length.
  unfold Act4. rewrite lp_exec_reg_length.
  unfold Act3. rewrite lp_exec_reg_length.
  unfold Act2. rewrite lp_exec_reg_length.
  unfold Act1. rewrite lp_exec_reg_length.
  exact (Sym3_length c K j r7 r9).
Qed.

Lemma Act6_mem :
  forall c K j r7 r9,
    lp_mem (Act6 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold Act6. rewrite literal_lp_mem_pJMP.
  unfold Act5. rewrite literal_lp_mem_pCMP.
  unfold Act4. rewrite literal_lp_mem_pMOVI.
  unfold Act3. rewrite literal_lp_mem_pLD.
  exact (Act2_mem c K j r7 r9).
Qed.

Lemma Act6_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Act6 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Act6. rewrite literal_lp_mem_pJMP.
  unfold Act5. rewrite literal_lp_mem_pCMP.
  unfold Act4. rewrite literal_lp_mem_pMOVI.
  unfold Act3. rewrite literal_lp_mem_pLD.
  exact (Act2_decode c K j r7 r9 pc H).
Qed.

Lemma Act6_regN_of_sym3 :
  forall c K j r7 r9 i, i <> 9 -> i <> 10 ->
    lget_regN (lp_reg (Act6 c K j r7 r9)) i =
    lget_regN (lp_reg (Sym3 c K j r7 r9)) i.
Proof.
  intros c K j r7 r9 i H9 H10.
  unfold Act6. rewrite lp_exec_jmp_regN.
  unfold Act5. rewrite lp_exec_cmp_regN.
  unfold Act4. rewrite (lp_exec_movi_regN_neq _ 10 0 i) by exact H10.
  unfold Act3. rewrite (lp_exec_ld_regN_neq _ 9 7 3 i) by exact H9.
  unfold Act2. rewrite lp_exec_st_regN.
  unfold Act1. rewrite (lp_exec_ld_regN_neq _ 9 7 2 i) by exact H9.
  reflexivity.
Qed.

Lemma Act6_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (Act6 c K j r7 r9)) 2 = 166%N.
Proof.
  intros. rewrite (Act6_regN_of_sym3 c K j r7 r9 2) by lia.
  apply (Sym3_regN2 c K j r7 r9).
Qed.

Lemma Act6_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (Act6 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. rewrite (Act6_regN_of_sym3 c K j r7 r9 13) by lia.
  apply (Sym3_regN13 c K j r7 r9).
Qed.

Lemma Act6_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (Act6 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. rewrite (Act6_regN_of_sym3 c K j r7 r9 15) by lia.
  apply (Sym3_regN15 c K j r7 r9).
Qed.

Lemma Act6_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (Act6 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. rewrite (Act6_regN_of_sym3 c K j r7 r9 0) by lia.
  apply (Sym3_regN0 c K j r7 r9).
Qed.

Lemma Act6_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Act6 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7.
Proof.
  intros. rewrite (Act6_regN_of_sym3 c K j r7 r9 7) by lia.
  apply (Sym3_regN7 c K j r7 r9).
Qed.

Lemma Act6_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (Act6 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 H48. unfold lget_reg.
  rewrite (Act6_regN7 c K j r7 r9).
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_48 j H48). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_48. exact H48.
Qed.

Lemma Act6_regN9 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (Act6 c K j r7 r9)) 9 =
    N.of_nat (action_move (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48.
  unfold Act6. rewrite lp_exec_jmp_regN.
  unfold Act5. rewrite lp_exec_cmp_regN.
  unfold Act4. rewrite (lp_exec_movi_regN_neq _ 10 0 9) by lia.
  apply (Act3_regN9 c K j r7 r9 H40 H48).
Qed.

Lemma Act6_regN10 :
  forall c K j r7 r9, lget_regN (lp_reg (Act6 c K j r7 r9)) 10 = 0%N.
Proof.
  intros. unfold Act6. rewrite lp_exec_jmp_regN.
  unfold Act5. rewrite lp_exec_cmp_regN.
  unfold Act4. rewrite (lp_exec_movi_regN_eq (Act3 c K j r7 r9) 10 0)
    by (rewrite Act3_length; lia).
  reflexivity.
Qed.

Lemma Act6_reg2 :
  forall c K j r7 r9, lget_reg (lp_reg (Act6 c K j r7 r9)) 2 = 166.
Proof.
  intros. unfold lget_reg. rewrite (Act6_regN2 c K j r7 r9). reflexivity.
Qed.

Lemma Act6_reg13 :
  forall c K j r7 r9, lget_reg (lp_reg (Act6 c K j r7 r9)) 13 = 1.
Proof.
  intros. unfold lget_reg. rewrite (Act6_regN13 c K j r7 r9). reflexivity.
Qed.

Lemma Act6_reg15 :
  forall c K j r7 r9, lget_reg (lp_reg (Act6 c K j r7 r9)) 15 = 32.
Proof.
  intros. unfold lget_reg. rewrite (Act6_regN15 c K j r7 r9). reflexivity.
Qed.

Lemma Act6_reg0 :
  forall c K j r7 r9, lget_reg (lp_reg (Act6 c K j r7 r9)) 0 = 0.
Proof.
  intros. unfold lget_reg. rewrite (Act6_regN0 c K j r7 r9). reflexivity.
Qed.

Lemma Act6_k_left :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_k (Act6 c K j r7 r9) = 2.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold Act6. rewrite lp_exec_jmp_k.
  apply (Act5_k_left c K j r7 r9 H40 H48 Hmove).
Qed.

Lemma Act6_k_right :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_k (Act6 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold Act6. rewrite lp_exec_jmp_k.
  apply (Act5_k_right c K j r7 r9 H40 H48 Hmove).
Qed.

(** ** Left move branch: SUB at pc 67 *)

Definition ActL1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act6 c K j r7 r9) (pSUB 2 2 13).
Definition ActL2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ActL1 c K j r7 r9) (pJMP pALWAYS 70).

Lemma ActL1_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_pc (ActL1 c K j r7 r9) = 68.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActL1.
  rewrite lp_exec_sub_pc.
  rewrite (Act6_pc_left c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
Qed.

Lemma ActL1_halted :
  forall c K j r7 r9, lp_halted (ActL1 c K j r7 r9) = false.
Proof.
  intros. unfold ActL1. rewrite lp_exec_sub_halted.
  apply (Act6_halted c K j r7 r9).
Qed.

Lemma ActL1_length :
  forall c K j r7 r9, List.length (lp_reg (ActL1 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActL1. rewrite lp_exec_reg_length.
  apply (Act6_length c K j r7 r9).
Qed.

Lemma ActL1_mem :
  forall c K j r7 r9,
    lp_mem (ActL1 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActL1. rewrite lp_exec_sub_mem.
  apply (Act6_mem c K j r7 r9).
Qed.

Lemma ActL1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActL1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActL1. rewrite lp_exec_sub_mem.
  apply (Act6_decode c K j r7 r9 pc H).
Qed.

Lemma ActL1_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL1 c K j r7 r9)) 2 = 165%N.
Proof.
  intros. unfold ActL1.
  rewrite (lp_exec_sub_regN_eq (Act6 c K j r7 r9) 2 2 13)
    by (rewrite Act6_length; lia).
  rewrite (Act6_regN2 c K j r7 r9).
  rewrite (Act6_regN13 c K j r7 r9). reflexivity.
Qed.

Lemma ActL1_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL1 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold ActL1.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 13) by lia.
  apply (Act6_regN13 c K j r7 r9).
Qed.

Lemma ActL1_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL1 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. unfold ActL1.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 15) by lia.
  apply (Act6_regN15 c K j r7 r9).
Qed.

Lemma ActL1_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL1 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. unfold ActL1.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 0) by lia.
  apply (Act6_regN0 c K j r7 r9).
Qed.

Lemma ActL1_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActL1 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Act6 c K j r7 r9)) 7.
Proof.
  intros. unfold ActL1.
  rewrite (lp_exec_sub_regN_neq _ 2 2 13 7) by lia. reflexivity.
Qed.

Lemma ActL1_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActL1 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (Act6 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActL1_regN7 c K j r7 r9).
  - apply (Act6_reg7 c K j r7 r9 H).
Qed.

Lemma ActL1_k :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_k (ActL1 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActL1.
  rewrite lp_exec_sub_k.
  rewrite (Act6_regN2 c K j r7 r9).
  rewrite (Act6_regN13 c K j r7 r9).
  reflexivity.
Qed.

Lemma ActL2_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_pc (ActL2 c K j r7 r9) = 70.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActL2.
  rewrite lp_exec_jmp_pc.
  rewrite (ActL1_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActL1_k c K j r7 r9 H40 H48 Hsym Hmove).
  reflexivity.
Qed.

Lemma ActL2_halted :
  forall c K j r7 r9, lp_halted (ActL2 c K j r7 r9) = false.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_halted.
  apply (ActL1_halted c K j r7 r9).
Qed.

Lemma ActL2_length :
  forall c K j r7 r9, List.length (lp_reg (ActL2 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActL2. rewrite lp_exec_reg_length.
  apply (ActL1_length c K j r7 r9).
Qed.

Lemma ActL2_mem :
  forall c K j r7 r9,
    lp_mem (ActL2 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActL2. rewrite literal_lp_mem_pJMP.
  apply (ActL1_mem c K j r7 r9).
Qed.

Lemma ActL2_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActL2 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActL2. rewrite literal_lp_mem_pJMP.
  apply (ActL1_decode c K j r7 r9 pc H).
Qed.

Lemma ActL2_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL2 c K j r7 r9)) 2 = 165%N.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_regN.
  apply (ActL1_regN2 c K j r7 r9).
Qed.

Lemma ActL2_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL2 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_regN.
  apply (ActL1_regN13 c K j r7 r9).
Qed.

Lemma ActL2_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL2 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_regN.
  apply (ActL1_regN15 c K j r7 r9).
Qed.

Lemma ActL2_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActL2 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_regN.
  apply (ActL1_regN0 c K j r7 r9).
Qed.

Lemma ActL2_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActL2 c K j r7 r9)) 7 =
    lget_regN (lp_reg (ActL1 c K j r7 r9)) 7.
Proof.
  intros. unfold ActL2. rewrite lp_exec_jmp_regN. reflexivity.
Qed.

Lemma ActL2_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActL2 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (ActL1 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActL2_regN7 c K j r7 r9).
  - apply (ActL1_reg7 c K j r7 r9 H).
Qed.

Lemma ActL2_k :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_k (ActL2 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActL2. rewrite lp_exec_jmp_k.
  apply (ActL1_k c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL1_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_step (Act6 c K j r7 r9) = ActL1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActL1.
  rewrite (Act6_pc_left c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (Act6_decode c K j r7 r9 67) by lia.
  reflexivity.
Qed.

Lemma ActL2_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_step (ActL1 c K j r7 r9) = ActL2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActL2.
  rewrite (ActL1_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActL1_decode c K j r7 r9 68) by lia.
  reflexivity.
Qed.

Lemma ActL1_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run 1 (Act6 c K j r7 r9) = ActL1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (Act6 c K j r7 r9)
    (Act6_halted c K j r7 r9)).
  change (lp_step (Act6 c K j r7 r9) = ActL1 c K j r7 r9).
  apply (ActL1_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL2_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run 1 (ActL1 c K j r7 r9) = ActL2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (ActL1 c K j r7 r9)
    (ActL1_halted c K j r7 r9)).
  change (lp_step (ActL1 c K j r7 r9) = ActL2 c K j r7 r9).
  apply (ActL2_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL1_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run_safe 1 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (Act6_halted c K j r7 r9).
  - rewrite (Act6_pc_left c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (Act6_decode c K j r7 r9 67) by lia. reflexivity.
  - rewrite (Act6_pc_left c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_sub_local; [lia|lia|lia|lia|].
    rewrite (Act6_regN13 c K j r7 r9).
    rewrite (Act6_regN2 c K j r7 r9).
    change (N.to_nat 1%N <= N.to_nat 166%N). lia.
Qed.

Lemma ActL2_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run_safe 1 (ActL1 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (ActL1_halted c K j r7 r9).
  - rewrite (ActL1_pc c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (ActL1_decode c K j r7 r9 68) by lia. reflexivity.
  - rewrite (ActL1_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (ActL1_k c K j r7 r9 H40 H48 Hsym Hmove). lia.
Qed.

Lemma ActL_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run 2 (Act6 c K j r7 r9) = ActL2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (1 + 1) (Act6 c K j r7 r9) = ActL2 c K j r7 r9).
  rewrite (lp_run_add 1 1 (Act6 c K j r7 r9)).
  2: { rewrite (ActL1_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActL1_halted c K j r7 r9). }
  rewrite (ActL1_run c K j r7 r9 H40 H48 Hsym Hmove).
  apply (ActL2_run c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run_safe 2 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (1 + 1) (Act6 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 1).
  - apply (ActL1_safe c K j r7 r9 H40 H48 Hsym Hmove).
  - rewrite (ActL1_run c K j r7 r9 H40 H48 Hsym Hmove).
    apply (ActL2_safe c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Print Assumptions ActL_run.
Print Assumptions ActL_safe.

Lemma lp_exec_movi_k :
  forall L d imm, lp_k (lp_exec L (pMOVI d imm)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_exec_ld_k :
  forall L d a imm, lp_k (lp_exec L (pLD d a imm)) = lp_k L.
Proof. reflexivity. Qed.

Lemma lp_exec_st_k :
  forall L d a imm, lp_k (lp_exec L (pST d a imm)) = lp_k L.
Proof. reflexivity. Qed.

(** ** Right move branch: MOVI, CMP, JMP at pc 69, ADD *)

Definition ActR1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Act6 c K j r7 r9) (pMOVI 10 2).
Definition ActR2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ActR1 c K j r7 r9) (pCMP 9 10).
Definition ActR3 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ActR2 c K j r7 r9) (pJMP pEQ 69).
Definition ActR4 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ActR3 c K j r7 r9) (pADD 2 2 13).

Lemma ActR1_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (ActR1 c K j r7 r9) = 64.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActR1.
  rewrite lp_exec_movi_pc.
  rewrite (Act6_pc_right c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
Qed.

Lemma ActR1_halted :
  forall c K j r7 r9, lp_halted (ActR1 c K j r7 r9) = false.
Proof.
  intros. unfold ActR1. rewrite lp_exec_movi_halted.
  apply (Act6_halted c K j r7 r9).
Qed.

Lemma ActR1_length :
  forall c K j r7 r9, List.length (lp_reg (ActR1 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActR1. rewrite lp_exec_reg_length.
  apply (Act6_length c K j r7 r9).
Qed.

Lemma ActR1_mem :
  forall c K j r7 r9,
    lp_mem (ActR1 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActR1. rewrite literal_lp_mem_pMOVI.
  apply (Act6_mem c K j r7 r9).
Qed.

Lemma ActR1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActR1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActR1. rewrite literal_lp_mem_pMOVI.
  apply (Act6_decode c K j r7 r9 pc H).
Qed.

Lemma ActR1_regN_of_act6 :
  forall c K j r7 r9 i, i <> 10 ->
    lget_regN (lp_reg (ActR1 c K j r7 r9)) i =
    lget_regN (lp_reg (Act6 c K j r7 r9)) i.
Proof.
  intros c K j r7 r9 i H10. unfold ActR1.
  rewrite (lp_exec_movi_regN_neq _ 10 2 i) by exact H10.
  reflexivity.
Qed.

Lemma ActR1_regN10 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR1 c K j r7 r9)) 10 = 2%N.
Proof.
  intros. unfold ActR1.
  rewrite (lp_exec_movi_regN_eq (Act6 c K j r7 r9) 10 2)
    by (rewrite Act6_length; lia).
  reflexivity.
Qed.

Lemma ActR1_regN9 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (ActR1 c K j r7 r9)) 9 =
    N.of_nat (action_move (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48. unfold ActR1.
  rewrite (lp_exec_movi_regN_neq _ 10 2 9) by lia.
  apply (Act6_regN9 c K j r7 r9 H40 H48).
Qed.

Lemma ActR1_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR1 c K j r7 r9)) 2 = 166%N.
Proof.
  intros. rewrite (ActR1_regN_of_act6 c K j r7 r9 2) by lia.
  apply (Act6_regN2 c K j r7 r9).
Qed.

Lemma ActR1_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR1 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. rewrite (ActR1_regN_of_act6 c K j r7 r9 13) by lia.
  apply (Act6_regN13 c K j r7 r9).
Qed.

Lemma ActR1_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR1 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. rewrite (ActR1_regN_of_act6 c K j r7 r9 15) by lia.
  apply (Act6_regN15 c K j r7 r9).
Qed.

Lemma ActR1_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR1 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. rewrite (ActR1_regN_of_act6 c K j r7 r9 0) by lia.
  apply (Act6_regN0 c K j r7 r9).
Qed.

Lemma ActR1_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActR1 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Act6 c K j r7 r9)) 7.
Proof. intros. apply (ActR1_regN_of_act6 c K j r7 r9 7). lia. Qed.

Lemma ActR1_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActR1 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (Act6 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActR1_regN7 c K j r7 r9).
  - apply (Act6_reg7 c K j r7 r9 H).
Qed.

Lemma ActR1_k :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_k (ActR1 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActR1.
  rewrite lp_exec_movi_k.
  apply (Act6_k_right c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR2_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (ActR2 c K j r7 r9) = 65.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActR2.
  rewrite lp_exec_cmp_pc.
  rewrite (ActR1_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
Qed.

Lemma ActR2_halted :
  forall c K j r7 r9, lp_halted (ActR2 c K j r7 r9) = false.
Proof.
  intros. unfold ActR2. rewrite lp_exec_cmp_halted.
  apply (ActR1_halted c K j r7 r9).
Qed.

Lemma ActR2_length :
  forall c K j r7 r9, List.length (lp_reg (ActR2 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActR2. rewrite lp_exec_reg_length.
  apply (ActR1_length c K j r7 r9).
Qed.

Lemma ActR2_mem :
  forall c K j r7 r9,
    lp_mem (ActR2 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActR2. rewrite literal_lp_mem_pCMP.
  apply (ActR1_mem c K j r7 r9).
Qed.

Lemma ActR2_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActR2 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActR2. rewrite literal_lp_mem_pCMP.
  apply (ActR1_decode c K j r7 r9 pc H).
Qed.

Lemma ActR2_regN :
  forall c K j r7 r9 i,
    lget_regN (lp_reg (ActR2 c K j r7 r9)) i =
    lget_regN (lp_reg (ActR1 c K j r7 r9)) i.
Proof.
  intros. unfold ActR2. rewrite lp_exec_cmp_regN. reflexivity.
Qed.

Lemma ActR2_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR2 c K j r7 r9)) 2 = 166%N.
Proof.
  intros. rewrite (ActR2_regN c K j r7 r9 2).
  apply (ActR1_regN2 c K j r7 r9).
Qed.

Lemma ActR2_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR2 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. rewrite (ActR2_regN c K j r7 r9 13).
  apply (ActR1_regN13 c K j r7 r9).
Qed.

Lemma ActR2_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR2 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. rewrite (ActR2_regN c K j r7 r9 15).
  apply (ActR1_regN15 c K j r7 r9).
Qed.

Lemma ActR2_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR2 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. rewrite (ActR2_regN c K j r7 r9 0).
  apply (ActR1_regN0 c K j r7 r9).
Qed.

Lemma ActR2_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActR2 c K j r7 r9)) 7 =
    lget_regN (lp_reg (ActR1 c K j r7 r9)) 7.
Proof. intros. apply (ActR2_regN c K j r7 r9 7). Qed.

Lemma ActR2_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActR2 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (ActR1 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActR2_regN7 c K j r7 r9).
  - apply (ActR1_reg7 c K j r7 r9 H).
Qed.

Lemma ActR2_k :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    action_move (j - 40) = 2 ->
    lp_k (ActR2 c K j r7 r9) = 2.
Proof.
  intros c K j r7 r9 H40 H48 Hmove. unfold ActR2.
  rewrite lp_exec_cmp_k.
  rewrite (ActR1_regN9 c K j r7 r9 H40 H48).
  rewrite (ActR1_regN10 c K j r7 r9).
  rewrite Hmove.
  reflexivity.
Qed.

Lemma ActR3_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (ActR3 c K j r7 r9) = 69.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActR3.
  rewrite lp_exec_jmp_pc.
  rewrite (ActR2_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActR2_k c K j r7 r9 H40 H48 Hmove).
  reflexivity.
Qed.

Lemma ActR3_halted :
  forall c K j r7 r9, lp_halted (ActR3 c K j r7 r9) = false.
Proof.
  intros. unfold ActR3. rewrite lp_exec_jmp_halted.
  apply (ActR2_halted c K j r7 r9).
Qed.

Lemma ActR3_length :
  forall c K j r7 r9, List.length (lp_reg (ActR3 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActR3. rewrite lp_exec_reg_length.
  apply (ActR2_length c K j r7 r9).
Qed.

Lemma ActR3_mem :
  forall c K j r7 r9,
    lp_mem (ActR3 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActR3. rewrite literal_lp_mem_pJMP.
  apply (ActR2_mem c K j r7 r9).
Qed.

Lemma ActR3_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActR3 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActR3. rewrite literal_lp_mem_pJMP.
  apply (ActR2_decode c K j r7 r9 pc H).
Qed.

Lemma ActR3_regN :
  forall c K j r7 r9 i,
    lget_regN (lp_reg (ActR3 c K j r7 r9)) i =
    lget_regN (lp_reg (ActR2 c K j r7 r9)) i.
Proof.
  intros. unfold ActR3. rewrite lp_exec_jmp_regN. reflexivity.
Qed.

Lemma ActR3_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR3 c K j r7 r9)) 2 = 166%N.
Proof.
  intros. rewrite (ActR3_regN c K j r7 r9 2).
  apply (ActR2_regN2 c K j r7 r9).
Qed.

Lemma ActR3_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR3 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. rewrite (ActR3_regN c K j r7 r9 13).
  apply (ActR2_regN13 c K j r7 r9).
Qed.

Lemma ActR3_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR3 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. rewrite (ActR3_regN c K j r7 r9 15).
  apply (ActR2_regN15 c K j r7 r9).
Qed.

Lemma ActR3_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR3 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. rewrite (ActR3_regN c K j r7 r9 0).
  apply (ActR2_regN0 c K j r7 r9).
Qed.

Lemma ActR3_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActR3 c K j r7 r9)) 7 =
    lget_regN (lp_reg (ActR2 c K j r7 r9)) 7.
Proof. intros. apply (ActR3_regN c K j r7 r9 7). Qed.

Lemma ActR3_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActR3 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (ActR2 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActR3_regN7 c K j r7 r9).
  - apply (ActR2_reg7 c K j r7 r9 H).
Qed.

Lemma ActR4_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (ActR4 c K j r7 r9) = 70.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold ActR4.
  rewrite lp_exec_add_pc.
  rewrite (ActR3_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
Qed.

Lemma ActR4_halted :
  forall c K j r7 r9, lp_halted (ActR4 c K j r7 r9) = false.
Proof.
  intros. unfold ActR4. rewrite lp_exec_add_halted.
  apply (ActR3_halted c K j r7 r9).
Qed.

Lemma ActR4_length :
  forall c K j r7 r9, List.length (lp_reg (ActR4 c K j r7 r9)) = 16.
Proof.
  intros. unfold ActR4. rewrite lp_exec_reg_length.
  apply (ActR3_length c K j r7 r9).
Qed.

Lemma ActR4_mem :
  forall c K j r7 r9,
    lp_mem (ActR4 c K j r7 r9) =
    mem_set (lp_mem (S30 c K)) 4262
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros. unfold ActR4. rewrite lp_exec_add_mem.
  apply (ActR3_mem c K j r7 r9).
Qed.

Lemma ActR4_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ActR4 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ActR4. rewrite lp_exec_add_mem.
  apply (ActR3_decode c K j r7 r9 pc H).
Qed.

Lemma ActR4_regN2 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR4 c K j r7 r9)) 2 = 167%N.
Proof.
  intros. unfold ActR4.
  rewrite (lp_exec_add_regN_eq (ActR3 c K j r7 r9) 2 2 13)
    by (rewrite ActR3_length; lia).
  rewrite (ActR3_regN2 c K j r7 r9).
  rewrite (ActR3_regN13 c K j r7 r9). reflexivity.
Qed.

Lemma ActR4_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR4 c K j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold ActR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 13) by lia.
  apply (ActR3_regN13 c K j r7 r9).
Qed.

Lemma ActR4_regN15 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR4 c K j r7 r9)) 15 = 32%N.
Proof.
  intros. unfold ActR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 15) by lia.
  apply (ActR3_regN15 c K j r7 r9).
Qed.

Lemma ActR4_regN0 :
  forall c K j r7 r9, lget_regN (lp_reg (ActR4 c K j r7 r9)) 0 = 0%N.
Proof.
  intros. unfold ActR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 0) by lia.
  apply (ActR3_regN0 c K j r7 r9).
Qed.

Lemma ActR4_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (ActR4 c K j r7 r9)) 7 =
    lget_regN (lp_reg (ActR3 c K j r7 r9)) 7.
Proof.
  intros. unfold ActR4.
  rewrite (lp_exec_add_regN_neq _ 2 2 13 7) by lia. reflexivity.
Qed.

Lemma ActR4_reg7 :
  forall c K j r7 r9, j < 48 ->
    lget_reg (lp_reg (ActR4 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (ActR3 c K j r7 r9)) (n := j * 8 + 104).
  - apply (ActR4_regN7 c K j r7 r9).
  - apply (ActR3_reg7 c K j r7 r9 H).
Qed.

Lemma ActR1_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_step (Act6 c K j r7 r9) = ActR1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActR1.
  rewrite (Act6_pc_right c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (Act6_decode c K j r7 r9 63) by lia.
  reflexivity.
Qed.

Lemma ActR2_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_step (ActR1 c K j r7 r9) = ActR2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActR2.
  rewrite (ActR1_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActR1_decode c K j r7 r9 64) by lia.
  reflexivity.
Qed.

Lemma ActR3_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_step (ActR2 c K j r7 r9) = ActR3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActR3.
  rewrite (ActR2_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActR2_decode c K j r7 r9 65) by lia.
  reflexivity.
Qed.

Lemma ActR4_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_step (ActR3 c K j r7 r9) = ActR4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove. unfold lp_step, ActR4.
  rewrite (ActR3_pc c K j r7 r9 H40 H48 Hsym Hmove).
  rewrite (ActR3_decode c K j r7 r9 69) by lia.
  reflexivity.
Qed.

Lemma ActR1_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 1 (Act6 c K j r7 r9) = ActR1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (Act6 c K j r7 r9)
    (Act6_halted c K j r7 r9)).
  change (lp_step (Act6 c K j r7 r9) = ActR1 c K j r7 r9).
  apply (ActR1_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR2_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 1 (ActR1 c K j r7 r9) = ActR2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (ActR1 c K j r7 r9)
    (ActR1_halted c K j r7 r9)).
  change (lp_step (ActR1 c K j r7 r9) = ActR2 c K j r7 r9).
  apply (ActR2_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR3_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 1 (ActR2 c K j r7 r9) = ActR3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (ActR2 c K j r7 r9)
    (ActR2_halted c K j r7 r9)).
  change (lp_step (ActR2 c K j r7 r9) = ActR3 c K j r7 r9).
  apply (ActR3_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR4_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 1 (ActR3 c K j r7 r9) = ActR4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  rewrite (lp_run_succ 0 (ActR3 c K j r7 r9)
    (ActR3_halted c K j r7 r9)).
  change (lp_step (ActR3 c K j r7 r9) = ActR4 c K j r7 r9).
  apply (ActR4_step c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR1_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 1 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (Act6_halted c K j r7 r9).
  - rewrite (Act6_pc_right c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (Act6_decode c K j r7 r9 63) by lia. reflexivity.
  - rewrite (Act6_pc_right c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|apply scan_lt_512_lt_two32; lia].
Qed.

Lemma ActR2_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 1 (ActR1 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (ActR1_halted c K j r7 r9).
  - rewrite (ActR1_pc c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (ActR1_decode c K j r7 r9 64) by lia. reflexivity.
  - rewrite (ActR1_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ActR3_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 1 (ActR2 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (ActR2_halted c K j r7 r9).
  - rewrite (ActR2_pc c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (ActR2_decode c K j r7 r9 65) by lia. reflexivity.
  - rewrite (ActR2_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (ActR2_k c K j r7 r9 H40 H48 Hmove). lia.
Qed.

Lemma ActR4_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 1 (ActR3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  eapply lp_run_safe_one_step.
  - apply (ActR3_halted c K j r7 r9).
  - rewrite (ActR3_pc c K j r7 r9 H40 H48 Hsym Hmove).
    rewrite (ActR3_decode c K j r7 r9 69) by lia. reflexivity.
  - rewrite (ActR3_pc c K j r7 r9 H40 H48 Hsym Hmove). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ActR3_regN2 c K j r7 r9).
    rewrite (ActR3_regN13 c K j r7 r9).
    change (N.to_nat 166%N + N.to_nat 1%N < 2 ^ 32).
    apply scan_lt_512_lt_two32. lia.
Qed.

Lemma ActR_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 4 (Act6 c K j r7 r9) = ActR4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (1 + 3) (Act6 c K j r7 r9) = ActR4 c K j r7 r9).
  rewrite (lp_run_add 1 3 (Act6 c K j r7 r9)).
  2: { rewrite (ActR1_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActR1_halted c K j r7 r9). }
  rewrite (ActR1_run c K j r7 r9 H40 H48 Hsym Hmove).
  change (lp_run (1 + 2) (ActR1 c K j r7 r9) = ActR4 c K j r7 r9).
  rewrite (lp_run_add 1 2 (ActR1 c K j r7 r9)).
  2: { rewrite (ActR2_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActR2_halted c K j r7 r9). }
  rewrite (ActR2_run c K j r7 r9 H40 H48 Hsym Hmove).
  change (lp_run (1 + 1) (ActR2 c K j r7 r9) = ActR4 c K j r7 r9).
  rewrite (lp_run_add 1 1 (ActR2 c K j r7 r9)).
  2: { rewrite (ActR3_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActR3_halted c K j r7 r9). }
  rewrite (ActR3_run c K j r7 r9 H40 H48 Hsym Hmove).
  apply (ActR4_run c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 4 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (1 + 3) (Act6 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 3).
  - apply (ActR1_safe c K j r7 r9 H40 H48 Hsym Hmove).
  - rewrite (ActR1_run c K j r7 r9 H40 H48 Hsym Hmove).
    change (lp_run_safe (1 + 2) (ActR1 c K j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 2).
    + apply (ActR2_safe c K j r7 r9 H40 H48 Hsym Hmove).
    + rewrite (ActR2_run c K j r7 r9 H40 H48 Hsym Hmove).
      change (lp_run_safe (1 + 1) (ActR2 c K j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 1).
      * apply (ActR3_safe c K j r7 r9 H40 H48 Hsym Hmove).
      * rewrite (ActR3_run c K j r7 r9 H40 H48 Hsym Hmove).
        apply (ActR4_safe c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Print Assumptions ActR_run.
Print Assumptions ActR_safe.

Lemma lp_exec_ret_mem :
  forall L, lp_mem (lp_exec L pRET) = lp_mem L.
Proof. reflexivity. Qed.

Lemma lp_exec_ret_halted :
  forall L, lp_halted (lp_exec L pRET) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_ret_regN :
  forall L i, lget_regN (lp_reg (lp_exec L pRET)) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Definition WB1 (X : LPState) : LPState := lp_exec X (pST 2 0 101).
Definition WB2 (X : LPState) : LPState := lp_exec (WB1 X) (pLD 9 7 4).
Definition WB3 (X : LPState) : LPState := lp_exec (WB2 X) (pST 9 0 100).
Definition WB4 (X : LPState) : LPState := lp_exec (WB3 X) (pLD 9 7 5).
Definition WB5 (X : LPState) : LPState := lp_exec (WB4 X) (pCMP 9 0).
Definition WB6 (X : LPState) : LPState := lp_exec (WB5 X) (pJMP pEQ 78).
Definition WB7 (X : LPState) : LPState := lp_exec (WB6 X) pRET.

Section Writeback.

Variables (c : AddressConfig) (K j head n : nat) (X : LPState) (v : N).

Hypothesis Hpc : lp_pc X = 70.
Hypothesis Hhalt : lp_halted X = false.
Hypothesis Hlen : List.length (lp_reg X) = 16.
Hypothesis Hwf : MemP_wf (lp_mem X).
Hypothesis Hr0 : lget_reg (lp_reg X) 0 = 0.
Hypothesis Hr0N : lget_regN (lp_reg X) 0 = 0%N.
Hypothesis Hr2 : lget_reg (lp_reg X) 2 = head.
Hypothesis Hr2N : lget_regN (lp_reg X) 2 = N.of_nat head.
Hypothesis Hr7 : lget_reg (lp_reg X) 7 = j * 8 + 104.
Hypothesis Hr15 : lget_reg (lp_reg X) 15 = 32.
Hypothesis Hmem : lp_mem X = mem_set (lp_mem (S30 c K)) 4262 v.
Hypothesis Hf4 :
  word_payload (mem_get (lp_mem X) (fixture_table_base + 8*j+4)) =
  N.of_nat n.
Hypothesis Hf5 :
  word_payload (mem_get (lp_mem X) (fixture_table_base + 8*j+5)) = 0%N.

Lemma WB_X_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem X) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. rewrite Hmem.
  rewrite (mem_get_mem_set_neq_all (lp_mem (S30 c K)) 4262 v pc
    (MemP_wf_S30 c K) ltac:(lia) ltac:(lia)).
  apply (S30_decode c K pc H).
Qed.

(** WB1: ST 2 0 101 *)

Lemma WB1_pc : lp_pc (WB1 X) = 71.
Proof.
  unfold WB1. rewrite lp_exec_st_pc. rewrite Hpc. reflexivity.
Qed.

Lemma WB1_halted : lp_halted (WB1 X) = false.
Proof.
  unfold WB1. rewrite lp_exec_st_halted. exact Hhalt.
Qed.

Lemma WB1_length : List.length (lp_reg (WB1 X)) = 16.
Proof.
  unfold WB1. rewrite lp_exec_reg_length. exact Hlen.
Qed.

Lemma WB1_mem :
  lp_mem (WB1 X) = mem_set (lp_mem X) 101
    (nan_mkwordN (N.of_nat head) 10).
Proof.
  unfold WB1. rewrite literal_lp_mem_pST.
  rewrite Hr0, Hr2N. reflexivity.
Qed.

Lemma WB1_wf : MemP_wf (lp_mem (WB1 X)).
Proof.
  rewrite WB1_mem. apply MemP_wf_mem_set. exact Hwf.
Qed.

Lemma WB1_regN :
  forall i, lget_regN (lp_reg (WB1 X)) i = lget_regN (lp_reg X) i.
Proof. intros. unfold WB1. apply lp_exec_st_regN. Qed.

Lemma WB1_r0 : lget_reg (lp_reg (WB1 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg X) (n := 0).
  - rewrite WB1_regN. reflexivity.
  - exact Hr0.
Qed.

Lemma WB1_r2 : lget_reg (lp_reg (WB1 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg X) (n := head).
  - rewrite WB1_regN. reflexivity.
  - exact Hr2.
Qed.

Lemma WB1_r7 : lget_reg (lp_reg (WB1 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg X) (n := j * 8 + 104).
  - rewrite WB1_regN. reflexivity.
  - exact Hr7.
Qed.

Lemma WB1_r15 : lget_reg (lp_reg (WB1 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg X) (n := 32).
  - rewrite WB1_regN. reflexivity.
  - exact Hr15.
Qed.

Lemma WB1_f4 :
  word_payload (mem_get (lp_mem (WB1 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof.
  rewrite WB1_mem.
  rewrite (mem_get_mem_set_neq_all (lp_mem X) 101
    (nan_mkwordN (N.of_nat head) 10)
    (fixture_table_base + 8*j+4) Hwf ltac:(lia)
    ltac:(unfold fixture_table_base; lia)).
  exact Hf4.
Qed.

Lemma WB1_f5 :
  word_payload (mem_get (lp_mem (WB1 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof.
  rewrite WB1_mem.
  rewrite (mem_get_mem_set_neq_all (lp_mem X) 101
    (nan_mkwordN (N.of_nat head) 10)
    (fixture_table_base + 8*j+5) Hwf ltac:(lia)
    ltac:(unfold fixture_table_base; lia)).
  exact Hf5.
Qed.

Lemma WB1_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB1 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB1.
  rewrite (lp_exec_st_code X 2 0 101 pc Hwf H
    ltac:(rewrite Hr0; lia) ltac:(rewrite Hr0; lia)).
  apply (WB_X_decode pc H).
Qed.

(** WB2: LD 9 7 4 *)

Lemma WB2_pc : lp_pc (WB2 X) = 72.
Proof.
  unfold WB2. rewrite lp_exec_ld_pc. rewrite WB1_pc. reflexivity.
Qed.

Lemma WB2_halted : lp_halted (WB2 X) = false.
Proof.
  unfold WB2. rewrite lp_exec_ld_halted. exact WB1_halted.
Qed.

Lemma WB2_length : List.length (lp_reg (WB2 X)) = 16.
Proof.
  unfold WB2. rewrite lp_exec_reg_length. exact WB1_length.
Qed.

Lemma WB2_mem : lp_mem (WB2 X) = lp_mem (WB1 X).
Proof. unfold WB2. apply literal_lp_mem_pLD. Qed.

Lemma WB2_wf : MemP_wf (lp_mem (WB2 X)).
Proof. rewrite WB2_mem. exact WB1_wf. Qed.

Lemma WB2_regN_neq :
  forall i, i <> 9 ->
    lget_regN (lp_reg (WB2 X)) i = lget_regN (lp_reg (WB1 X)) i.
Proof.
  intros i Hi. unfold WB2.
  rewrite (lp_exec_ld_regN_neq _ 9 7 4 i) by exact Hi.
  reflexivity.
Qed.

Lemma WB2_regN9 : lget_regN (lp_reg (WB2 X)) 9 = N.of_nat n.
Proof.
  unfold WB2.
  rewrite (lp_exec_ld_regN_eq (WB1 X) 9 7 4)
    by (rewrite WB1_length; lia).
  rewrite WB1_r7.
  replace (j * 8 + 104 + 4)
    with (fixture_table_base + 8*j+4) by (unfold fixture_table_base; lia).
  rewrite WB1_f4. reflexivity.
Qed.

Lemma WB2_r0 : lget_reg (lp_reg (WB2 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB1 X)) (n := 0).
  - apply (WB2_regN_neq 0). lia.
  - exact WB1_r0.
Qed.

Lemma WB2_r2 : lget_reg (lp_reg (WB2 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB1 X)) (n := head).
  - apply (WB2_regN_neq 2). lia.
  - exact WB1_r2.
Qed.

Lemma WB2_r7 : lget_reg (lp_reg (WB2 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB1 X)) (n := j * 8 + 104).
  - apply (WB2_regN_neq 7). lia.
  - exact WB1_r7.
Qed.

Lemma WB2_r15 : lget_reg (lp_reg (WB2 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB1 X)) (n := 32).
  - apply (WB2_regN_neq 15). lia.
  - exact WB1_r15.
Qed.

Lemma WB2_f4 :
  word_payload (mem_get (lp_mem (WB2 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof. rewrite WB2_mem. exact WB1_f4. Qed.

Lemma WB2_f5 :
  word_payload (mem_get (lp_mem (WB2 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof. rewrite WB2_mem. exact WB1_f5. Qed.

Lemma WB2_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB2 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB2. rewrite literal_lp_mem_pLD.
  apply (WB1_decode pc H).
Qed.

(** WB3: ST 9 0 100 *)

Lemma WB3_pc : lp_pc (WB3 X) = 73.
Proof.
  unfold WB3. rewrite lp_exec_st_pc. rewrite WB2_pc. reflexivity.
Qed.

Lemma WB3_halted : lp_halted (WB3 X) = false.
Proof.
  unfold WB3. rewrite lp_exec_st_halted. exact WB2_halted.
Qed.

Lemma WB3_length : List.length (lp_reg (WB3 X)) = 16.
Proof.
  unfold WB3. rewrite lp_exec_reg_length. exact WB2_length.
Qed.

Lemma WB3_mem :
  lp_mem (WB3 X) =
  mem_set (lp_mem (WB2 X)) 100 (nan_mkwordN (N.of_nat n) 10).
Proof.
  unfold WB3. rewrite literal_lp_mem_pST.
  rewrite WB2_r0, WB2_regN9. reflexivity.
Qed.

Lemma WB3_wf : MemP_wf (lp_mem (WB3 X)).
Proof.
  rewrite WB3_mem. apply MemP_wf_mem_set. exact WB2_wf.
Qed.

Lemma WB3_regN :
  forall i, lget_regN (lp_reg (WB3 X)) i = lget_regN (lp_reg (WB2 X)) i.
Proof. intros. unfold WB3. apply lp_exec_st_regN. Qed.

Lemma WB3_r0 : lget_reg (lp_reg (WB3 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB2 X)) (n := 0).
  - rewrite WB3_regN. reflexivity.
  - exact WB2_r0.
Qed.

Lemma WB3_r2 : lget_reg (lp_reg (WB3 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB2 X)) (n := head).
  - rewrite WB3_regN. reflexivity.
  - exact WB2_r2.
Qed.

Lemma WB3_r7 : lget_reg (lp_reg (WB3 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB2 X)) (n := j * 8 + 104).
  - rewrite WB3_regN. reflexivity.
  - exact WB2_r7.
Qed.

Lemma WB3_r15 : lget_reg (lp_reg (WB3 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB2 X)) (n := 32).
  - rewrite WB3_regN. reflexivity.
  - exact WB2_r15.
Qed.

Lemma WB3_f4 :
  word_payload (mem_get (lp_mem (WB3 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof.
  rewrite WB3_mem.
  rewrite (mem_get_mem_set_neq_all (lp_mem (WB2 X)) 100
    (nan_mkwordN (N.of_nat n) 10)
    (fixture_table_base + 8*j+4) WB2_wf ltac:(lia)
    ltac:(unfold fixture_table_base; lia)).
  exact WB2_f4.
Qed.

Lemma WB3_f5 :
  word_payload (mem_get (lp_mem (WB3 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof.
  rewrite WB3_mem.
  rewrite (mem_get_mem_set_neq_all (lp_mem (WB2 X)) 100
    (nan_mkwordN (N.of_nat n) 10)
    (fixture_table_base + 8*j+5) WB2_wf ltac:(lia)
    ltac:(unfold fixture_table_base; lia)).
  exact WB2_f5.
Qed.

Lemma WB3_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB3 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB3.
  rewrite (lp_exec_st_code (WB2 X) 9 0 100 pc WB2_wf H
    ltac:(rewrite WB2_r0; lia) ltac:(rewrite WB2_r0; lia)).
  apply (WB2_decode pc H).
Qed.

(** WB4: LD 9 7 5 *)

Lemma WB4_pc : lp_pc (WB4 X) = 74.
Proof.
  unfold WB4. rewrite lp_exec_ld_pc. rewrite WB3_pc. reflexivity.
Qed.

Lemma WB4_halted : lp_halted (WB4 X) = false.
Proof.
  unfold WB4. rewrite lp_exec_ld_halted. exact WB3_halted.
Qed.

Lemma WB4_length : List.length (lp_reg (WB4 X)) = 16.
Proof.
  unfold WB4. rewrite lp_exec_reg_length. exact WB3_length.
Qed.

Lemma WB4_mem : lp_mem (WB4 X) = lp_mem (WB3 X).
Proof. unfold WB4. apply literal_lp_mem_pLD. Qed.

Lemma WB4_wf : MemP_wf (lp_mem (WB4 X)).
Proof. rewrite WB4_mem. exact WB3_wf. Qed.

Lemma WB4_regN_neq :
  forall i, i <> 9 ->
    lget_regN (lp_reg (WB4 X)) i = lget_regN (lp_reg (WB3 X)) i.
Proof.
  intros i Hi. unfold WB4.
  rewrite (lp_exec_ld_regN_neq _ 9 7 5 i) by exact Hi.
  reflexivity.
Qed.

Lemma WB4_regN9 : lget_regN (lp_reg (WB4 X)) 9 = 0%N.
Proof.
  unfold WB4.
  rewrite (lp_exec_ld_regN_eq (WB3 X) 9 7 5)
    by (rewrite WB3_length; lia).
  rewrite WB3_r7.
  replace (j * 8 + 104 + 5)
    with (fixture_table_base + 8*j+5) by (unfold fixture_table_base; lia).
  rewrite WB3_f5. reflexivity.
Qed.

Lemma WB4_regN0 :
  lget_regN (lp_reg (WB4 X)) 0 = 0%N.
Proof.
  rewrite (WB4_regN_neq 0) by lia.
  rewrite WB3_regN.
  rewrite (WB2_regN_neq 0) by lia.
  rewrite WB1_regN. exact Hr0N.
Qed.

Lemma WB4_r0 : lget_reg (lp_reg (WB4 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB3 X)) (n := 0).
  - apply (WB4_regN_neq 0). lia.
  - exact WB3_r0.
Qed.

Lemma WB4_r2 : lget_reg (lp_reg (WB4 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB3 X)) (n := head).
  - apply (WB4_regN_neq 2). lia.
  - exact WB3_r2.
Qed.

Lemma WB4_r7 : lget_reg (lp_reg (WB4 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB3 X)) (n := j * 8 + 104).
  - apply (WB4_regN_neq 7). lia.
  - exact WB3_r7.
Qed.

Lemma WB4_r15 : lget_reg (lp_reg (WB4 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB3 X)) (n := 32).
  - apply (WB4_regN_neq 15). lia.
  - exact WB3_r15.
Qed.

Lemma WB4_f4 :
  word_payload (mem_get (lp_mem (WB4 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof. rewrite WB4_mem. exact WB3_f4. Qed.

Lemma WB4_f5 :
  word_payload (mem_get (lp_mem (WB4 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof. rewrite WB4_mem. exact WB3_f5. Qed.

Lemma WB4_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB4 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB4. rewrite literal_lp_mem_pLD.
  apply (WB3_decode pc H).
Qed.

(** WB5: CMP 9 0 *)

Lemma WB5_pc : lp_pc (WB5 X) = 75.
Proof.
  unfold WB5. rewrite lp_exec_cmp_pc. rewrite WB4_pc. reflexivity.
Qed.

Lemma WB5_halted : lp_halted (WB5 X) = false.
Proof.
  unfold WB5. rewrite lp_exec_cmp_halted. exact WB4_halted.
Qed.

Lemma WB5_length : List.length (lp_reg (WB5 X)) = 16.
Proof.
  unfold WB5. rewrite lp_exec_reg_length. exact WB4_length.
Qed.

Lemma WB5_mem : lp_mem (WB5 X) = lp_mem (WB4 X).
Proof. unfold WB5. apply literal_lp_mem_pCMP. Qed.

Lemma WB5_wf : MemP_wf (lp_mem (WB5 X)).
Proof. rewrite WB5_mem. exact WB4_wf. Qed.

Lemma WB5_regN :
  forall i, lget_regN (lp_reg (WB5 X)) i = lget_regN (lp_reg (WB4 X)) i.
Proof. intros. unfold WB5. apply lp_exec_cmp_regN. Qed.

Lemma WB5_k : lp_k (WB5 X) = 2.
Proof.
  unfold WB5. rewrite lp_exec_cmp_k.
  rewrite WB4_regN9. rewrite WB4_regN0.
  change (pack_k (N.eqb 0%N 0%N) (N.ltb 0%N 0%N) = 2).
  rewrite N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma WB5_r0 : lget_reg (lp_reg (WB5 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB4 X)) (n := 0).
  - rewrite WB5_regN. reflexivity.
  - exact WB4_r0.
Qed.

Lemma WB5_r2 : lget_reg (lp_reg (WB5 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB4 X)) (n := head).
  - rewrite WB5_regN. reflexivity.
  - exact WB4_r2.
Qed.

Lemma WB5_r7 : lget_reg (lp_reg (WB5 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB4 X)) (n := j * 8 + 104).
  - rewrite WB5_regN. reflexivity.
  - exact WB4_r7.
Qed.

Lemma WB5_r15 : lget_reg (lp_reg (WB5 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB4 X)) (n := 32).
  - rewrite WB5_regN. reflexivity.
  - exact WB4_r15.
Qed.

Lemma WB5_f4 :
  word_payload (mem_get (lp_mem (WB5 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof. rewrite WB5_mem. exact WB4_f4. Qed.

Lemma WB5_f5 :
  word_payload (mem_get (lp_mem (WB5 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof. rewrite WB5_mem. exact WB4_f5. Qed.

Lemma WB5_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB5 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB5. rewrite literal_lp_mem_pCMP.
  apply (WB4_decode pc H).
Qed.

(** WB6: JMP pEQ 78 *)

Lemma WB6_pc : lp_pc (WB6 X) = 78.
Proof.
  unfold WB6. rewrite lp_exec_jmp_pc.
  rewrite WB5_pc. rewrite WB5_k. reflexivity.
Qed.

Lemma WB6_halted : lp_halted (WB6 X) = false.
Proof.
  unfold WB6. rewrite lp_exec_jmp_halted. exact WB5_halted.
Qed.

Lemma WB6_length : List.length (lp_reg (WB6 X)) = 16.
Proof.
  unfold WB6. rewrite lp_exec_reg_length. exact WB5_length.
Qed.

Lemma WB6_mem : lp_mem (WB6 X) = lp_mem (WB5 X).
Proof. unfold WB6. apply literal_lp_mem_pJMP. Qed.

Lemma WB6_wf : MemP_wf (lp_mem (WB6 X)).
Proof. rewrite WB6_mem. exact WB5_wf. Qed.

Lemma WB6_regN :
  forall i, lget_regN (lp_reg (WB6 X)) i = lget_regN (lp_reg (WB5 X)) i.
Proof. intros. unfold WB6. apply lp_exec_jmp_regN. Qed.

Lemma WB6_k : lp_k (WB6 X) = 2.
Proof.
  unfold WB6. rewrite lp_exec_jmp_k. exact WB5_k.
Qed.

Lemma WB6_r0 : lget_reg (lp_reg (WB6 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB5 X)) (n := 0).
  - rewrite WB6_regN. reflexivity.
  - exact WB5_r0.
Qed.

Lemma WB6_r2 : lget_reg (lp_reg (WB6 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB5 X)) (n := head).
  - rewrite WB6_regN. reflexivity.
  - exact WB5_r2.
Qed.

Lemma WB6_r7 : lget_reg (lp_reg (WB6 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB5 X)) (n := j * 8 + 104).
  - rewrite WB6_regN. reflexivity.
  - exact WB5_r7.
Qed.

Lemma WB6_r15 : lget_reg (lp_reg (WB6 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB5 X)) (n := 32).
  - rewrite WB6_regN. reflexivity.
  - exact WB5_r15.
Qed.

Lemma WB6_f4 :
  word_payload (mem_get (lp_mem (WB6 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof. rewrite WB6_mem. exact WB5_f4. Qed.

Lemma WB6_f5 :
  word_payload (mem_get (lp_mem (WB6 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof. rewrite WB6_mem. exact WB5_f5. Qed.

Lemma WB6_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB6 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB6. rewrite literal_lp_mem_pJMP.
  apply (WB5_decode pc H).
Qed.

(** WB7: RET *)

Lemma WB7_pc : lp_pc (WB7 X) = 32.
Proof.
  unfold WB7. change (lget_reg (lp_reg (WB6 X)) 15 = 32).
  apply WB6_r15.
Qed.

Lemma WB7_halted : lp_halted (WB7 X) = false.
Proof.
  unfold WB7. rewrite lp_exec_ret_halted. exact WB6_halted.
Qed.

Lemma WB7_length : List.length (lp_reg (WB7 X)) = 16.
Proof.
  unfold WB7. rewrite lp_exec_reg_length. exact WB6_length.
Qed.

Lemma WB7_mem : lp_mem (WB7 X) = lp_mem (WB6 X).
Proof. unfold WB7. apply lp_exec_ret_mem. Qed.

Lemma WB7_regN :
  forall i, lget_regN (lp_reg (WB7 X)) i = lget_regN (lp_reg (WB6 X)) i.
Proof.
  intros. unfold WB7. apply lp_exec_ret_regN.
Qed.

Lemma WB7_r0 : lget_reg (lp_reg (WB7 X)) 0 = 0.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB6 X)) (n := 0).
  - rewrite WB7_regN. reflexivity.
  - exact WB6_r0.
Qed.

Lemma WB7_r2 : lget_reg (lp_reg (WB7 X)) 2 = head.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB6 X)) (n := head).
  - rewrite WB7_regN. reflexivity.
  - exact WB6_r2.
Qed.

Lemma WB7_r7 : lget_reg (lp_reg (WB7 X)) 7 = j * 8 + 104.
Proof.
  eapply lget_reg_eq_of_regN_eq with
    (r2 := lp_reg (WB6 X)) (n := j * 8 + 104).
  - rewrite WB7_regN. reflexivity.
  - exact WB6_r7.
Qed.

Lemma WB7_r15 : lget_reg (lp_reg (WB7 X)) 15 = 32.
Proof.
  eapply lget_reg_eq_of_regN_eq with (r2 := lp_reg (WB6 X)) (n := 32).
  - rewrite WB7_regN. reflexivity.
  - exact WB6_r15.
Qed.

Lemma WB7_f4 :
  word_payload (mem_get (lp_mem (WB7 X))
    (fixture_table_base + 8*j+4)) = N.of_nat n.
Proof. rewrite WB7_mem. exact WB6_f4. Qed.

Lemma WB7_f5 :
  word_payload (mem_get (lp_mem (WB7 X))
    (fixture_table_base + 8*j+5)) = 0%N.
Proof. rewrite WB7_mem. exact WB6_f5. Qed.

Lemma WB7_decode :
  forall pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (WB7 X)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold WB7. rewrite lp_exec_ret_mem.
  apply (WB6_decode pc H).
Qed.

Lemma WB7_final_mem :
  lp_mem (WB7 X) =
  mem_set (mem_set (lp_mem X) 101 (nan_mkwordN (N.of_nat head) 10))
    100 (nan_mkwordN (N.of_nat n) 10).
Proof.
  rewrite WB7_mem, WB6_mem, WB5_mem, WB4_mem, WB3_mem, WB2_mem.
  rewrite WB1_mem. reflexivity.
Qed.

(** Run and safety chain *)

Lemma WB1_step : lp_step X = WB1 X.
Proof.
  unfold lp_step, WB1. rewrite Hpc.
  rewrite (WB_X_decode 70) by lia. reflexivity.
Qed.

Lemma WB2_step : lp_step (WB1 X) = WB2 X.
Proof.
  unfold lp_step, WB2. rewrite WB1_pc.
  rewrite (WB1_decode 71) by lia. reflexivity.
Qed.

Lemma WB3_step : lp_step (WB2 X) = WB3 X.
Proof.
  unfold lp_step, WB3. rewrite WB2_pc.
  rewrite (WB2_decode 72) by lia. reflexivity.
Qed.

Lemma WB4_step : lp_step (WB3 X) = WB4 X.
Proof.
  unfold lp_step, WB4. rewrite WB3_pc.
  rewrite (WB3_decode 73) by lia. reflexivity.
Qed.

Lemma WB5_step : lp_step (WB4 X) = WB5 X.
Proof.
  unfold lp_step, WB5. rewrite WB4_pc.
  rewrite (WB4_decode 74) by lia. reflexivity.
Qed.

Lemma WB6_step : lp_step (WB5 X) = WB6 X.
Proof.
  unfold lp_step, WB6. rewrite WB5_pc.
  rewrite (WB5_decode 75) by lia. reflexivity.
Qed.

Lemma WB7_step : lp_step (WB6 X) = WB7 X.
Proof.
  unfold lp_step, WB7. rewrite WB6_pc.
  rewrite (WB6_decode 78) by lia. reflexivity.
Qed.

Lemma WB1_run : lp_run 1 X = WB1 X.
Proof.
  rewrite (lp_run_succ 0 X Hhalt).
  change (lp_step X = WB1 X). apply WB1_step.
Qed.

Lemma WB2_run : lp_run 1 (WB1 X) = WB2 X.
Proof.
  rewrite (lp_run_succ 0 (WB1 X) WB1_halted).
  change (lp_step (WB1 X) = WB2 X). apply WB2_step.
Qed.

Lemma WB3_run : lp_run 1 (WB2 X) = WB3 X.
Proof.
  rewrite (lp_run_succ 0 (WB2 X) WB2_halted).
  change (lp_step (WB2 X) = WB3 X). apply WB3_step.
Qed.

Lemma WB4_run : lp_run 1 (WB3 X) = WB4 X.
Proof.
  rewrite (lp_run_succ 0 (WB3 X) WB3_halted).
  change (lp_step (WB3 X) = WB4 X). apply WB4_step.
Qed.

Lemma WB5_run : lp_run 1 (WB4 X) = WB5 X.
Proof.
  rewrite (lp_run_succ 0 (WB4 X) WB4_halted).
  change (lp_step (WB4 X) = WB5 X). apply WB5_step.
Qed.

Lemma WB6_run : lp_run 1 (WB5 X) = WB6 X.
Proof.
  rewrite (lp_run_succ 0 (WB5 X) WB5_halted).
  change (lp_step (WB5 X) = WB6 X). apply WB6_step.
Qed.

Lemma WB7_run : lp_run 1 (WB6 X) = WB7 X.
Proof.
  rewrite (lp_run_succ 0 (WB6 X) WB6_halted).
  change (lp_step (WB6 X) = WB7 X). apply WB7_step.
Qed.

Lemma WB1_safe : lp_run_safe 1 X fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact Hhalt.
  - rewrite Hpc. rewrite (WB_X_decode 70) by lia. reflexivity.
  - rewrite Hpc. reflexivity.
  - apply LPInstrSide_st; [lia|lia|rewrite Hr0; lia].
Qed.

Lemma WB2_safe : lp_run_safe 1 (WB1 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB1_halted.
  - rewrite WB1_pc. rewrite (WB1_decode 71) by lia. reflexivity.
  - rewrite WB1_pc. reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma WB3_safe : lp_run_safe 1 (WB2 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB2_halted.
  - rewrite WB2_pc. rewrite (WB2_decode 72) by lia. reflexivity.
  - rewrite WB2_pc. reflexivity.
  - apply LPInstrSide_st; [lia|lia|rewrite WB2_r0; lia].
Qed.

Lemma WB4_safe : lp_run_safe 1 (WB3 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB3_halted.
  - rewrite WB3_pc. rewrite (WB3_decode 73) by lia. reflexivity.
  - rewrite WB3_pc. reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma WB5_safe : lp_run_safe 1 (WB4 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB4_halted.
  - rewrite WB4_pc. rewrite (WB4_decode 74) by lia. reflexivity.
  - rewrite WB4_pc. reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma WB6_safe : lp_run_safe 1 (WB5 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB5_halted.
  - rewrite WB5_pc. rewrite (WB5_decode 75) by lia. reflexivity.
  - rewrite WB5_pc. reflexivity.
  - apply LPInstrSide_jmp. rewrite WB5_k. lia.
Qed.

Lemma WB7_safe : lp_run_safe 1 (WB6 X) fixture_prog_full.
Proof.
  eapply lp_run_safe_one_step.
  - exact WB6_halted.
  - rewrite WB6_pc. rewrite (WB6_decode 78) by lia. reflexivity.
  - rewrite WB6_pc. reflexivity.
  - change True. exact I.
Qed.

Lemma WB_run : lp_run 7 X = WB7 X.
Proof.
  change (lp_run (1 + 6) X = WB7 X).
  rewrite (lp_run_add 1 6 X).
  2: { rewrite WB1_run. exact WB1_halted. }
  rewrite WB1_run.
  change (lp_run (1 + 5) (WB1 X) = WB7 X).
  rewrite (lp_run_add 1 5 (WB1 X)).
  2: { rewrite WB2_run. exact WB2_halted. }
  rewrite WB2_run.
  change (lp_run (1 + 4) (WB2 X) = WB7 X).
  rewrite (lp_run_add 1 4 (WB2 X)).
  2: { rewrite WB3_run. exact WB3_halted. }
  rewrite WB3_run.
  change (lp_run (1 + 3) (WB3 X) = WB7 X).
  rewrite (lp_run_add 1 3 (WB3 X)).
  2: { rewrite WB4_run. exact WB4_halted. }
  rewrite WB4_run.
  change (lp_run (1 + 2) (WB4 X) = WB7 X).
  rewrite (lp_run_add 1 2 (WB4 X)).
  2: { rewrite WB5_run. exact WB5_halted. }
  rewrite WB5_run.
  change (lp_run (1 + 1) (WB5 X) = WB7 X).
  rewrite (lp_run_add 1 1 (WB5 X)).
  2: { rewrite WB6_run. exact WB6_halted. }
  rewrite WB6_run.
  apply WB7_run.
Qed.

Lemma WB_safe : lp_run_safe 7 X fixture_prog_full.
Proof.
  change (lp_run_safe (1 + 6) X fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 6).
  - exact WB1_safe.
  - rewrite WB1_run.
    change (lp_run_safe (1 + 5) (WB1 X) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 5).
    + exact WB2_safe.
    + rewrite WB2_run.
      change (lp_run_safe (1 + 4) (WB2 X) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 4).
      * exact WB3_safe.
      * rewrite WB3_run.
        change (lp_run_safe (1 + 3) (WB3 X) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 3).
        -- exact WB4_safe.
        -- rewrite WB4_run.
           change (lp_run_safe (1 + 2) (WB4 X) fixture_prog_full).
           eapply lp_run_safe_append with (a := 1) (b := 2).
           ++ exact WB5_safe.
           ++ rewrite WB5_run.
              change (lp_run_safe (1 + 1) (WB5 X) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 1).
              ** exact WB6_safe.
              ** rewrite WB6_run. exact WB7_safe.
Qed.

End Writeback.

Print Assumptions WB_run.
Print Assumptions WB_safe.

(** ** Packaged writeback invariant *)

Record ActHeadInv (c : AddressConfig) (K j head n : nat) (X : LPState) (v : N) : Prop := {
  ahi_pc : lp_pc X = 70;
  ahi_halted : lp_halted X = false;
  ahi_len : List.length (lp_reg X) = 16;
  ahi_wf : MemP_wf (lp_mem X);
  ahi_r0 : lget_reg (lp_reg X) 0 = 0;
  ahi_r0N : lget_regN (lp_reg X) 0 = 0%N;
  ahi_r2 : lget_reg (lp_reg X) 2 = head;
  ahi_r2N : lget_regN (lp_reg X) 2 = N.of_nat head;
  ahi_r7 : lget_reg (lp_reg X) 7 = j * 8 + 104;
  ahi_r15 : lget_reg (lp_reg X) 15 = 32;
  ahi_mem : lp_mem X = mem_set (lp_mem (S30 c K)) 4262 v;
  ahi_f4 :
    word_payload (mem_get (lp_mem X) (fixture_table_base + 8*j+4)) =
    N.of_nat n;
  ahi_f5 :
    word_payload (mem_get (lp_mem X) (fixture_table_base + 8*j+5)) = 0%N
}.

Arguments ahi_pc {c K j head n X v} _.
Arguments ahi_halted {c K j head n X v} _.
Arguments ahi_len {c K j head n X v} _.
Arguments ahi_wf {c K j head n X v} _.
Arguments ahi_r0 {c K j head n X v} _.
Arguments ahi_r0N {c K j head n X v} _.
Arguments ahi_r2 {c K j head n X v} _.
Arguments ahi_r2N {c K j head n X v} _.
Arguments ahi_r7 {c K j head n X v} _.
Arguments ahi_r15 {c K j head n X v} _.
Arguments ahi_mem {c K j head n X v} _.
Arguments ahi_f4 {c K j head n X v} _.
Arguments ahi_f5 {c K j head n X v} _.

Lemma WB_run_inv :
  forall (c : AddressConfig) K j head n X v,
    ActHeadInv c K j head n X v -> lp_run 7 X = WB7 X.
Proof.
  intros c K j head n X v H.
  pose proof (ahi_pc H) as Hpc.
  pose proof (ahi_halted H) as Hhalt.
  pose proof (ahi_len H) as Hlen.
  pose proof (ahi_wf H) as Hwf.
  pose proof (ahi_r0 H) as Hr0.
  pose proof (ahi_r0N H) as Hr0N.
  pose proof (ahi_r2 H) as Hr2.
  pose proof (ahi_r2N H) as Hr2N.
  pose proof (ahi_r7 H) as Hr7.
  pose proof (ahi_r15 H) as Hr15.
  pose proof (ahi_mem H) as Hmem.
  pose proof (ahi_f4 H) as Hf4.
  pose proof (ahi_f5 H) as Hf5.
  eapply WB_run; eauto.
Qed.

Lemma WB_safe_inv :
  forall (c : AddressConfig) K j head n X v,
    ActHeadInv c K j head n X v ->
    lp_run_safe 7 X fixture_prog_full.
Proof.
  intros c K j head n X v H.
  pose proof (ahi_pc H) as Hpc.
  pose proof (ahi_halted H) as Hhalt.
  pose proof (ahi_len H) as Hlen.
  pose proof (ahi_wf H) as Hwf.
  pose proof (ahi_r0 H) as Hr0.
  pose proof (ahi_r0N H) as Hr0N.
  pose proof (ahi_r2 H) as Hr2.
  pose proof (ahi_r2N H) as Hr2N.
  pose proof (ahi_r7 H) as Hr7.
  pose proof (ahi_r15 H) as Hr15.
  pose proof (ahi_mem H) as Hmem.
  pose proof (ahi_f4 H) as Hf4.
  pose proof (ahi_f5 H) as Hf5.
  eapply WB_safe; eauto.
Qed.

Lemma WB_pc_inv :
  forall (c : AddressConfig) K j head n X v,
    ActHeadInv c K j head n X v -> lp_pc (WB7 X) = 32.
Proof.
  intros c K j head n X v H.
  pose proof (ahi_pc H) as Hpc.
  pose proof (ahi_halted H) as Hhalt.
  pose proof (ahi_len H) as Hlen.
  pose proof (ahi_wf H) as Hwf.
  pose proof (ahi_r0 H) as Hr0.
  pose proof (ahi_r0N H) as Hr0N.
  pose proof (ahi_r2 H) as Hr2.
  pose proof (ahi_r2N H) as Hr2N.
  pose proof (ahi_r7 H) as Hr7.
  pose proof (ahi_r15 H) as Hr15.
  pose proof (ahi_mem H) as Hmem.
  pose proof (ahi_f4 H) as Hf4.
  pose proof (ahi_f5 H) as Hf5.
  eapply WB7_pc; eauto.
Qed.

Lemma WB_halted_inv :
  forall (c : AddressConfig) K j head n X v,
    ActHeadInv c K j head n X v -> lp_halted (WB7 X) = false.
Proof.
  intros c K j head n X v H.
  pose proof (ahi_pc H) as Hpc.
  pose proof (ahi_halted H) as Hhalt.
  pose proof (ahi_len H) as Hlen.
  pose proof (ahi_wf H) as Hwf.
  pose proof (ahi_r0 H) as Hr0.
  pose proof (ahi_r0N H) as Hr0N.
  pose proof (ahi_r2 H) as Hr2.
  pose proof (ahi_r2N H) as Hr2N.
  pose proof (ahi_r7 H) as Hr7.
  pose proof (ahi_r15 H) as Hr15.
  pose proof (ahi_mem H) as Hmem.
  pose proof (ahi_f4 H) as Hf4.
  pose proof (ahi_f5 H) as Hf5.
  eapply WB7_halted; eauto.
Qed.

Lemma WB_final_mem_inv :
  forall (c : AddressConfig) K j head n X v,
    ActHeadInv c K j head n X v ->
    lp_mem (WB7 X) =
    mem_set (mem_set (lp_mem X) 101
      (nan_mkwordN (N.of_nat head) 10)) 100
      (nan_mkwordN (N.of_nat n) 10).
Proof.
  intros c K j head n X v H.
  pose proof (ahi_pc H) as Hpc.
  pose proof (ahi_halted H) as Hhalt.
  pose proof (ahi_len H) as Hlen.
  pose proof (ahi_wf H) as Hwf.
  pose proof (ahi_r0 H) as Hr0.
  pose proof (ahi_r0N H) as Hr0N.
  pose proof (ahi_r2 H) as Hr2.
  pose proof (ahi_r2N H) as Hr2N.
  pose proof (ahi_r7 H) as Hr7.
  pose proof (ahi_r15 H) as Hr15.
  pose proof (ahi_mem H) as Hmem.
  pose proof (ahi_f4 H) as Hf4.
  pose proof (ahi_f5 H) as Hf5.
  eapply WB7_final_mem; eauto.
Qed.

(** ** Branch values at the writeback entry *)

Lemma ActL2_reg0 :
  forall c K j r7 r9, lget_reg (lp_reg (ActL2 c K j r7 r9)) 0 = 0.
Proof.
  intros. unfold lget_reg. rewrite (ActL2_regN0 c K j r7 r9). reflexivity.
Qed.

Lemma ActL2_reg2 :
  forall c K j r7 r9, lget_reg (lp_reg (ActL2 c K j r7 r9)) 2 = 165.
Proof.
  intros. unfold lget_reg. rewrite (ActL2_regN2 c K j r7 r9). reflexivity.
Qed.

Lemma ActL2_reg15 :
  forall c K j r7 r9, lget_reg (lp_reg (ActL2 c K j r7 r9)) 15 = 32.
Proof.
  intros. unfold lget_reg. rewrite (ActL2_regN15 c K j r7 r9). reflexivity.
Qed.

Lemma ActR4_reg0 :
  forall c K j r7 r9, lget_reg (lp_reg (ActR4 c K j r7 r9)) 0 = 0.
Proof.
  intros. unfold lget_reg. rewrite (ActR4_regN0 c K j r7 r9). reflexivity.
Qed.

Lemma ActR4_reg2 :
  forall c K j r7 r9, lget_reg (lp_reg (ActR4 c K j r7 r9)) 2 = 167.
Proof.
  intros. unfold lget_reg. rewrite (ActR4_regN2 c K j r7 r9). reflexivity.
Qed.

Lemma ActR4_reg15 :
  forall c K j r7 r9, lget_reg (lp_reg (ActR4 c K j r7 r9)) 15 = 32.
Proof.
  intros. unfold lget_reg. rewrite (ActR4_regN15 c K j r7 r9). reflexivity.
Qed.

Lemma ActL2_wf :
  forall c K j r7 r9, MemP_wf (lp_mem (ActL2 c K j r7 r9)).
Proof.
  intros. rewrite (ActL2_mem c K j r7 r9).
  apply MemP_wf_mem_set. apply (MemP_wf_S30 c K).
Qed.

Lemma ActR4_wf :
  forall c K j r7 r9, MemP_wf (lp_mem (ActR4 c K j r7 r9)).
Proof.
  intros. rewrite (ActR4_mem c K j r7 r9).
  apply MemP_wf_mem_set. apply (MemP_wf_S30 c K).
Qed.

Lemma ActL2_f4 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (ActL2 c K j r7 r9))
      (fixture_table_base + 8*j+4)) =
    N.of_nat (action_next (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (ActL2_mem c K j r7 r9).
  rewrite (mem_get_mem_set_neq_all (lp_mem (S30 c K)) 4262
    (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10)
    (fixture_table_base + 8*j+4) (MemP_wf_S30 c K)
    ltac:(lia) ltac:(unfold fixture_table_base; lia)).
  apply (scan_table_field4_40_47 c K j H40 H48).
Qed.

Lemma ActL2_f5 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (ActL2 c K j r7 r9))
      (fixture_table_base + 8*j+5)) = 0%N.
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (ActL2_mem c K j r7 r9).
  rewrite (mem_get_mem_set_neq_all (lp_mem (S30 c K)) 4262
    (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10)
    (fixture_table_base + 8*j+5) (MemP_wf_S30 c K)
    ltac:(lia) ltac:(unfold fixture_table_base; lia)).
  apply (scan_table_field5_40_47 c K j H40 H48).
Qed.

Lemma ActR4_f4 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (ActR4 c K j r7 r9))
      (fixture_table_base + 8*j+4)) =
    N.of_nat (action_next (j - 40)).
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (ActR4_mem c K j r7 r9).
  rewrite (mem_get_mem_set_neq_all (lp_mem (S30 c K)) 4262
    (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10)
    (fixture_table_base + 8*j+4) (MemP_wf_S30 c K)
    ltac:(lia) ltac:(unfold fixture_table_base; lia)).
  apply (scan_table_field4_40_47 c K j H40 H48).
Qed.

Lemma ActR4_f5 :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    word_payload (mem_get (lp_mem (ActR4 c K j r7 r9))
      (fixture_table_base + 8*j+5)) = 0%N.
Proof.
  intros c K j r7 r9 H40 H48.
  rewrite (ActR4_mem c K j r7 r9).
  rewrite (mem_get_mem_set_neq_all (lp_mem (S30 c K)) 4262
    (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10)
    (fixture_table_base + 8*j+5) (MemP_wf_S30 c K)
    ltac:(lia) ltac:(unfold fixture_table_base; lia)).
  apply (scan_table_field5_40_47 c K j H40 H48).
Qed.

(** ** Invariants for the two branch entries *)

Lemma ActL2_inv :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    ActHeadInv c K j 165 (action_next (j - 40))
      (ActL2 c K j r7 r9)
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  constructor.
  - apply (ActL2_pc c K j r7 r9 H40 H48 Hsym Hmove).
  - apply (ActL2_halted c K j r7 r9).
  - apply (ActL2_length c K j r7 r9).
  - apply (ActL2_wf c K j r7 r9).
  - apply (ActL2_reg0 c K j r7 r9).
  - apply (ActL2_regN0 c K j r7 r9).
  - apply (ActL2_reg2 c K j r7 r9).
  - apply (ActL2_regN2 c K j r7 r9).
  - apply (ActL2_reg7 c K j r7 r9). lia.
  - apply (ActL2_reg15 c K j r7 r9).
  - apply (ActL2_mem c K j r7 r9).
  - apply (ActL2_f4 c K j r7 r9 H40 H48).
  - apply (ActL2_f5 c K j r7 r9 H40 H48).
Qed.

Lemma ActR4_inv :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    ActHeadInv c K j 167 (action_next (j - 40))
      (ActR4 c K j r7 r9)
      (nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  constructor.
  - apply (ActR4_pc c K j r7 r9 H40 H48 Hsym Hmove).
  - apply (ActR4_halted c K j r7 r9).
  - apply (ActR4_length c K j r7 r9).
  - apply (ActR4_wf c K j r7 r9).
  - apply (ActR4_reg0 c K j r7 r9).
  - apply (ActR4_regN0 c K j r7 r9).
  - apply (ActR4_reg2 c K j r7 r9).
  - apply (ActR4_regN2 c K j r7 r9).
  - apply (ActR4_reg7 c K j r7 r9). lia.
  - apply (ActR4_reg15 c K j r7 r9).
  - apply (ActR4_mem c K j r7 r9).
  - apply (ActR4_f4 c K j r7 r9 H40 H48).
  - apply (ActR4_f5 c K j r7 r9 H40 H48).
Qed.

Definition ActL3 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  WB7 (ActL2 c K j r7 r9).
Definition ActR5 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  WB7 (ActR4 c K j r7 r9).

Lemma ActL_full_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run 9 (Act6 c K j r7 r9) = ActL3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (2 + 7) (Act6 c K j r7 r9) = WB7 (ActL2 c K j r7 r9)).
  rewrite (lp_run_add 2 7 (Act6 c K j r7 r9)).
  2: { rewrite (ActL_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActL2_halted c K j r7 r9). }
  rewrite (ActL_run c K j r7 r9 H40 H48 Hsym Hmove).
  eapply WB_run_inv with (head := 165)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActL2_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR_full_run :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 11 (Act6 c K j r7 r9) = ActR5 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (4 + 7) (Act6 c K j r7 r9) = WB7 (ActR4 c K j r7 r9)).
  rewrite (lp_run_add 4 7 (Act6 c K j r7 r9)).
  2: { rewrite (ActR_run c K j r7 r9 H40 H48 Hsym Hmove).
       apply (ActR4_halted c K j r7 r9). }
  rewrite (ActR_run c K j r7 r9 H40 H48 Hsym Hmove).
  eapply WB_run_inv with (head := 167)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActR4_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL_full_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run_safe 9 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (2 + 7) (Act6 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 2) (b := 7).
  - apply (ActL_safe c K j r7 r9 H40 H48 Hsym Hmove).
  - rewrite (ActL_run c K j r7 r9 H40 H48 Hsym Hmove).
    eapply WB_safe_inv with (head := 165)
      (n := action_next (j - 40))
      (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
    apply (ActL2_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR_full_safe :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 11 (Act6 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (4 + 7) (Act6 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 4) (b := 7).
  - apply (ActR_safe c K j r7 r9 H40 H48 Hsym Hmove).
  - rewrite (ActR_run c K j r7 r9 H40 H48 Hsym Hmove).
    eapply WB_safe_inv with (head := 167)
      (n := action_next (j - 40))
      (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
    apply (ActR4_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL3_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_pc (ActL3 c K j r7 r9) = 32.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActL3.
  eapply WB_pc_inv with (head := 165)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActL2_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR5_pc :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_pc (ActR5 c K j r7 r9) = 32.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActR5.
  eapply WB_pc_inv with (head := 167)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActR4_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL3_halted :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_halted (ActL3 c K j r7 r9) = false.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActL3.
  eapply WB_halted_inv with (head := 165)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActL2_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR5_halted :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_halted (ActR5 c K j r7 r9) = false.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActR5.
  eapply WB_halted_inv with (head := 167)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActR4_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActL3_mem :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_mem (ActL3 c K j r7 r9) =
    mem_set (mem_set (lp_mem (ActL2 c K j r7 r9)) 101
      (nan_mkwordN (N.of_nat 165) 10)) 100
      (nan_mkwordN (N.of_nat (action_next (j - 40))) 10).
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActL3.
  eapply WB_final_mem_inv with (head := 165)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActL2_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma ActR5_mem :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_mem (ActR5 c K j r7 r9) =
    mem_set (mem_set (lp_mem (ActR4 c K j r7 r9)) 101
      (nan_mkwordN (N.of_nat 167) 10)) 100
      (nan_mkwordN (N.of_nat (action_next (j - 40))) 10).
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  unfold ActR5.
  eapply WB_final_mem_inv with (head := 167)
    (n := action_next (j - 40))
    (v := nan_mkwordN (lget_regN (lp_reg (Act1 c K j r7 r9)) 9) 10).
  apply (ActR4_inv c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Print Assumptions ActL_full_run.
Print Assumptions ActR_full_run.
Print Assumptions ActL_full_safe.
Print Assumptions ActR_full_safe.

(** ** Prelude from Sym3 at pc 57 to Act6 *)

Lemma Act1_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Sym3 c K j r7 r9) = Act1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act1.
  rewrite (Sym3_pc_eq c K j r7 r9 H40 H48 Hsym).
  rewrite (Sym3_decode c K j r7 r9 57) by lia.
  reflexivity.
Qed.

Lemma Act2_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Act1 c K j r7 r9) = Act2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act2.
  rewrite (Act1_pc c K j r7 r9 H40 H48 Hsym).
  rewrite (Act1_decode c K j r7 r9 58) by lia.
  reflexivity.
Qed.

Lemma Act3_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Act2 c K j r7 r9) = Act3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act3.
  rewrite (Act2_pc c K j r7 r9 H40 H48 Hsym).
  rewrite (Act2_decode c K j r7 r9 59) by lia.
  reflexivity.
Qed.

Lemma Act4_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Act3 c K j r7 r9) = Act4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act4.
  rewrite (Act3_pc c K j r7 r9 H40 H48 Hsym).
  rewrite (Act3_decode c K j r7 r9 60) by lia.
  reflexivity.
Qed.

Lemma Act5_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Act4 c K j r7 r9) = Act5 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act5.
  rewrite (Act4_pc c K j r7 r9 H40 H48 Hsym).
  rewrite (Act4_decode c K j r7 r9 61) by lia.
  reflexivity.
Qed.

Lemma Act6_step :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_step (Act5 c K j r7 r9) = Act6 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym. unfold lp_step, Act6.
  rewrite (Act5_pc c K j r7 r9 H40 H48 Hsym).
  rewrite (Act5_decode c K j r7 r9 62) by lia.
  reflexivity.
Qed.

Lemma Act1_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Sym3 c K j r7 r9) = Act1 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Sym3 c K j r7 r9) (Sym3_halted c K j r7 r9)).
  change (lp_step (Sym3 c K j r7 r9) = Act1 c K j r7 r9).
  apply (Act1_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act2_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Act1 c K j r7 r9) = Act2 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Act1 c K j r7 r9) (Act1_halted c K j r7 r9)).
  change (lp_step (Act1 c K j r7 r9) = Act2 c K j r7 r9).
  apply (Act2_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act3_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Act2 c K j r7 r9) = Act3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Act2 c K j r7 r9) (Act2_halted c K j r7 r9)).
  change (lp_step (Act2 c K j r7 r9) = Act3 c K j r7 r9).
  apply (Act3_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act4_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Act3 c K j r7 r9) = Act4 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Act3 c K j r7 r9) (Act3_halted c K j r7 r9)).
  change (lp_step (Act3 c K j r7 r9) = Act4 c K j r7 r9).
  apply (Act4_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act5_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Act4 c K j r7 r9) = Act5 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Act4 c K j r7 r9) (Act4_halted c K j r7 r9)).
  change (lp_step (Act4 c K j r7 r9) = Act5 c K j r7 r9).
  apply (Act5_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act6_run_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 1 (Act5 c K j r7 r9) = Act6 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  rewrite (lp_run_succ 0 (Act5 c K j r7 r9) (Act5_halted c K j r7 r9)).
  change (lp_step (Act5 c K j r7 r9) = Act6 c K j r7 r9).
  apply (Act6_step c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Act1_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Sym3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Sym3_halted c K j r7 r9).
  - rewrite (Sym3_pc_eq c K j r7 r9 H40 H48 Hsym).
    rewrite (Sym3_decode c K j r7 r9 57) by lia. reflexivity.
  - rewrite (Sym3_pc_eq c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma Act2_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Act1 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Act1_halted c K j r7 r9).
  - rewrite (Act1_pc c K j r7 r9 H40 H48 Hsym).
    rewrite (Act1_decode c K j r7 r9 58) by lia. reflexivity.
  - rewrite (Act1_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_st; [lia|lia|rewrite (Act1_reg3 c K j r7 r9); lia].
Qed.

Lemma Act3_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Act2 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Act2_halted c K j r7 r9).
  - rewrite (Act2_pc c K j r7 r9 H40 H48 Hsym).
    rewrite (Act2_decode c K j r7 r9 59) by lia. reflexivity.
  - rewrite (Act2_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma Act4_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Act3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Act3_halted c K j r7 r9).
  - rewrite (Act3_pc c K j r7 r9 H40 H48 Hsym).
    rewrite (Act3_decode c K j r7 r9 60) by lia. reflexivity.
  - rewrite (Act3_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|exact zero_lt_two32].
Qed.

Lemma Act5_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Act4 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Act4_halted c K j r7 r9).
  - rewrite (Act4_pc c K j r7 r9 H40 H48 Hsym).
    rewrite (Act4_decode c K j r7 r9 61) by lia. reflexivity.
  - rewrite (Act4_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma Act6_safe_pre :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 1 (Act5 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  eapply lp_run_safe_one_step.
  - apply (Act5_halted c K j r7 r9).
  - rewrite (Act5_pc c K j r7 r9 H40 H48 Hsym).
    rewrite (Act5_decode c K j r7 r9 62) by lia. reflexivity.
  - rewrite (Act5_pc c K j r7 r9 H40 H48 Hsym). reflexivity.
  - apply LPInstrSide_jmp.
    unfold Act5. rewrite lp_exec_cmp_k. apply cmp_k_neq3.
Qed.

Lemma Sym3_run_six :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run 6 (Sym3 c K j r7 r9) = Act6 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  change (lp_run (1 + 5) (Sym3 c K j r7 r9) = Act6 c K j r7 r9).
  rewrite (lp_run_add 1 5 (Sym3 c K j r7 r9)).
  2: { rewrite (Act1_run_pre c K j r7 r9 H40 H48 Hsym).
       apply (Act1_halted c K j r7 r9). }
  rewrite (Act1_run_pre c K j r7 r9 H40 H48 Hsym).
  change (lp_run (1 + 4) (Act1 c K j r7 r9) = Act6 c K j r7 r9).
  rewrite (lp_run_add 1 4 (Act1 c K j r7 r9)).
  2: { rewrite (Act2_run_pre c K j r7 r9 H40 H48 Hsym).
       apply (Act2_halted c K j r7 r9). }
  rewrite (Act2_run_pre c K j r7 r9 H40 H48 Hsym).
  change (lp_run (1 + 3) (Act2 c K j r7 r9) = Act6 c K j r7 r9).
  rewrite (lp_run_add 1 3 (Act2 c K j r7 r9)).
  2: { rewrite (Act3_run_pre c K j r7 r9 H40 H48 Hsym).
       apply (Act3_halted c K j r7 r9). }
  rewrite (Act3_run_pre c K j r7 r9 H40 H48 Hsym).
  change (lp_run (1 + 2) (Act3 c K j r7 r9) = Act6 c K j r7 r9).
  rewrite (lp_run_add 1 2 (Act3 c K j r7 r9)).
  2: { rewrite (Act4_run_pre c K j r7 r9 H40 H48 Hsym).
       apply (Act4_halted c K j r7 r9). }
  rewrite (Act4_run_pre c K j r7 r9 H40 H48 Hsym).
  change (lp_run (1 + 1) (Act4 c K j r7 r9) = Act6 c K j r7 r9).
  rewrite (lp_run_add 1 1 (Act4 c K j r7 r9)).
  2: { rewrite (Act5_run_pre c K j r7 r9 H40 H48 Hsym).
       apply (Act5_halted c K j r7 r9). }
  rewrite (Act5_run_pre c K j r7 r9 H40 H48 Hsym).
  apply (Act6_run_pre c K j r7 r9 H40 H48 Hsym).
Qed.

Lemma Sym3_safe_six :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    lp_run_safe 6 (Sym3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym.
  change (lp_run_safe (1 + 5) (Sym3 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 5).
  - apply (Act1_safe_pre c K j r7 r9 H40 H48 Hsym).
  - rewrite (Act1_run_pre c K j r7 r9 H40 H48 Hsym).
    change (lp_run_safe (1 + 4) (Act1 c K j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 4).
    + apply (Act2_safe_pre c K j r7 r9 H40 H48 Hsym).
    + rewrite (Act2_run_pre c K j r7 r9 H40 H48 Hsym).
      change (lp_run_safe (1 + 3) (Act2 c K j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 3).
      * apply (Act3_safe_pre c K j r7 r9 H40 H48 Hsym).
      * rewrite (Act3_run_pre c K j r7 r9 H40 H48 Hsym).
        change (lp_run_safe (1 + 2) (Act3 c K j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 2).
        -- apply (Act4_safe_pre c K j r7 r9 H40 H48 Hsym).
        -- rewrite (Act4_run_pre c K j r7 r9 H40 H48 Hsym).
           change (lp_run_safe (1 + 1) (Act4 c K j r7 r9) fixture_prog_full).
           eapply lp_run_safe_append with (a := 1) (b := 1).
           ++ apply (Act5_safe_pre c K j r7 r9 H40 H48 Hsym).
           ++ rewrite (Act5_run_pre c K j r7 r9 H40 H48 Hsym).
              apply (Act6_safe_pre c K j r7 r9 H40 H48 Hsym).
Qed.

(** ** Sym3 through the branch and writeback *)

Lemma Sym3_full_run_left :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run 15 (Sym3 c K j r7 r9) = ActL3 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (6 + 9) (Sym3 c K j r7 r9) = ActL3 c K j r7 r9).
  rewrite (lp_run_add 6 9 (Sym3 c K j r7 r9)).
  2: { rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
       apply (Act6_halted c K j r7 r9). }
  rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
  apply (ActL_full_run c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma Sym3_full_run_right :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run 17 (Sym3 c K j r7 r9) = ActR5 c K j r7 r9.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run (6 + 11) (Sym3 c K j r7 r9) = ActR5 c K j r7 r9).
  rewrite (lp_run_add 6 11 (Sym3 c K j r7 r9)).
  2: { rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
       apply (Act6_halted c K j r7 r9). }
  rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
  apply (ActR_full_run c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma Sym3_full_safe_left :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 0 ->
    lp_run_safe 15 (Sym3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (6 + 9) (Sym3 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 6) (b := 9).
  - apply (Sym3_safe_six c K j r7 r9 H40 H48 Hsym).
  - rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
    apply (ActL_full_safe c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Lemma Sym3_full_safe_right :
  forall c K j r7 r9, 40 <= j -> j < 48 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat (j - 40) ->
    action_move (j - 40) = 2 ->
    lp_run_safe 17 (Sym3 c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 H40 H48 Hsym Hmove.
  change (lp_run_safe (6 + 11) (Sym3 c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 6) (b := 11).
  - apply (Sym3_safe_six c K j r7 r9 H40 H48 Hsym).
  - rewrite (Sym3_run_six c K j r7 r9 H40 H48 Hsym).
    apply (ActR_full_safe c K j r7 r9 H40 H48 Hsym Hmove).
Qed.

Print Assumptions Sym3_run_six.
Print Assumptions Sym3_safe_six.
Print Assumptions Sym3_full_run_left.
Print Assumptions Sym3_full_safe_right.

(** ** Run companions for the state-5 search *)

Lemma scan_skip_run_exists :
  forall n c K j r7 r9,
    40 <= j ->
    j + n <= 48 ->
    (forall k, k < n ->
      lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat ((j + k) - 40)) ->
    exists r7' r9',
      lp_run (12 * n) (Scan c K j r7 r9) =
      Scan c K (j + n) r7' r9'.
Proof.
  induction n as [|n IH]; intros c K j r7 r9 H40 Hle Hneq.
  - exists r7, r9. cbn.
    replace (j + 0) with j by lia. reflexivity.
  - destruct (IH c K j r7 r9 H40 ltac:(lia)
      ltac:(intros k Hk; apply Hneq; lia)) as [r7' [r9' Heq]].
    destruct (Scan_state5_cycle_run c K (j + n) r7' r9'
      ltac:(lia) ltac:(lia) (Hneq n ltac:(lia)))
      as [r7'' [r9'' Heq2]].
    exists r7'', r9''.
    replace (12 * S n) with (12 * n + 12) by lia.
    rewrite (lp_run_add (12 * n) 12 (Scan c K j r7 r9)).
    2: { rewrite Heq. apply (Scan_halted c K (j + n) r7' r9'). }
    rewrite Heq. rewrite Heq2.
    replace (j + n + 1) with (j + S n) by lia. reflexivity.
Qed.

Lemma scan_state5_search_run_exists :
  forall c K s r7 r9,
    s < 8 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    exists r7' r9',
      lp_run (12 * s + 10) (Scan c K 40 r7 r9) =
      Sym3 c K (40 + s) r7' r9'.
Proof.
  intros c K s r7 r9 H8 Hsym.
  assert (Hneq : forall k, k < s ->
      lget_regN (lp_reg (S30 c K)) 4 <> N.of_nat ((40 + k) - 40)).
  { intros k Hk. replace ((40 + k) - 40) with k by lia.
    intro H. rewrite Hsym in H. apply (f_equal N.to_nat) in H.
    rewrite Nat2N.id in H. rewrite Nat2N.id in H. lia. }
  destruct (scan_skip_run_exists s c K 40 r7 r9 ltac:(lia) ltac:(lia) Hneq)
    as [r7s [r9s Heq]].
  exists r7s, r9s.
  rewrite (lp_run_add (12 * s) 10 (Scan c K 40 r7 r9)).
  2: { rewrite Heq. apply (Scan_halted c K (40 + s) r7s r9s). }
  rewrite Heq.
  apply (Scan_match_run_ten_eq c K (40 + s) r7s r9s).
  - lia.
  - lia.
  - replace ((40 + s) - 40) with s by lia. exact Hsym.
Qed.

Lemma loader_search_run_exists :
  forall c K s,
    s < 8 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    exists r7 r9,
      lp_run (381 + (12 * s + 10)) (lp_load_window c K) =
      Sym3 c K (40 + s) r7 r9.
Proof.
  intros c K s H8 Hsym.
  destruct (lp_run_381_exists c K) as [r7 [r9 Heq381]].
  destruct (scan_state5_search_run_exists c K s r7 r9 H8 Hsym)
    as [r7s [r9s Heq]].
  exists r7s, r9s.
  rewrite (lp_run_add 381 (12 * s + 10) (lp_load_window c K)).
  2: { rewrite Heq381. apply (Scan_halted c K 40 r7 r9). }
  rewrite Heq381. exact Heq.
Qed.

(** ** Move-code cases *)

Lemma action_move_ne5 :
  forall s, s < 8 -> s <> 5 -> action_move s = 0.
Proof.
  intros s H8 H5.
  destruct s as [|[|[|[|[|[|[|[|s]]]]]]]];
    simpl; try reflexivity; exfalso; lia.
Qed.

Lemma action_move_eq5 : action_move 5 = 2.
Proof. reflexivity. Qed.

(** ** First complete iteration: search + action + RET *)

Lemma loader_search_action_safe_left :
  forall c K s,
    s < 8 -> s <> 5 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lp_run_safe (381 + (12 * s + 10) + 15)
      (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K s H8 H5 Hsym.
  destruct (loader_search_run_exists c K s H8 Hsym) as [r7 [r9 Heq]].
  change (lp_run_safe ((381 + (12 * s + 10)) + 15)
    (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append with
    (a := 381 + (12 * s + 10)) (b := 15).
  - apply (lp_run_safe_39_plus_search c K s H8 Hsym).
  - rewrite Heq.
    apply (Sym3_full_safe_left c K (40 + s) r7 r9).
    + lia.
    + lia.
    + replace ((40 + s) - 40) with s by lia. exact Hsym.
    + replace ((40 + s) - 40) with s by lia.
      apply (action_move_ne5 s H8 H5).
Qed.

Lemma loader_search_action_safe_right :
  forall c K s,
    s < 8 -> s = 5 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    lp_run_safe (381 + (12 * s + 10) + 17)
      (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K s H8 H5 Hsym.
  destruct (loader_search_run_exists c K s H8 Hsym) as [r7 [r9 Heq]].
  change (lp_run_safe ((381 + (12 * s + 10)) + 17)
    (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append with
    (a := 381 + (12 * s + 10)) (b := 17).
  - apply (lp_run_safe_39_plus_search c K s H8 Hsym).
  - rewrite Heq.
    apply (Sym3_full_safe_right c K (40 + s) r7 r9).
    + lia.
    + lia.
    + replace ((40 + s) - 40) with s by lia. exact Hsym.
    + replace ((40 + s) - 40) with s by lia. rewrite H5. reflexivity.
Qed.

Theorem bounded_window_bridge_action_left :
  forall c K s,
    s < 8 -> s <> 5 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    Rlp (lp_run (381 + (12 * s + 10) + 15) (lp_load_window c K))
        (vm_run_p (381 + (12 * s + 10) + 15) fixture_prog_full
           (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run (381 + (12 * s + 10) + 15)
                           (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run (381 + (12 * s + 10) + 15)
                        (lp_load_window c K))).
Proof.
  intros c K s H8 H5 Hsym.
  apply bounded_window_bridge.
  apply (loader_search_action_safe_left c K s H8 H5 Hsym).
Qed.

Theorem bounded_window_bridge_action_right :
  forall c K s,
    s < 8 -> s = 5 ->
    lget_regN (lp_reg (S30 c K)) 4 = N.of_nat s ->
    Rlp (lp_run (381 + (12 * s + 10) + 17) (lp_load_window c K))
        (vm_run_p (381 + (12 * s + 10) + 17) fixture_prog_full
           (vm_of_lp (lp_load_window c K))) /\
    List.length (lp_reg (lp_run (381 + (12 * s + 10) + 17)
                           (lp_load_window c K))) = 16 /\
    MemP_wf (lp_mem (lp_run (381 + (12 * s + 10) + 17)
                        (lp_load_window c K))).
Proof.
  intros c K s H8 H5 Hsym.
  apply bounded_window_bridge.
  apply (loader_search_action_safe_right c K s H8 H5 Hsym).
Qed.

Print Assumptions scan_skip_run_exists.
Print Assumptions scan_state5_search_run_exists.
Print Assumptions loader_search_action_safe_left.
Print Assumptions loader_search_action_safe_right.
Print Assumptions bounded_window_bridge_action_left.
Print Assumptions bounded_window_bridge_action_right.

(** ** Generic row fields for all 184 table entries *)

Definition entry_default : Entry :=
  {| e_from := 0; e_read := 0; e_write := 0; e_move := Z0; e_to := 0;
     e_halt := false |}.

Lemma nth_eq_of_nth_error :
  forall (A : Type) (l : list A) (n : nat) (d x : A),
    nth_error l n = Some x -> nth n l d = x.
Proof.
  intros A l. induction l as [|a l IH]; intros [|n] d x H.
  - cbn in H. discriminate H.
  - cbn in H. discriminate H.
  - cbn in H. inversion H. reflexivity.
  - cbn in H. apply IH. exact H.
Qed.

Lemma scan_entry_key :
  forall l q s e,
    scan_entry q s l = Some e -> e_from e = q /\ e_read e = s.
Proof.
  induction l as [|a l IH]; intros q s e H.
  - cbn in H. discriminate H.
  - cbn in H. destruct ((e_from a =? q) && (e_read a =? s)) eqn:E.
    + inversion H; subst e. apply andb_true_iff in E as [E1 E2].
      apply Nat.eqb_eq in E1. apply Nat.eqb_eq in E2. auto.
    + apply IH. exact H.
Qed.

Definition entry_key_at (j : nat) : bool :=
  (e_from (nth j minsky_entries entry_default) =? j / 8) &&
  (e_read (nth j minsky_entries entry_default) =? j mod 8).

Lemma entry_key_at_true :
  forallb entry_key_at (seq 0 184) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma minsky_entries_nth_key :
  forall j, j < 184 ->
    e_from (nth j minsky_entries entry_default) = j / 8 /\
    e_read (nth j minsky_entries entry_default) = j mod 8.
Proof.
  intros j Hj.
  assert (Hin : In j (seq 0 184)) by (apply in_seq; lia).
  pose proof (forallb_forall _ _ _ entry_key_at_true j Hin) as H.
  unfold entry_key_at in H.
  apply andb_true_iff in H as [H1 H2].
  apply Nat.eqb_eq in H1. apply Nat.eqb_eq in H2.
  split; assumption.
Qed.

Lemma nth_nan16_rows :
  forall j d, j < List.length minsky_entries ->
    nth j nan16_rows d =
    nan16_row (nth j minsky_entries entry_default).
Proof.
  intros j d Hj. unfold nan16_rows.
  revert j Hj. induction minsky_entries as [|e l IH];
    intros [|j] Hj.
  - cbn in Hj. lia.
  - cbn in Hj. lia.
  - cbn. reflexivity.
  - cbn. apply IH. cbn in Hj. lia.
Qed.

Lemma nan16_row_head2 :
  forall e, nth 2 (nan16_row e) 0 = e_write e.
Proof.
  intro e. unfold nan16_row, encode_nan16_words, encode_chart_row.
  cbn. reflexivity.
Qed.

Lemma nan16_row_head3 :
  forall e, nth 3 (nan16_row e) 0 = Z.to_nat (e_move e + 1).
Proof.
  intro e. unfold nan16_row, encode_nan16_words, encode_chart_row.
  cbn. reflexivity.
Qed.

Lemma nan16_row_head4 :
  forall e, nth 4 (nan16_row e) 0 = e_to e.
Proof.
  intro e. unfold nan16_row, encode_nan16_words, encode_chart_row.
  cbn. reflexivity.
Qed.

Lemma nan16_row_head5 :
  forall e, nth 5 (nan16_row e) 0 =
    (if e_halt e then 1 else 0).
Proof.
  intro e. unfold nan16_row, encode_nan16_words, encode_chart_row.
  cbn. reflexivity.
Qed.

Lemma fixture_table_state_field :
  forall j, j < 184 ->
    nth 0 (nth j fixture_table []) 0 = j / 8.
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  rewrite nan16_row_head0.
  exact (proj1 (minsky_entries_nth_key j Hj)).
Qed.

Lemma fixture_table_symbol_field :
  forall j, j < 184 ->
    nth 1 (nth j fixture_table []) 0 = j mod 8.
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  rewrite nan16_row_head1.
  exact (proj2 (minsky_entries_nth_key j Hj)).
Qed.

Lemma fixture_table_write_field :
  forall j, j < 184 ->
    nth 2 (nth j fixture_table []) 0 =
    e_write (nth j minsky_entries entry_default).
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  apply nan16_row_head2.
Qed.

Lemma fixture_table_move_field :
  forall j, j < 184 ->
    nth 3 (nth j fixture_table []) 0 =
    Z.to_nat (e_move (nth j minsky_entries entry_default) + 1).
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  apply nan16_row_head3.
Qed.

Lemma fixture_table_next_field :
  forall j, j < 184 ->
    nth 4 (nth j fixture_table []) 0 =
    e_to (nth j minsky_entries entry_default).
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  apply nan16_row_head4.
Qed.

Lemma fixture_table_halt_field :
  forall j, j < 184 ->
    nth 5 (nth j fixture_table []) 0 =
    (if e_halt (nth j minsky_entries entry_default) then 1 else 0).
Proof.
  intros j Hj.
  rewrite fixture_table_eq_nan16_rows.
  rewrite (nth_nan16_rows j []
    ltac:(rewrite minsky_table_length; exact Hj)).
  apply nan16_row_head5.
Qed.

Lemma scan_table_word_field :
  forall c K j f, j < 184 -> f < 8 ->
    word_payload (mem_get (lp_mem (S30 c K))
      (fixture_table_base + 8*j+f)) =
    N.of_nat (nth f (nth j fixture_table []) 0).
Proof.
  intros c K j f Hj Hf.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8*j+f))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change (word_payload (literal_word_at (fixture_table_base + 8*j+f)) =
          N.of_nat (nth f (nth j fixture_table []) 0)).
  apply N2Nat.inj. rewrite Nat2N.id.
  change (payload_word (literal_word_at (fixture_table_base + 8*j+f)) =
          nth f (nth j fixture_table []) 0).
  apply literal_table_payload_row.
  - rewrite fixture_table_length. exact Hj.
  - exact Hf.
Qed.

Lemma scan_table_state_word :
  forall c K j, j < 184 ->
    word_payload (mem_get (lp_mem (S30 c K))
      (fixture_table_base + 8*j)) = N.of_nat (j / 8).
Proof.
  intros.
  replace (fixture_table_base + 8*j)
    with (fixture_table_base + 8*j + 0) by lia.
  rewrite scan_table_word_field by lia.
  rewrite fixture_table_state_field by lia. reflexivity.
Qed.

Lemma scan_table_symbol_word :
  forall c K j, j < 184 ->
    word_payload (mem_get (lp_mem (S30 c K))
      (fixture_table_base + 8*j+1)) = N.of_nat (j mod 8).
Proof.
  intros. rewrite scan_table_word_field by lia.
  rewrite fixture_table_symbol_field by lia. reflexivity.
Qed.

Print Assumptions minsky_entries_nth_key.
Print Assumptions fixture_table_state_field.
Print Assumptions fixture_table_symbol_field.
Print Assumptions scan_table_word_field.
Print Assumptions scan_table_state_word.
Print Assumptions scan_table_symbol_word.

(** ** Generalized scan head with explicit state and input symbol *)

Definition ScanSt (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  {| lp_pc := 47;
     lp_reg :=
       lset_word
         (lset_word
           (lset_word
             (lset_word
               (lset_word (lp_reg (S30 c K)) 7 r7)
               9 r9)
             8 (N.of_nat j))
           1 (N.of_nat st))
         4 (N.of_nat s);
     lp_mem := lp_mem (S30 c K);
     lp_k := 0;
     lp_halted := lp_halted (S30 c K);
     lp_out := lp_out (S30 c K) |}.

Lemma ScanSt_pc :
  forall c K st s j r7 r9, lp_pc (ScanSt c K st s j r7 r9) = 47.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt. apply (S30_halted c K).
Qed.

Lemma ScanSt_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt.
  repeat rewrite lset_word_length. apply (S30_length c K).
Qed.

Lemma ScanSt_mem :
  forall c K st s j r7 r9,
    lp_mem (ScanSt c K st s j r7 r9) = lp_mem (S30 c K).
Proof. intros. reflexivity. Qed.

Lemma ScanSt_k :
  forall c K st s j r7 r9, lp_k (ScanSt c K st s j r7 r9) = 0.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt. apply (S30_decode c K pc H).
Qed.

Lemma ScanSt_regN4 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 4 = N.of_nat s.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 1 = N.of_nat st.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 8 = N.of_nat j.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_regN9 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 9 = r9.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 7 = r7.
Proof. intros. reflexivity. Qed.

Lemma ScanSt_regN_of_s30 :
  forall c K st s j r7 r9 i,
    i <> 4 -> i <> 1 -> i <> 8 -> i <> 9 -> i <> 7 ->
    lget_regN (lp_reg (ScanSt c K st s j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros. unfold ScanSt. cbn [lp_reg].
  repeat rewrite (lget_regN_lset_word_neq _ _ _ i) by lia.
  reflexivity.
Qed.

Print Assumptions ScanSt_regN1.
Print Assumptions ScanSt_regN4.
Print Assumptions ScanSt_regN7.
Print Assumptions ScanSt_regN8.
Print Assumptions ScanSt_regN9.

(** ** Scan arithmetic for the full 184-row table *)

Lemma scan_lt_2048_lt_two32 :
  forall n, n < 2048 -> n < 2 ^ 32.
Proof.
  intros n Hn.
  apply Nat.lt_le_trans with (m := 2 ^ 11).
  - change (n < 2 ^ 11). exact Hn.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma scan_mul8_lt_two32_184 :
  forall j, j < 184 -> j * 8 < 2 ^ 32.
Proof.
  intros j Hj. apply scan_lt_2048_lt_two32. lia.
Qed.

Lemma scan_add104_lt_two32_184 :
  forall j, j < 184 -> j * 8 + 104 < 2 ^ 32.
Proof.
  intros j Hj. apply scan_lt_2048_lt_two32. lia.
Qed.

Lemma scan_to_nat_shl_184 :
  forall j, j < 184 -> N.to_nat (shl32N (N.of_nat j) 3) = j * 8.
Proof.
  intros j Hj.
  rewrite to_nat_shl32N.
  - rewrite Nat2N.id.
    rewrite Nat.shiftl_mul_pow2.
    change (j * 8 = j * 8). reflexivity.
  - apply N_lt_two32_of_nat.
    rewrite Nat2N.id.
    apply scan_lt_2048_lt_two32. lia.
  - rewrite Nat2N.id.
    change (j * 2 ^ 3 < 2 ^ 32).
    change (j * 8 < 2 ^ 32).
    apply scan_mul8_lt_two32_184. exact Hj.
Qed.

Lemma Scan4_reg7_184 :
  forall c K j r7 r9, j < 184 ->
    lget_reg (lp_reg (Scan4 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 Hj. unfold lget_reg.
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j Hj). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j Hj). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_184. exact Hj.
Qed.

Print Assumptions scan_mul8_lt_two32_184.
Print Assumptions scan_to_nat_shl_184.
Print Assumptions Scan4_reg7_184.

(** ** Generalized scan block: definitions and opening frontier *)

Lemma lp_exec_shl_pc :
  forall L d a imm, lp_pc (lp_exec L (pSHL d a imm)) = S (lp_pc L).
Proof. reflexivity. Qed.

Lemma lp_exec_shl_halted :
  forall L d a imm, lp_halted (lp_exec L (pSHL d a imm)) = lp_halted L.
Proof. reflexivity. Qed.

Lemma lp_exec_shl_mem :
  forall L d a imm, lp_mem (lp_exec L (pSHL d a imm)) = lp_mem L.
Proof. reflexivity. Qed.

Definition ScanSt1 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt c K st s j r7 r9) (pCMP 8 6).
Definition ScanSt2 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt1 c K st s j r7 r9) (pJMP pGE 81).
Definition ScanSt3 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt2 c K st s j r7 r9) (pSHL 7 8 3).
Definition ScanSt4 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt3 c K st s j r7 r9) (pADD 7 7 5).
Definition ScanSt5 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt4 c K st s j r7 r9) (pLD 9 7 0).
Definition ScanSt6 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt5 c K st s j r7 r9) (pCMP 9 1).
Definition ScanSt7 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt6 c K st s j r7 r9) (pJMP pNE 79).
Definition ScanSt8 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt7 c K st s j r7 r9) (pADD 8 8 13).
Definition ScanSt9 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt8 c K st s j r7 r9) (pJMP pALWAYS 47).

Lemma ScanSt1_pc :
  forall c K st s j r7 r9, lp_pc (ScanSt1 c K st s j r7 r9) = 48.
Proof.
  intros. unfold ScanSt1. rewrite lp_exec_cmp_pc.
  rewrite (ScanSt_pc c K st s j r7 r9). reflexivity.
Qed.

Lemma ScanSt1_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (ScanSt1 c K st s j r7 r9) = 1.
Proof.
  intros c K st s j r7 r9 Hj. unfold ScanSt1.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 8)
           (lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 6))
    (N.ltb (lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 8)
           (lget_regN (lp_reg (ScanSt c K st s j r7 r9)) 6)) = 1).
  rewrite (ScanSt_regN8 c K st s j r7 r9).
  rewrite (ScanSt_regN_of_s30 c K st s j r7 r9 6
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  rewrite S30_regN6.
  assert (Hlt : (N.of_nat j < 184%N)%N).
  { apply N_lt_of_to_nat_lt. rewrite Nat2N.id. change (j < 184). exact Hj. }
  assert (Heqb : N.eqb (N.of_nat j) 184%N = false).
  { apply N.eqb_neq. intro Heq. rewrite Heq in Hlt.
    exact (N.lt_irrefl _ Hlt). }
  assert (Hltb : N.ltb (N.of_nat j) 184%N = true).
  { exact (proj2 (N.ltb_lt _ _) Hlt). }
  rewrite Heqb, Hltb. reflexivity.
Qed.

Lemma ScanSt2_pc :
  forall c K st s j r7 r9, j < 184 ->
    lp_pc (ScanSt2 c K st s j r7 r9) = 49.
Proof.
  intros. unfold ScanSt2. rewrite lp_exec_jmp_pc.
  rewrite (ScanSt1_pc c K st s j r7 r9).
  rewrite (ScanSt1_k c K st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanSt3_pc :
  forall c K st s j r7 r9, j < 184 ->
    lp_pc (ScanSt3 c K st s j r7 r9) = 50.
Proof.
  intros. unfold ScanSt3. rewrite lp_exec_shl_pc.
  rewrite (ScanSt2_pc c K st s j r7 r9 H). reflexivity.
Qed.

Lemma ScanSt4_pc :
  forall c K st s j r7 r9, j < 184 ->
    lp_pc (ScanSt4 c K st s j r7 r9) = 51.
Proof.
  intros. unfold ScanSt4. rewrite lp_exec_add_pc.
  rewrite (ScanSt3_pc c K st s j r7 r9 H). reflexivity.
Qed.

Lemma ScanSt5_pc :
  forall c K st s j r7 r9, j < 184 ->
    lp_pc (ScanSt5 c K st s j r7 r9) = 52.
Proof.
  intros. unfold ScanSt5. rewrite lp_exec_ld_pc.
  rewrite (ScanSt4_pc c K st s j r7 r9 H). reflexivity.
Qed.

Lemma ScanSt6_pc :
  forall c K st s j r7 r9, j < 184 ->
    lp_pc (ScanSt6 c K st s j r7 r9) = 53.
Proof.
  intros. unfold ScanSt6. rewrite lp_exec_cmp_pc.
  rewrite (ScanSt5_pc c K st s j r7 r9 H). reflexivity.
Qed.

Print Assumptions ScanSt1_k.
Print Assumptions ScanSt2_pc.
Print Assumptions ScanSt6_pc.

(** ** State-field load and comparison for the generalized scan *)

Lemma lp_exec_shl_regN_eq :
  forall L d a imm, d < List.length (lp_reg L) ->
    lget_regN (lp_reg (lp_exec L (pSHL d a imm))) d =
    shl32N (lget_regN (lp_reg L) a) (imm mod 32).
Proof.
  intros L d a imm Hlen.
  change (lget_regN (lset_word (lp_reg L) d
    (shl32N (lget_regN (lp_reg L) a) (imm mod 32))) d =
    shl32N (lget_regN (lp_reg L) a) (imm mod 32)).
  rewrite (lget_regN_lset_word_eq _ d _) by exact Hlen.
  reflexivity.
Qed.

Lemma ScanSt1_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt1 c K st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanSt1. rewrite lp_exec_cmp_regN.
  apply (ScanSt_regN8 c K st s j r7 r9).
Qed.

Lemma ScanSt2_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt2 c K st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanSt2. rewrite lp_exec_jmp_regN.
  apply (ScanSt1_regN8 c K st s j r7 r9).
Qed.

Lemma ScanSt1_regN5 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt1 c K st s j r7 r9)) 5 =
    lget_regN (lp_reg (S30 c K)) 5.
Proof.
  intros. unfold ScanSt1. rewrite lp_exec_cmp_regN.
  apply (ScanSt_regN_of_s30 c K st s j r7 r9 5
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
Qed.

Lemma ScanSt2_regN5 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt2 c K st s j r7 r9)) 5 =
    lget_regN (lp_reg (S30 c K)) 5.
Proof.
  intros. unfold ScanSt2. rewrite lp_exec_jmp_regN.
  apply (ScanSt1_regN5 c K st s j r7 r9).
Qed.

Lemma ScanSt2_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt2 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt2. rewrite lp_exec_reg_length.
  unfold ScanSt1. rewrite lp_exec_reg_length.
  apply (ScanSt_length c K st s j r7 r9).
Qed.

Lemma ScanSt3_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt3 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt3. rewrite lp_exec_reg_length.
  apply (ScanSt2_length c K st s j r7 r9).
Qed.

Lemma ScanSt3_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt3 c K st s j r7 r9)) 7 =
    shl32N (N.of_nat j) 3.
Proof.
  intros. unfold ScanSt3.
  rewrite (lp_exec_shl_regN_eq (ScanSt2 c K st s j r7 r9) 7 8 3)
    by (rewrite ScanSt2_length; lia).
  rewrite (ScanSt2_regN8 c K st s j r7 r9). reflexivity.
Qed.

Lemma ScanSt3_regN5 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt3 c K st s j r7 r9)) 5 = 104%N.
Proof.
  intros. unfold ScanSt3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 5) by lia.
  rewrite (ScanSt2_regN5 c K st s j r7 r9).
  apply (S30_regN5 c K).
Qed.

Lemma ScanSt4_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanSt4.
  rewrite (lp_exec_add_regN_eq (ScanSt3 c K st s j r7 r9) 7 7 5)
    by (rewrite ScanSt3_length; lia).
  rewrite (ScanSt3_regN7 c K st s j r7 r9).
  rewrite (ScanSt3_regN5 c K st s j r7 r9). reflexivity.
Qed.

Lemma ScanSt4_reg7 :
  forall c K st s j r7 r9, j < 184 ->
    lget_reg (lp_reg (ScanSt4 c K st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (ScanSt4_regN7 c K st s j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j H). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j H). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_184. exact H.
Qed.

Lemma ScanSt4_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt4 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt4. rewrite lp_exec_reg_length.
  apply (ScanSt3_length c K st s j r7 r9).
Qed.

Lemma ScanSt5_regN9 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanSt5.
  rewrite (lp_exec_ld_regN_eq (ScanSt4 c K st s j r7 r9) 9 7 0)
    by (rewrite ScanSt4_length; lia).
  rewrite (ScanSt4_reg7 c K st s j r7 r9 H).
  replace (j * 8 + 104 + 0)
    with (fixture_table_base + 8*j) by (unfold fixture_table_base; lia).
  apply (scan_table_state_word c K j H).
Qed.

Lemma ScanSt5_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanSt5.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 1) by lia.
  unfold ScanSt4.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 1) by lia.
  unfold ScanSt3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 1) by lia.
  unfold ScanSt2.
  rewrite lp_exec_jmp_regN.
  unfold ScanSt1.
  rewrite lp_exec_cmp_regN.
  apply (ScanSt_regN1 c K st s j r7 r9).
Qed.

Lemma ScanSt6_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (ScanSt6 c K st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j / 8)) (N.of_nat st))
      (N.ltb (N.of_nat (j / 8)) (N.of_nat st)).
Proof.
  intros. unfold ScanSt6. rewrite lp_exec_cmp_k.
  rewrite (ScanSt5_regN9 c K st s j r7 r9 H).
  rewrite (ScanSt5_regN1 c K st s j r7 r9). reflexivity.
Qed.

Lemma ScanSt6_k_neq2 :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_k (ScanSt6 c K st s j r7 r9) <> 2.
Proof.
  intros c K st s j r7 r9 Hj Hne Hk.
  rewrite (ScanSt6_k c K st s j r7 r9 Hj) in Hk.
  destruct (N.eqb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E;
    destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2;
    cbn in Hk; try discriminate.
  apply N.eqb_eq in E.
  apply (f_equal N.to_nat) in E.
  rewrite Nat2N.id in E. rewrite Nat2N.id in E.
  exact (Hne E).
Qed.

Print Assumptions ScanSt5_regN9.
Print Assumptions ScanSt6_k.
Print Assumptions ScanSt6_k_neq2.

(** ** State-mismatch return pcs *)

Lemma pack_k_lt4 :
  forall zf lf, pack_k zf lf < 4.
Proof. intros [] []; cbn; lia. Qed.

Lemma pred_passes_pALWAYS_lt4 :
  forall k, k < 4 -> pred_passes (pred_nat pALWAYS) k = true.
Proof.
  intros k Hk. destruct k as [|[|[|[|k]]]]; reflexivity || lia.
Qed.

Lemma lp_k_ScanSt8_lt4 :
  forall c K st s j r7 r9,
    lp_k (ScanSt8 c K st s j r7 r9) < 4.
Proof.
  intros. unfold ScanSt8. rewrite lp_exec_add_k.
  apply pack_k_lt4.
Qed.

Lemma ScanSt7_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_pc (ScanSt7 c K st s j r7 r9) = 79.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  unfold ScanSt7. rewrite lp_exec_jmp_pc.
  rewrite (ScanSt6_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt6_k c K st s j r7 r9 Hj).
  destruct (N.eqb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E.
  - apply N.eqb_eq in E.
    apply (f_equal N.to_nat) in E.
    rewrite Nat2N.id in E. rewrite Nat2N.id in E.
    exfalso. exact (Hne E).
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st));
      reflexivity.
Qed.

Lemma ScanSt8_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_pc (ScanSt8 c K st s j r7 r9) = 80.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  unfold ScanSt8. rewrite lp_exec_add_pc.
  rewrite (ScanSt7_pc c K st s j r7 r9 Hj Hne). reflexivity.
Qed.

Lemma ScanSt9_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_pc (ScanSt9 c K st s j r7 r9) = 47.
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_jmp_pc.
  rewrite pred_passes_pALWAYS_lt4
    by (apply lp_k_ScanSt8_lt4).
  reflexivity.
Qed.

Print Assumptions ScanSt7_pc.
Print Assumptions ScanSt8_pc.
Print Assumptions ScanSt9_pc.

(** ** Register values on the state-mismatch return path *)

Lemma ScanSt5_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt5 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt5. rewrite lp_exec_reg_length.
  apply (ScanSt4_length c K st s j r7 r9).
Qed.

Lemma ScanSt6_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt6 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt6. rewrite lp_exec_reg_length.
  apply (ScanSt5_length c K st s j r7 r9).
Qed.

Lemma ScanSt7_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt7 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt7. rewrite lp_exec_reg_length.
  apply (ScanSt6_length c K st s j r7 r9).
Qed.

Lemma ScanSt8_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt8 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt8. rewrite lp_exec_reg_length.
  apply (ScanSt7_length c K st s j r7 r9).
Qed.

Lemma ScanSt9_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt9 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_reg_length.
  apply (ScanSt8_length c K st s j r7 r9).
Qed.

Lemma ScanSt7_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3,
    ScanSt2, ScanSt1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 8) by lia.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 8) by lia.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 8) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanSt_regN8 c K st s j r7 r9).
Qed.

Lemma ScanSt7_regN9 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanSt7, ScanSt6.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanSt5_regN9 c K st s j r7 r9 H).
Qed.

Lemma ScanSt7_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanSt7, ScanSt6.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanSt5_regN1 c K st s j r7 r9).
Qed.

Lemma ScanSt7_regN4 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3,
    ScanSt2, ScanSt1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 4) by lia.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 4) by lia.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 4) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanSt_regN4 c K st s j r7 r9).
Qed.

Lemma ScanSt7_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 7) by lia.
  apply (ScanSt4_regN7 c K st s j r7 r9).
Qed.

Lemma ScanSt7_regN13 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3,
    ScanSt2, ScanSt1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 13) by lia.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 13) by lia.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 13) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (ScanSt_regN_of_s30 c K st s j r7 r9 13
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  apply (S30_regN13 c K).
Qed.

Lemma scan_succ_lt_two32N_184 :
  forall j, j < 184 ->
    (N.add (N.of_nat j) (N.of_nat 1) < two32)%N.
Proof.
  intros j Hj. apply N_lt_two32_of_nat.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id.
  change (j + 1 < 2 ^ 32).
  apply scan_lt_2048_lt_two32. lia.
Qed.

Lemma scan_succ_lt_two32_184 :
  forall j, j < 184 -> j + 1 < 2 ^ 32.
Proof.
  intros j Hj. apply scan_lt_2048_lt_two32. lia.
Qed.

Lemma scan_mod32N_succ_184 :
  forall j, j < 184 ->
    mod32N (N.add (N.of_nat j) (N.of_nat 1)) = N.of_nat (j + 1).
Proof.
  intros j Hj.
  pose proof (scan_succ_lt_two32N_184 j Hj) as Hs.
  unfold mod32N.
  rewrite (N_land_mask_small _ Hs).
  apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id, Nat2N.id.
  reflexivity.
Qed.

Lemma ScanSt8_regN8 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (ScanSt8 c K st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanSt8.
  rewrite (lp_exec_add_regN_eq (ScanSt7 c K st s j r7 r9) 8 8 13)
    by (rewrite ScanSt7_length; lia).
  rewrite (ScanSt7_regN8 c K st s j r7 r9).
  rewrite (ScanSt7_regN13 c K st s j r7 r9).
  apply (scan_mod32N_succ_184 j H).
Qed.

Lemma ScanSt9_regN8 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (ScanSt9 c K st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_jmp_regN.
  apply (ScanSt8_regN8 c K st s j r7 r9 H).
Qed.

Print Assumptions ScanSt7_regN7.
Print Assumptions ScanSt7_regN9.
Print Assumptions ScanSt8_regN8.
Print Assumptions ScanSt9_regN8.
(** ** Register preservation across the mismatch return *)

Lemma ScanSt8_regN_neq :
  forall c K st s j r7 r9 i, i <> 8 ->
    lget_regN (lp_reg (ScanSt8 c K st s j r7 r9)) i =
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) i.
Proof.
  intros. unfold ScanSt8.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 i) by exact H.
  reflexivity.
Qed.

Lemma ScanSt9_regN :
  forall c K st s j r7 r9 i,
    lget_regN (lp_reg (ScanSt9 c K st s j r7 r9)) i =
    lget_regN (lp_reg (ScanSt8 c K st s j r7 r9)) i.
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_jmp_regN. reflexivity.
Qed.

Lemma ScanSt7_regN_of_s30 :
  forall c K st s j r7 r9 i,
    i <> 7 -> i <> 9 -> i <> 8 -> i <> 1 -> i <> 4 ->
    lget_regN (lp_reg (ScanSt7 c K st s j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros c K st s j r7 r9 i H7 H9 H8 H1 H4.
  unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3, ScanSt2, ScanSt1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 9 7 0 i) by exact H9.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 i) by exact H7.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 i) by exact H7.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanSt_regN_of_s30 c K st s j r7 r9 i).
  - exact H4. - exact H1. - exact H8. - exact H9. - exact H7.
Qed.

Print Assumptions ScanSt9_regN.
Print Assumptions ScanSt7_regN_of_s30.
(** ** The index increment leaves k = 0 *)

Lemma scan_add_k_zero_184 :
  forall j, j < 184 ->
    pack_k
      (N.eqb (mod32N (N.add (N.of_nat j) (N.of_nat 1))) 0%N)
      (N.leb two32 (N.add (N.of_nat j) (N.of_nat 1))) = 0.
Proof.
  intros j Hj.
  rewrite (scan_mod32N_succ_184 j Hj).
  assert (Hle : N.leb two32 (N.add (N.of_nat j) (N.of_nat 1)) = false).
  { apply (proj2 (N.leb_gt two32
      (N.add (N.of_nat j) (N.of_nat 1)))).
    exact (scan_succ_lt_two32N_184 j Hj). }
  rewrite Hle.
  assert (Heq : N.eqb (N.of_nat (j + 1)) 0%N = false).
  { apply N.eqb_neq. intro H0.
    apply (f_equal N.to_nat) in H0.
    rewrite Nat2N.id in H0. cbn in H0. lia. }
  rewrite Heq.
  reflexivity.
Qed.

Lemma ScanSt9_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (ScanSt9 c K st s j r7 r9) = 0.
Proof.
  intros. unfold ScanSt9, ScanSt8.
  rewrite lp_exec_jmp_k, lp_exec_add_k.
  rewrite (ScanSt7_regN8 c K st s j r7 r9).
  rewrite (ScanSt7_regN13 c K st s j r7 r9).
  apply (scan_add_k_zero_184 j H).
Qed.

Print Assumptions scan_add_k_zero_184.
Print Assumptions ScanSt9_k.
(** ** The mismatch return is the next generalized scan head *)

Lemma ScanSt_out :
  forall c K st s j r7 r9,
    lp_out (ScanSt c K st s j r7 r9) = lp_out (S30 c K).
Proof. intros. reflexivity. Qed.

Lemma ScanSt9_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt9 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_jmp_halted.
  unfold ScanSt8. rewrite lp_exec_add_halted.
  unfold ScanSt7. rewrite lp_exec_jmp_halted.
  unfold ScanSt6. rewrite lp_exec_cmp_halted.
  unfold ScanSt5. rewrite lp_exec_ld_halted.
  unfold ScanSt4. rewrite lp_exec_add_halted.
  unfold ScanSt3. rewrite lp_exec_shl_halted.
  unfold ScanSt2. rewrite lp_exec_jmp_halted.
  unfold ScanSt1. rewrite lp_exec_cmp_halted.
  unfold ScanSt. apply (S30_halted c K).
Qed.

Lemma ScanSt9_mem :
  forall c K st s j r7 r9,
    lp_mem (ScanSt9 c K st s j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold ScanSt9. rewrite literal_lp_mem_pJMP.
  unfold ScanSt8. rewrite literal_lp_mem_pADD.
  unfold ScanSt7. rewrite literal_lp_mem_pJMP.
  unfold ScanSt6. rewrite literal_lp_mem_pCMP.
  unfold ScanSt5. rewrite literal_lp_mem_pLD.
  unfold ScanSt4. rewrite literal_lp_mem_pADD.
  unfold ScanSt3. rewrite literal_lp_mem_pSHL.
  unfold ScanSt2. rewrite literal_lp_mem_pJMP.
  unfold ScanSt1. rewrite literal_lp_mem_pCMP.
  unfold ScanSt. reflexivity.
Qed.

Lemma ScanSt9_out :
  forall c K st s j r7 r9,
    lp_out (ScanSt9 c K st s j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold ScanSt9. rewrite lp_exec_jmp_out.
  unfold ScanSt8. rewrite lp_exec_add_out.
  unfold ScanSt7. rewrite lp_exec_jmp_out.
  unfold ScanSt6. rewrite lp_exec_cmp_out.
  unfold ScanSt5. rewrite lp_exec_ld_out.
  unfold ScanSt4. rewrite lp_exec_add_out.
  unfold ScanSt3. rewrite lp_exec_shl_out.
  unfold ScanSt2. rewrite lp_exec_jmp_out.
  unfold ScanSt1. rewrite lp_exec_cmp_out.
  unfold ScanSt. reflexivity.
Qed.

Lemma ScanSt9_eq_ScanSt_succ :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    ScanSt9 c K st s j r7 r9 =
    ScanSt c K st s (j + 1)
      (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
      (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9).
Proof.
  intros c K st s j r7 r9 Hj Hne.
  apply lp_state_eq.
  - rewrite (ScanSt9_pc c K st s j r7 r9 Hj Hne).
    rewrite (ScanSt_pc c K st s (j+1)
      (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
      (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
    reflexivity.
  - apply reg_ext.
    + rewrite ScanSt9_length, ScanSt_length. reflexivity.
    + intro i.
      destruct (Nat.eq_dec i 7) as [-> | Hi7].
      * rewrite (ScanSt9_regN c K st s j r7 r9 7).
        rewrite (ScanSt8_regN_neq c K st s j r7 r9 7) by lia.
        rewrite (ScanSt7_regN7 c K st s j r7 r9).
        rewrite (ScanSt_regN7 c K st s (j+1)
          (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
          (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
        rewrite (ScanSt4_regN7 c K st s j r7 r9). reflexivity.
      * destruct (Nat.eq_dec i 9) as [-> | Hi9].
        -- rewrite (ScanSt9_regN c K st s j r7 r9 9).
           rewrite (ScanSt8_regN_neq c K st s j r7 r9 9) by lia.
           rewrite (ScanSt7_regN9 c K st s j r7 r9 Hj).
           rewrite (ScanSt_regN9 c K st s (j+1)
             (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
             (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
           rewrite (ScanSt5_regN9 c K st s j r7 r9 Hj). reflexivity.
        -- destruct (Nat.eq_dec i 8) as [-> | Hi8].
           ++ rewrite (ScanSt9_regN8 c K st s j r7 r9 Hj).
              rewrite (ScanSt_regN8 c K st s (j+1)
                (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
                (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
              reflexivity.
           ++ destruct (Nat.eq_dec i 1) as [-> | Hi1].
              ** rewrite (ScanSt9_regN c K st s j r7 r9 1).
                 rewrite (ScanSt8_regN_neq c K st s j r7 r9 1) by lia.
                 rewrite (ScanSt7_regN1 c K st s j r7 r9).
                 rewrite (ScanSt_regN1 c K st s (j+1)
                   (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
                   (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
                 reflexivity.
              ** destruct (Nat.eq_dec i 4) as [-> | Hi4].
                 --- rewrite (ScanSt9_regN c K st s j r7 r9 4).
                     rewrite (ScanSt8_regN_neq c K st s j r7 r9 4) by lia.
                     rewrite (ScanSt7_regN4 c K st s j r7 r9).
                     rewrite (ScanSt_regN4 c K st s (j+1)
                       (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
                       (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9)).
                     reflexivity.
                 --- rewrite (ScanSt9_regN c K st s j r7 r9 i).
                     rewrite (ScanSt8_regN_neq c K st s j r7 r9 i) by lia.
                     rewrite (ScanSt7_regN_of_s30 c K st s j r7 r9 i
                       Hi7 Hi9 Hi8 Hi1 Hi4).
                     rewrite (ScanSt_regN_of_s30 c K st s (j+1)
                       (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
                       (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9) i
                       Hi4 Hi1 Hi8 Hi9 Hi7).
                     reflexivity.
  - rewrite ScanSt9_mem, ScanSt_mem. reflexivity.
  - rewrite (ScanSt9_k c K st s j r7 r9 Hj), ScanSt_k. reflexivity.
  - rewrite ScanSt9_halted, ScanSt_halted. reflexivity.
  - rewrite ScanSt9_out, ScanSt_out. reflexivity.
Qed.

Print Assumptions ScanSt9_eq_ScanSt_succ.
(** ** Structural chain of the mismatch return *)

Lemma ScanSt1_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (ScanSt1 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanSt1. rewrite lp_exec_reg_length.
  apply (ScanSt_length c K st s j r7 r9).
Qed.

Lemma ScanSt1_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt1 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt1. rewrite literal_lp_mem_pCMP.
  apply (ScanSt_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt1_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt1 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt1. rewrite lp_exec_cmp_halted.
  apply (ScanSt_halted c K st s j r7 r9).
Qed.

Lemma ScanSt1_step :
  forall c K st s j r7 r9,
    lp_step (ScanSt c K st s j r7 r9) = ScanSt1 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9. unfold lp_step, ScanSt1.
  rewrite (ScanSt_pc c K st s j r7 r9).
  rewrite (ScanSt_decode c K st s j r7 r9 47) by lia.
  reflexivity.
Qed.

Lemma ScanSt2_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt2 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt2. rewrite literal_lp_mem_pJMP.
  apply (ScanSt1_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt2_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt2 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt2. rewrite lp_exec_jmp_halted.
  apply (ScanSt1_halted c K st s j r7 r9).
Qed.

Lemma ScanSt2_step :
  forall c K st s j r7 r9,
    lp_step (ScanSt1 c K st s j r7 r9) = ScanSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9. unfold lp_step, ScanSt2.
  rewrite (ScanSt1_pc c K st s j r7 r9).
  rewrite (ScanSt1_decode c K st s j r7 r9 48) by lia.
  reflexivity.
Qed.

Lemma ScanSt3_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt3 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt3. rewrite literal_lp_mem_pSHL.
  apply (ScanSt2_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt3_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt3 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt3. rewrite lp_exec_shl_halted.
  apply (ScanSt2_halted c K st s j r7 r9).
Qed.

Lemma ScanSt3_step :
  forall c K st s j r7 r9, j < 184 ->
    lp_step (ScanSt2 c K st s j r7 r9) = ScanSt3 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj. unfold lp_step, ScanSt3.
  rewrite (ScanSt2_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt2_decode c K st s j r7 r9 49) by lia.
  reflexivity.
Qed.

Lemma ScanSt4_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt4 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt4. rewrite literal_lp_mem_pADD.
  apply (ScanSt3_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt4_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt4 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt4. rewrite lp_exec_add_halted.
  apply (ScanSt3_halted c K st s j r7 r9).
Qed.

Lemma ScanSt4_step :
  forall c K st s j r7 r9, j < 184 ->
    lp_step (ScanSt3 c K st s j r7 r9) = ScanSt4 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj. unfold lp_step, ScanSt4.
  rewrite (ScanSt3_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt3_decode c K st s j r7 r9 50) by lia.
  reflexivity.
Qed.

Lemma ScanSt5_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt5 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt5. rewrite literal_lp_mem_pLD.
  apply (ScanSt4_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt5_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt5 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt5. rewrite lp_exec_ld_halted.
  apply (ScanSt4_halted c K st s j r7 r9).
Qed.

Lemma ScanSt5_step :
  forall c K st s j r7 r9, j < 184 ->
    lp_step (ScanSt4 c K st s j r7 r9) = ScanSt5 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj. unfold lp_step, ScanSt5.
  rewrite (ScanSt4_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt4_decode c K st s j r7 r9 51) by lia.
  reflexivity.
Qed.

Lemma ScanSt6_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt6 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt6. rewrite literal_lp_mem_pCMP.
  apply (ScanSt5_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt6_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt6 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt6. rewrite lp_exec_cmp_halted.
  apply (ScanSt5_halted c K st s j r7 r9).
Qed.

Lemma ScanSt6_step :
  forall c K st s j r7 r9, j < 184 ->
    lp_step (ScanSt5 c K st s j r7 r9) = ScanSt6 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj. unfold lp_step, ScanSt6.
  rewrite (ScanSt5_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt5_decode c K st s j r7 r9 52) by lia.
  reflexivity.
Qed.

Lemma ScanSt7_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt7 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt7. rewrite literal_lp_mem_pJMP.
  apply (ScanSt6_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt7_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt7 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt7. rewrite lp_exec_jmp_halted.
  apply (ScanSt6_halted c K st s j r7 r9).
Qed.

Lemma ScanSt7_step :
  forall c K st s j r7 r9, j < 184 ->
    lp_step (ScanSt6 c K st s j r7 r9) = ScanSt7 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj. unfold lp_step, ScanSt7.
  rewrite (ScanSt6_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt6_decode c K st s j r7 r9 53) by lia.
  reflexivity.
Qed.

Lemma ScanSt8_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt8 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt8. rewrite literal_lp_mem_pADD.
  apply (ScanSt7_decode c K st s j r7 r9 pc H).
Qed.

Lemma ScanSt8_halted :
  forall c K st s j r7 r9,
    lp_halted (ScanSt8 c K st s j r7 r9) = false.
Proof.
  intros. unfold ScanSt8. rewrite lp_exec_add_halted.
  apply (ScanSt7_halted c K st s j r7 r9).
Qed.

Lemma ScanSt8_step :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_step (ScanSt7 c K st s j r7 r9) = ScanSt8 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Hne. unfold lp_step, ScanSt8.
  rewrite (ScanSt7_pc c K st s j r7 r9 Hj Hne).
  rewrite (ScanSt7_decode c K st s j r7 r9 79) by lia.
  reflexivity.
Qed.

Lemma ScanSt9_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (ScanSt9 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold ScanSt9. rewrite literal_lp_mem_pJMP.
  apply (ScanSt8_decode c K st s j r7 r9 pc H).
Qed.



Lemma ScanSt9_step :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_step (ScanSt8 c K st s j r7 r9) = ScanSt9 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Hne. unfold lp_step, ScanSt9.
  rewrite (ScanSt8_pc c K st s j r7 r9 Hj Hne).
  rewrite (ScanSt8_decode c K st s j r7 r9 80) by lia.
  reflexivity.
Qed.

Lemma ScanSt_run_nine_mismatch :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run 9 (ScanSt c K st s j r7 r9) =
    ScanSt9 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Hne.

  rewrite (lp_run_succ 8 (ScanSt c K st s j r7 r9) (ScanSt_halted c K st s j r7 r9)).
  rewrite (ScanSt1_step c K st s j r7 r9).

  rewrite (lp_run_succ 7 (ScanSt1 c K st s j r7 r9) (ScanSt1_halted c K st s j r7 r9)).
  rewrite (ScanSt2_step c K st s j r7 r9).

  rewrite (lp_run_succ 6 (ScanSt2 c K st s j r7 r9) (ScanSt2_halted c K st s j r7 r9)).
  rewrite (ScanSt3_step c K st s j r7 r9 Hj).

  rewrite (lp_run_succ 5 (ScanSt3 c K st s j r7 r9) (ScanSt3_halted c K st s j r7 r9)).
  rewrite (ScanSt4_step c K st s j r7 r9 Hj).

  rewrite (lp_run_succ 4 (ScanSt4 c K st s j r7 r9) (ScanSt4_halted c K st s j r7 r9)).
  rewrite (ScanSt5_step c K st s j r7 r9 Hj).

  rewrite (lp_run_succ 3 (ScanSt5 c K st s j r7 r9) (ScanSt5_halted c K st s j r7 r9)).
  rewrite (ScanSt6_step c K st s j r7 r9 Hj).

  rewrite (lp_run_succ 2 (ScanSt6 c K st s j r7 r9) (ScanSt6_halted c K st s j r7 r9)).
  rewrite (ScanSt7_step c K st s j r7 r9 Hj).

  rewrite (lp_run_succ 1 (ScanSt7 c K st s j r7 r9) (ScanSt7_halted c K st s j r7 r9)).
  rewrite (ScanSt8_step c K st s j r7 r9 Hj Hne).

  rewrite (lp_run_succ 0 (ScanSt8 c K st s j r7 r9) (ScanSt8_halted c K st s j r7 r9)).
  rewrite (ScanSt9_step c K st s j r7 r9 Hj Hne).

  reflexivity.
Qed.

Lemma ScanSt_cycle_run_mismatch :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    exists r7' r9',
      lp_run 9 (ScanSt c K st s j r7 r9) =
      ScanSt c K st s (j + 1) r7' r9'.
Proof.
  intros. exists
    (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7),
    (lget_regN (lp_reg (ScanSt5 c K st s j r7 r9)) 9).
  rewrite (ScanSt_run_nine_mismatch c K st s j r7 r9 H H0).
  apply (ScanSt9_eq_ScanSt_succ c K st s j r7 r9 H H0).
Qed.

Print Assumptions ScanSt_run_nine_mismatch.
Print Assumptions ScanSt_cycle_run_mismatch.
(** ** One-step safety for the mismatch cycle *)

Lemma LPInstrSide_shl_184 :
  forall L d a imm,
    d < 16 -> d <> 15 -> a < 16 -> imm < 32 ->
    N.to_nat (lget_regN (lp_reg L) a) * 2 ^ imm < 2 ^ 32 ->
    LPInstrSide L (pSHL d a imm).
Proof. intros. unfold LPInstrSide. repeat split; assumption. Qed.

Lemma ScanSt6_k_ne3 :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (ScanSt6 c K st s j r7 r9) <> 3.
Proof.
  intros c K st s j r7 r9 Hj Hk.
  rewrite (ScanSt6_k c K st s j r7 r9 Hj) in Hk.
  destruct (N.eqb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2;
      cbn in Hk.
    + apply N.eqb_eq in E.
      apply (proj1 (N.ltb_lt (N.of_nat (j / 8)) (N.of_nat st))) in E2.
      rewrite E in E2. exact (N.lt_irrefl _ E2).
    + discriminate Hk.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st));
      cbn in Hk; discriminate Hk.
Qed.

Lemma ScanSt8_k_zero :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (ScanSt8 c K st s j r7 r9) = 0.
Proof.
  intros. unfold ScanSt8. rewrite lp_exec_add_k.
  rewrite (ScanSt7_regN8 c K st s j r7 r9).
  rewrite (ScanSt7_regN13 c K st s j r7 r9).
  apply (scan_add_k_zero_184 j H).
Qed.

Lemma ScanSt1_safe :
  forall c K st s j r7 r9,
    lp_run_safe 1 (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9.
  eapply lp_run_safe_one_step.
  - apply (ScanSt_halted c K st s j r7 r9).
  - rewrite (ScanSt_pc c K st s j r7 r9).
    rewrite (ScanSt_decode c K st s j r7 r9 47) by lia. reflexivity.
  - rewrite (ScanSt_pc c K st s j r7 r9). reflexivity.

  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanSt2_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt1 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt1_halted c K st s j r7 r9).
  - rewrite (ScanSt1_pc c K st s j r7 r9).
    rewrite (ScanSt1_decode c K st s j r7 r9 48) by lia. reflexivity.
  - rewrite (ScanSt1_pc c K st s j r7 r9). reflexivity.

  - apply LPInstrSide_jmp.
    rewrite (ScanSt1_k c K st s j r7 r9 Hj). lia.
Qed.

Lemma ScanSt3_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt2 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt2_halted c K st s j r7 r9).
  - rewrite (ScanSt2_pc c K st s j r7 r9 Hj).
    rewrite (ScanSt2_decode c K st s j r7 r9 49) by lia. reflexivity.
  - rewrite (ScanSt2_pc c K st s j r7 r9 Hj). reflexivity.

  - apply LPInstrSide_shl_184; [lia|lia|lia|lia|].
    rewrite (ScanSt2_regN8 c K st s j r7 r9).
    change (N.to_nat (N.of_nat j) * 2 ^ 3 < 2 ^ 32).
    rewrite Nat2N.id.
    change (j * 8 < 2 ^ 32).
    apply (scan_mul8_lt_two32_184 j Hj).
Qed.

Lemma ScanSt4_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt3 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt3_halted c K st s j r7 r9).
  - rewrite (ScanSt3_pc c K st s j r7 r9 Hj).
    rewrite (ScanSt3_decode c K st s j r7 r9 50) by lia. reflexivity.
  - rewrite (ScanSt3_pc c K st s j r7 r9 Hj). reflexivity.

  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanSt3_regN7 c K st s j r7 r9).
    rewrite (ScanSt3_regN5 c K st s j r7 r9).
    change (N.to_nat (shl32N (N.of_nat j) 3) + N.to_nat 104%N < 2 ^ 32).
    rewrite (scan_to_nat_shl_184 j Hj).
    change (j * 8 + 104 < 2 ^ 32).
    apply (scan_add104_lt_two32_184 j Hj).
Qed.

Lemma ScanSt5_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt4 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt4_halted c K st s j r7 r9).
  - rewrite (ScanSt4_pc c K st s j r7 r9 Hj).
    rewrite (ScanSt4_decode c K st s j r7 r9 51) by lia. reflexivity.
  - rewrite (ScanSt4_pc c K st s j r7 r9 Hj). reflexivity.

  - apply LPInstrSide_ld; lia.
Qed.

Lemma ScanSt6_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt5 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt5_halted c K st s j r7 r9).
  - rewrite (ScanSt5_pc c K st s j r7 r9 Hj).
    rewrite (ScanSt5_decode c K st s j r7 r9 52) by lia. reflexivity.
  - rewrite (ScanSt5_pc c K st s j r7 r9 Hj). reflexivity.

  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanSt7_safe :
  forall c K st s j r7 r9, j < 184 ->
    lp_run_safe 1 (ScanSt6 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj.
  eapply lp_run_safe_one_step.
  - apply (ScanSt6_halted c K st s j r7 r9).
  - rewrite (ScanSt6_pc c K st s j r7 r9 Hj).
    rewrite (ScanSt6_decode c K st s j r7 r9 53) by lia. reflexivity.
  - rewrite (ScanSt6_pc c K st s j r7 r9 Hj). reflexivity.

  - apply LPInstrSide_jmp.
    exact (ScanSt6_k_ne3 c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt8_safe :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run_safe 1 (ScanSt7 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  eapply lp_run_safe_one_step.
  - apply (ScanSt7_halted c K st s j r7 r9).
  - rewrite (ScanSt7_pc c K st s j r7 r9 Hj Hne).
    rewrite (ScanSt7_decode c K st s j r7 r9 79) by lia. reflexivity.
  - rewrite (ScanSt7_pc c K st s j r7 r9 Hj Hne). reflexivity.

  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanSt7_regN8 c K st s j r7 r9).
    rewrite (ScanSt7_regN13 c K st s j r7 r9).
    change (N.to_nat (N.of_nat j) + N.to_nat 1%N < 2 ^ 32).
    rewrite Nat2N.id.
    change (j + 1 < 2 ^ 32).
    apply scan_lt_2048_lt_two32. lia.
Qed.

Lemma ScanSt9_safe :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run_safe 1 (ScanSt8 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  eapply lp_run_safe_one_step.
  - apply (ScanSt8_halted c K st s j r7 r9).
  - rewrite (ScanSt8_pc c K st s j r7 r9 Hj Hne).
    rewrite (ScanSt8_decode c K st s j r7 r9 80) by lia. reflexivity.
  - rewrite (ScanSt8_pc c K st s j r7 r9 Hj Hne). reflexivity.

  - apply LPInstrSide_jmp.
    rewrite (ScanSt8_k_zero c K st s j r7 r9 Hj). lia.
Qed.
Lemma ScanSt1_run :
  forall c K st s j r7 r9,
    lp_run 1 (ScanSt c K st s j r7 r9) = ScanSt1 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9.
  rewrite (lp_run_succ 0 (ScanSt c K st s j r7 r9)
    (ScanSt_halted c K st s j r7 r9)).
  change (lp_step (ScanSt c K st s j r7 r9) =
          ScanSt1 c K st s j r7 r9).
  apply (ScanSt1_step c K st s j r7 r9).
Qed.

Lemma ScanSt2_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt1 c K st s j r7 r9) = ScanSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt1 c K st s j r7 r9)
    (ScanSt1_halted c K st s j r7 r9)).
  change (lp_step (ScanSt1 c K st s j r7 r9) =
          ScanSt2 c K st s j r7 r9).
  apply (ScanSt2_step c K st s j r7 r9).
Qed.

Lemma ScanSt3_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt2 c K st s j r7 r9) = ScanSt3 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt2 c K st s j r7 r9)
    (ScanSt2_halted c K st s j r7 r9)).
  change (lp_step (ScanSt2 c K st s j r7 r9) =
          ScanSt3 c K st s j r7 r9).
  apply (ScanSt3_step c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt4_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt3 c K st s j r7 r9) = ScanSt4 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt3 c K st s j r7 r9)
    (ScanSt3_halted c K st s j r7 r9)).
  change (lp_step (ScanSt3 c K st s j r7 r9) =
          ScanSt4 c K st s j r7 r9).
  apply (ScanSt4_step c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt5_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt4 c K st s j r7 r9) = ScanSt5 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt4 c K st s j r7 r9)
    (ScanSt4_halted c K st s j r7 r9)).
  change (lp_step (ScanSt4 c K st s j r7 r9) =
          ScanSt5 c K st s j r7 r9).
  apply (ScanSt5_step c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt6_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt5 c K st s j r7 r9) = ScanSt6 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt5 c K st s j r7 r9)
    (ScanSt5_halted c K st s j r7 r9)).
  change (lp_step (ScanSt5 c K st s j r7 r9) =
          ScanSt6 c K st s j r7 r9).
  apply (ScanSt6_step c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt7_run :
  forall c K st s j r7 r9, j < 184 ->
    lp_run 1 (ScanSt6 c K st s j r7 r9) = ScanSt7 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj.
  rewrite (lp_run_succ 0 (ScanSt6 c K st s j r7 r9)
    (ScanSt6_halted c K st s j r7 r9)).
  change (lp_step (ScanSt6 c K st s j r7 r9) =
          ScanSt7 c K st s j r7 r9).
  apply (ScanSt7_step c K st s j r7 r9 Hj).
Qed.

Lemma ScanSt8_run :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run 1 (ScanSt7 c K st s j r7 r9) = ScanSt8 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  rewrite (lp_run_succ 0 (ScanSt7 c K st s j r7 r9)
    (ScanSt7_halted c K st s j r7 r9)).
  change (lp_step (ScanSt7 c K st s j r7 r9) =
          ScanSt8 c K st s j r7 r9).
  apply (ScanSt8_step c K st s j r7 r9 Hj Hne).
Qed.

Lemma ScanSt9_run :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run 1 (ScanSt8 c K st s j r7 r9) = ScanSt9 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  rewrite (lp_run_succ 0 (ScanSt8 c K st s j r7 r9)
    (ScanSt8_halted c K st s j r7 r9)).
  change (lp_step (ScanSt8 c K st s j r7 r9) =
          ScanSt9 c K st s j r7 r9).
  apply (ScanSt9_step c K st s j r7 r9 Hj Hne).
Qed.
Lemma ScanSt_safe_nine_mismatch :
  forall c K st s j r7 r9, j < 184 -> j / 8 <> st ->
    lp_run_safe 9 (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Hne.
  change (lp_run_safe (1 + 8) (ScanSt c K st s j r7 r9) fixture_prog_full).

  eapply lp_run_safe_append with (a := 1) (b := 8).
  - apply (ScanSt1_safe c K st s j r7 r9).
  - rewrite (ScanSt1_run c K st s j r7 r9).
    change (lp_run_safe (1 + 7) (ScanSt1 c K st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 7).
    + apply (ScanSt2_safe c K st s j r7 r9 Hj).
    + rewrite (ScanSt2_run c K st s j r7 r9 Hj).
      change (lp_run_safe (1 + 6) (ScanSt2 c K st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 6).
      * apply (ScanSt3_safe c K st s j r7 r9 Hj).
      * rewrite (ScanSt3_run c K st s j r7 r9 Hj).
        change (lp_run_safe (1 + 5) (ScanSt3 c K st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 5).
        -- apply (ScanSt4_safe c K st s j r7 r9 Hj).
        -- rewrite (ScanSt4_run c K st s j r7 r9 Hj).
          change (lp_run_safe (1 + 4) (ScanSt4 c K st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_append with (a := 1) (b := 4).
          ++ apply (ScanSt5_safe c K st s j r7 r9 Hj).
          ++ rewrite (ScanSt5_run c K st s j r7 r9 Hj).
            change (lp_run_safe (1 + 3) (ScanSt5 c K st s j r7 r9) fixture_prog_full).
            eapply lp_run_safe_append with (a := 1) (b := 3).
            ** apply (ScanSt6_safe c K st s j r7 r9 Hj).
            ** rewrite (ScanSt6_run c K st s j r7 r9 Hj).
              change (lp_run_safe (1 + 2) (ScanSt6 c K st s j r7 r9) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 2).
              --- apply (ScanSt7_safe c K st s j r7 r9 Hj).
              --- rewrite (ScanSt7_run c K st s j r7 r9 Hj).
                change (lp_run_safe (1 + 1) (ScanSt7 c K st s j r7 r9) fixture_prog_full).
                eapply lp_run_safe_append with (a := 1) (b := 1).
                +++ apply (ScanSt8_safe c K st s j r7 r9 Hj Hne).
                +++ rewrite (ScanSt8_run c K st s j r7 r9 Hj Hne).
                  change (lp_run_safe (1 + 0) (ScanSt8 c K st s j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_append with (a := 1) (b := 0).
                  *** apply (ScanSt9_safe c K st s j r7 r9 Hj Hne).
                  *** cbn. exact I.
Qed.

(** ** Generalized symbol-test phase

    The state field matched at row [j], so the scan falls through to the
    symbol field.  [SymSt1] loads that field, [SymSt2] compares it with
    the source symbol, and [SymSt3] is the shared transition jump.  A
    symbol mismatch returns through [RetSt1]/[RetSt2] to the next scan
    head; a symbol match proceeds to the action block at pc 57. *)

Lemma ScanSt7_mem :
  forall c K st s j r7 r9,
    lp_mem (ScanSt7 c K st s j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3,
    ScanSt2, ScanSt1.
  rewrite literal_lp_mem_pJMP, literal_lp_mem_pCMP,
    literal_lp_mem_pLD, literal_lp_mem_pADD,
    literal_lp_mem_pSHL, literal_lp_mem_pJMP,
    literal_lp_mem_pCMP.
  unfold ScanSt. reflexivity.
Qed.

Lemma ScanSt7_out :
  forall c K st s j r7 r9,
    lp_out (ScanSt7 c K st s j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold ScanSt7, ScanSt6, ScanSt5, ScanSt4, ScanSt3,
    ScanSt2, ScanSt1.
  rewrite lp_exec_jmp_out, lp_exec_cmp_out, lp_exec_ld_out,
    lp_exec_add_out, lp_exec_shl_out, lp_exec_jmp_out,
    lp_exec_cmp_out.
  unfold ScanSt. reflexivity.
Qed.

Lemma ScanSt7_reg7 :
  forall c K st s j r7 r9, j < 184 ->
    lget_reg (lp_reg (ScanSt7 c K st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K st s j r7 r9 Hj. unfold lget_reg.
  rewrite (ScanSt7_regN7 c K st s j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j Hj). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j Hj). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32_184. exact Hj.
Qed.

Lemma ScanSt7_pc_match :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_pc (ScanSt7 c K st s j r7 r9) = 54.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  unfold ScanSt7. rewrite lp_exec_jmp_pc.
  rewrite (ScanSt6_pc c K st s j r7 r9 Hj).
  rewrite (ScanSt6_k c K st s j r7 r9 Hj).
  rewrite <- Heq. rewrite N_eqb_self, N_ltb_self. reflexivity.
Qed.

Definition SymSt1 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanSt7 c K st s j r7 r9) (pLD 9 7 1).

Definition SymSt2 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SymSt1 c K st s j r7 r9) (pCMP 9 4).

Definition SymSt3 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SymSt2 c K st s j r7 r9) (pJMP pNE 79).

Lemma SymSt1_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_pc (SymSt1 c K st s j r7 r9) = 55.
Proof.
  intros c K st s j r7 r9 Hj Heq. unfold SymSt1.
  change (S (lp_pc (ScanSt7 c K st s j r7 r9)) = 55).
  rewrite (ScanSt7_pc_match c K st s j r7 r9 Hj Heq). reflexivity.
Qed.

Lemma SymSt1_halted :
  forall c K st s j r7 r9, lp_halted (SymSt1 c K st s j r7 r9) = false.
Proof.
  intros. unfold SymSt1. rewrite lp_exec_ld_halted.
  apply (ScanSt7_halted c K st s j r7 r9).
Qed.

Lemma SymSt1_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (SymSt1 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold SymSt1. rewrite lp_exec_reg_length.
  apply (ScanSt7_length c K st s j r7 r9).
Qed.

Lemma SymSt1_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (SymSt1 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold SymSt1. rewrite literal_lp_mem_pLD.
  apply (ScanSt7_decode c K st s j r7 r9 pc H).
Qed.

Lemma SymSt1_regN9 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9 =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1)).
Proof.
  intros c K st s j r7 r9 Hj. unfold SymSt1.
  change (lget_regN
    (lset_word (lp_reg (ScanSt7 c K st s j r7 r9)) 9
      (word_payload (mem_get (lp_mem (ScanSt7 c K st s j r7 r9))
        (lget_reg (lp_reg (ScanSt7 c K st s j r7 r9)) 7 + 1)))) 9 =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1))).
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (rewrite ScanSt7_length; lia).
  rewrite (ScanSt7_reg7 c K st s j r7 r9 Hj).
  change (word_payload
    (mem_get (lp_mem (ScanSt7 c K st s j r7 r9)) (j * 8 + 104 + 1)) =
    word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j + 1))).
  replace (j * 8 + 104 + 1)
    with (fixture_table_base + 8 * j + 1)
    by (unfold fixture_table_base; lia).
  rewrite (ScanSt7_mem c K st s j r7 r9). reflexivity.
Qed.

Lemma SymSt1_regN9_nat :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9 =
    N.of_nat (j mod 8).
Proof.
  intros. rewrite (SymSt1_regN9 c K st s j r7 r9 H).
  rewrite (scan_table_symbol_word c K j H). reflexivity.
Qed.

Lemma SymSt1_regN4 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SymSt1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 4) by lia.
  apply (ScanSt7_regN4 c K st s j r7 r9).
Qed.

Lemma SymSt1_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SymSt1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 1) by lia.
  apply (ScanSt7_regN1 c K st s j r7 r9).
Qed.

Lemma SymSt1_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold SymSt1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 8) by lia.
  apply (ScanSt7_regN8 c K st s j r7 r9).
Qed.

Lemma SymSt1_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SymSt1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 7) by lia.
  apply (ScanSt7_regN7 c K st s j r7 r9).
Qed.

Lemma SymSt1_regN13 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold SymSt1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 13) by lia.
  apply (ScanSt7_regN13 c K st s j r7 r9).
Qed.

Lemma SymSt2_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_pc (SymSt2 c K st s j r7 r9) = 56.
Proof.
  intros c K st s j r7 r9 Hj Heq. unfold SymSt2.
  change (S (lp_pc (SymSt1 c K st s j r7 r9)) = 56).
  rewrite (SymSt1_pc c K st s j r7 r9 Hj Heq). reflexivity.
Qed.

Lemma SymSt2_halted :
  forall c K st s j r7 r9, lp_halted (SymSt2 c K st s j r7 r9) = false.
Proof.
  intros. unfold SymSt2. rewrite lp_exec_cmp_halted.
  apply (SymSt1_halted c K st s j r7 r9).
Qed.

Lemma SymSt2_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (SymSt2 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold SymSt2. rewrite lp_exec_reg_length.
  apply (SymSt1_length c K st s j r7 r9).
Qed.

Lemma SymSt2_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (SymSt2 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold SymSt2. rewrite literal_lp_mem_pCMP.
  apply (SymSt1_decode c K st s j r7 r9 pc H).
Qed.

Lemma SymSt2_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (SymSt2 c K st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j mod 8)) (N.of_nat s))
      (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)).
Proof.
  intros c K st s j r7 r9 Hj. unfold SymSt2.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9)
           (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 4))
    (N.ltb (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9)
           (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 4)) =
    pack_k
      (N.eqb (N.of_nat (j mod 8)) (N.of_nat s))
      (N.ltb (N.of_nat (j mod 8)) (N.of_nat s))).
  rewrite (SymSt1_regN9_nat c K st s j r7 r9 Hj).
  rewrite (SymSt1_regN4 c K st s j r7 r9). reflexivity.
Qed.

Lemma SymSt2_k_eq :
  forall c K st s j r7 r9, j < 184 -> j mod 8 = s ->
    lp_k (SymSt2 c K st s j r7 r9) = 2.
Proof.
  intros c K st s j r7 r9 Hj Hsym.
  rewrite (SymSt2_k c K st s j r7 r9 Hj).
  rewrite Hsym, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma SymSt2_k_neq3 :
  forall c K st s j r7 r9, j < 184 -> j mod 8 <> s ->
    lp_k (SymSt2 c K st s j r7 r9) <> 3.
Proof.
  intros c K st s j r7 r9 Hj Hneq.
  rewrite (SymSt2_k c K st s j r7 r9 Hj).
  assert (Heqb : N.eqb (N.of_nat (j mod 8)) (N.of_nat s) = false).
  { apply N.eqb_neq. intro H.
    apply Hneq. apply (f_equal N.to_nat) in H.
    repeat rewrite Nat2N.id in H. exact H. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s));
    intro H; discriminate H.
Qed.

Lemma SymSt3_pc_neq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SymSt3 c K st s j r7 r9) = 79.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. unfold SymSt3.
  rewrite lp_exec_jmp_pc.
  rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq).
  rewrite (SymSt2_k c K st s j r7 r9 Hj).
  assert (Heqb : N.eqb (N.of_nat (j mod 8)) (N.of_nat s) = false).
  { apply N.eqb_neq. intro H.
    apply Hneq. apply (f_equal N.to_nat) in H.
    repeat rewrite Nat2N.id in H. exact H. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s));
    reflexivity.
Qed.

Lemma SymSt3_pc_eq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 = s ->
    lp_pc (SymSt3 c K st s j r7 r9) = 57.
Proof.
  intros c K st s j r7 r9 Hj Heq Hsym. unfold SymSt3.
  rewrite lp_exec_jmp_pc.
  rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq).
  rewrite (SymSt2_k c K st s j r7 r9 Hj).
  rewrite Hsym, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma SymSt3_halted :
  forall c K st s j r7 r9, lp_halted (SymSt3 c K st s j r7 r9) = false.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_halted.
  apply (SymSt2_halted c K st s j r7 r9).
Qed.

Lemma SymSt3_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (SymSt3 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_reg_length.
  apply (SymSt2_length c K st s j r7 r9).
Qed.

Lemma SymSt3_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (SymSt3 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold SymSt3. rewrite literal_lp_mem_pJMP.
  apply (SymSt2_decode c K st s j r7 r9 pc H).
Qed.

Lemma SymSt3_regN8 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN8 c K st s j r7 r9).
Qed.

Lemma SymSt3_regN13 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN13 c K st s j r7 r9).
Qed.

Lemma SymSt3_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN1 c K st s j r7 r9).
Qed.

Lemma SymSt3_regN4 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN4 c K st s j r7 r9).
Qed.

Lemma SymSt3_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN7 c K st s j r7 r9).
Qed.

Lemma SymSt3_regN9 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 9 =
    N.of_nat (j mod 8).
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  apply (SymSt1_regN9_nat c K st s j r7 r9 H).
Qed.

Lemma SymSt3_mem :
  forall c K st s j r7 r9,
    lp_mem (SymSt3 c K st s j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold SymSt3. rewrite literal_lp_mem_pJMP.
  unfold SymSt2. rewrite literal_lp_mem_pCMP.
  unfold SymSt1. rewrite literal_lp_mem_pLD.
  apply (ScanSt7_mem c K st s j r7 r9).
Qed.

Lemma SymSt3_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (SymSt3 c K st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j mod 8)) (N.of_nat s))
      (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)).
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_k.
  apply (SymSt2_k c K st s j r7 r9 H).
Qed.

Lemma SymSt3_out :
  forall c K st s j r7 r9,
    lp_out (SymSt3 c K st s j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold SymSt3. rewrite lp_exec_jmp_out.
  unfold SymSt2. rewrite lp_exec_cmp_out.
  unfold SymSt1. rewrite lp_exec_ld_out.
  apply (ScanSt7_out c K st s j r7 r9).
Qed.

Definition RetSt1 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SymSt3 c K st s j r7 r9) (pADD 8 8 13).

Definition RetSt2 (c : AddressConfig) (K st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (RetSt1 c K st s j r7 r9) (pJMP pALWAYS 47).

Lemma RetSt1_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (RetSt1 c K st s j r7 r9) = 80.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. unfold RetSt1.
  change (S (lp_pc (SymSt3 c K st s j r7 r9)) = 80).
  rewrite (SymSt3_pc_neq c K st s j r7 r9 Hj Heq Hneq). reflexivity.
Qed.

Lemma RetSt1_halted :
  forall c K st s j r7 r9, lp_halted (RetSt1 c K st s j r7 r9) = false.
Proof.
  intros. unfold RetSt1. rewrite lp_exec_add_halted.
  apply (SymSt3_halted c K st s j r7 r9).
Qed.

Lemma RetSt1_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (RetSt1 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold RetSt1. rewrite lp_exec_reg_length.
  apply (SymSt3_length c K st s j r7 r9).
Qed.

Lemma RetSt1_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (RetSt1 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold RetSt1. rewrite literal_lp_mem_pADD.
  apply (SymSt3_decode c K st s j r7 r9 pc H).
Qed.

Lemma RetSt1_regN8 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (RetSt1 c K st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros c K st s j r7 r9 Hj. unfold RetSt1.
  change (lget_regN
    (lset_word (lp_reg (SymSt3 c K st s j r7 r9)) 8
      (mod32N (N.add (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 8)
                      (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 13)))) 8 =
    N.of_nat (j + 1)).
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (rewrite SymSt3_length; lia).
  rewrite (SymSt3_regN8 c K st s j r7 r9).
  rewrite (SymSt3_regN13 c K st s j r7 r9).
  apply (scan_mod32N_succ_184 j Hj).
Qed.

Lemma RetSt1_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (RetSt1 c K st s j r7 r9) = 0.
Proof.
  intros c K st s j r7 r9 Hj. unfold RetSt1.
  change (pack_k
    (N.eqb (mod32N (N.add
      (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 8)
      (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 13))) 0%N)
    (N.leb two32 (N.add
      (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 8)
      (lget_regN (lp_reg (SymSt3 c K st s j r7 r9)) 13))) = 0).
  rewrite (SymSt3_regN8 c K st s j r7 r9).
  rewrite (SymSt3_regN13 c K st s j r7 r9).
  apply (scan_add_k_zero_184 j Hj).
Qed.

Lemma RetSt2_pc :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (RetSt2 c K st s j r7 r9) = 47.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. unfold RetSt2.
  change ((if pred_passes (pred_nat pALWAYS) (lp_k (RetSt1 c K st s j r7 r9))
           then 47 else S (lp_pc (RetSt1 c K st s j r7 r9))) = 47).
  rewrite (RetSt1_k c K st s j r7 r9 Hj).
  rewrite (RetSt1_pc c K st s j r7 r9 Hj Heq Hneq). reflexivity.
Qed.

Lemma RetSt2_halted :
  forall c K st s j r7 r9, lp_halted (RetSt2 c K st s j r7 r9) = false.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_halted.
  apply (RetSt1_halted c K st s j r7 r9).
Qed.

Lemma RetSt2_length :
  forall c K st s j r7 r9,
    List.length (lp_reg (RetSt2 c K st s j r7 r9)) = 16.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_reg_length.
  apply (RetSt1_length c K st s j r7 r9).
Qed.

Lemma RetSt2_decode :
  forall c K st s j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (RetSt2 c K st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold RetSt2. rewrite literal_lp_mem_pJMP.
  apply (RetSt1_decode c K st s j r7 r9 pc H).
Qed.

Lemma RetSt2_regN7 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_regN.
  unfold RetSt1. rewrite (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  apply (SymSt3_regN7 c K st s j r7 r9).
Qed.

Lemma RetSt2_regN9 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) 9 =
    lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_regN.
  unfold RetSt1. rewrite (lp_exec_add_regN_neq _ 8 8 13 9) by lia.
  unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN. reflexivity.
Qed.

Lemma RetSt2_regN8 :
  forall c K st s j r7 r9, j < 184 ->
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_regN.
  apply (RetSt1_regN8 c K st s j r7 r9 H).
Qed.

Lemma RetSt2_regN1 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_regN.
  unfold RetSt1. rewrite (lp_exec_add_regN_neq _ 8 8 13 1) by lia.
  apply (SymSt3_regN1 c K st s j r7 r9).
Qed.

Lemma RetSt2_regN4 :
  forall c K st s j r7 r9,
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_regN.
  unfold RetSt1. rewrite (lp_exec_add_regN_neq _ 8 8 13 4) by lia.
  apply (SymSt3_regN4 c K st s j r7 r9).
Qed.

Lemma RetSt2_regN_other :
  forall c K st s j r7 r9 i,
    i <> 7 -> i <> 8 -> i <> 9 -> i <> 1 -> i <> 4 ->
    lget_regN (lp_reg (RetSt2 c K st s j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros c K st s j r7 r9 i H7 H8 H9 H1 H4.
  unfold RetSt2. rewrite lp_exec_jmp_regN.
  unfold RetSt1. rewrite (lp_exec_add_regN_neq _ 8 8 13 i) by exact H8.
  unfold SymSt3. rewrite lp_exec_jmp_regN.
  unfold SymSt2. rewrite lp_exec_cmp_regN.
  unfold SymSt1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 i) by exact H9.
  apply (ScanSt7_regN_of_s30 c K st s j r7 r9 i H7 H9 H8 H1 H4).
Qed.

Lemma RetSt2_mem :
  forall c K st s j r7 r9,
    lp_mem (RetSt2 c K st s j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold RetSt2. rewrite literal_lp_mem_pJMP.
  unfold RetSt1. rewrite literal_lp_mem_pADD.
  apply (SymSt3_mem c K st s j r7 r9).
Qed.

Lemma RetSt2_out :
  forall c K st s j r7 r9,
    lp_out (RetSt2 c K st s j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_out.
  unfold RetSt1. rewrite lp_exec_add_out.
  unfold SymSt3. rewrite lp_exec_jmp_out.
  unfold SymSt2. rewrite lp_exec_cmp_out.
  unfold SymSt1. rewrite lp_exec_ld_out.
  unfold ScanSt7. rewrite lp_exec_jmp_out.
  unfold ScanSt6. rewrite lp_exec_cmp_out.
  unfold ScanSt5. rewrite lp_exec_ld_out.
  unfold ScanSt4. rewrite lp_exec_add_out.
  unfold ScanSt3. rewrite lp_exec_shl_out.
  unfold ScanSt2. rewrite lp_exec_jmp_out.
  unfold ScanSt1. rewrite lp_exec_cmp_out.
  unfold ScanSt. reflexivity.
Qed.

Lemma RetSt2_k :
  forall c K st s j r7 r9, j < 184 ->
    lp_k (RetSt2 c K st s j r7 r9) = 0.
Proof.
  intros. unfold RetSt2. rewrite lp_exec_jmp_k.
  apply (RetSt1_k c K st s j r7 r9 H).
Qed.

Lemma RetSt2_reg_eq :
  forall c K st s j r7 r9, j < 184 ->
    lp_reg (RetSt2 c K st s j r7 r9) =
    lp_reg (ScanSt c K st s (j + 1)
      (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
      (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9)).
Proof.
  intros c K st s j r7 r9 Hj. apply reg_ext.
  - exact (eq_trans (RetSt2_length c K st s j r7 r9)
      (eq_sym (ScanSt_length c K st s (j+1) _ _))).
  - intro i.
    destruct (Nat.eq_dec i 7) as [-> | Hi7].
    + apply eq_trans with
        (y := mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104))).
      * apply (RetSt2_regN7 c K st s j r7 r9).
      * symmetry. rewrite (ScanSt_regN7 c K st s (j+1) _ _).
        apply (ScanSt4_regN7 c K st s j r7 r9).
    + destruct (Nat.eq_dec i 8) as [-> | Hi8].
      * apply eq_trans with (y := N.of_nat (j + 1)).
        -- apply (RetSt2_regN8 c K st s j r7 r9 Hj).
        -- symmetry. apply (ScanSt_regN8 c K st s (j+1) _ _).
      * destruct (Nat.eq_dec i 9) as [-> | Hi9].
        -- apply eq_trans with
             (y := lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9).
           ++ apply (RetSt2_regN9 c K st s j r7 r9).
           ++ symmetry. apply (ScanSt_regN9 c K st s (j+1) _ _).
        -- destruct (Nat.eq_dec i 1) as [-> | Hi1].
           ++ apply eq_trans with (y := N.of_nat st).
              ** apply (RetSt2_regN1 c K st s j r7 r9).
              ** symmetry. apply (ScanSt_regN1 c K st s (j+1) _ _).
           ++ destruct (Nat.eq_dec i 4) as [-> | Hi4].
              ** apply eq_trans with (y := N.of_nat s).
                 --- apply (RetSt2_regN4 c K st s j r7 r9).
                 --- symmetry. apply (ScanSt_regN4 c K st s (j+1) _ _).
              ** exact (eq_trans
                   (RetSt2_regN_other c K st s j r7 r9 i
                     Hi7 Hi8 Hi9 Hi1 Hi4)
                   (eq_sym (ScanSt_regN_of_s30 c K st s (j+1) _ _ i
                     Hi4 Hi1 Hi8 Hi9 Hi7))).
Qed.

Lemma RetSt2_eq_ScanSt :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    RetSt2 c K st s j r7 r9 =
    ScanSt c K st s (j + 1)
      (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
      (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9).
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. apply lp_state_eq.
  - exact (eq_trans (RetSt2_pc c K st s j r7 r9 Hj Heq Hneq)
      (eq_sym (ScanSt_pc c K st s (j+1) _ _))).
  - apply (RetSt2_reg_eq c K st s j r7 r9 Hj).
  - exact (eq_trans (RetSt2_mem c K st s j r7 r9)
      (eq_sym (ScanSt_mem c K st s (j+1) _ _))).
  - exact (eq_trans (RetSt2_k c K st s j r7 r9 Hj)
      (eq_sym (ScanSt_k c K st s (j+1) _ _))).
  - exact (eq_trans (RetSt2_halted c K st s j r7 r9)
      (eq_sym (ScanSt_halted c K st s (j+1) _ _))).
  - exact (eq_trans (RetSt2_out c K st s j r7 r9)
      (eq_sym (ScanSt_out c K st s (j+1) _ _))).
Qed.

Print Assumptions RetSt2_eq_ScanSt.

Lemma SymSt1_step :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_step (ScanSt7 c K st s j r7 r9) = SymSt1 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq. unfold lp_step, SymSt1.
  rewrite (ScanSt7_pc_match c K st s j r7 r9 Hj Heq).
  rewrite (ScanSt7_decode c K st s j r7 r9 54) by lia.
  reflexivity.
Qed.

Lemma SymSt1_run :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run 1 (ScanSt7 c K st s j r7 r9) = SymSt1 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  rewrite (lp_run_succ 0 (ScanSt7 c K st s j r7 r9)
    (ScanSt7_halted c K st s j r7 r9)).
  apply (SymSt1_step c K st s j r7 r9 Hj Heq).
Qed.

Lemma SymSt2_step :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_step (SymSt1 c K st s j r7 r9) = SymSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq. unfold lp_step, SymSt2.
  rewrite (SymSt1_pc c K st s j r7 r9 Hj Heq).
  rewrite (SymSt1_decode c K st s j r7 r9 55) by lia.
  reflexivity.
Qed.

Lemma SymSt2_run :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run 1 (SymSt1 c K st s j r7 r9) = SymSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  rewrite (lp_run_succ 0 (SymSt1 c K st s j r7 r9)
    (SymSt1_halted c K st s j r7 r9)).
  apply (SymSt2_step c K st s j r7 r9 Hj Heq).
Qed.

Lemma SymSt2_safe :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run_safe 1 (SymSt1 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  eapply lp_run_safe_one_step.
  - apply (SymSt1_halted c K st s j r7 r9).
  - rewrite (SymSt1_pc c K st s j r7 r9 Hj Heq).
    rewrite (SymSt1_decode c K st s j r7 r9 55) by lia.
    reflexivity.
  - rewrite (SymSt1_pc c K st s j r7 r9 Hj Heq).
    reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma SymSt1_safe :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run_safe 1 (ScanSt7 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  eapply lp_run_safe_one_step.
  - apply (ScanSt7_halted c K st s j r7 r9).
  - rewrite (ScanSt7_pc_match c K st s j r7 r9 Hj Heq).
    rewrite (ScanSt7_decode c K st s j r7 r9 54) by lia.
    reflexivity.
  - rewrite (ScanSt7_pc_match c K st s j r7 r9 Hj Heq).
    reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SymSt2_step_jmp :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_step (SymSt2 c K st s j r7 r9) = SymSt3 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq. unfold lp_step, SymSt3.
  rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq).
  rewrite (SymSt2_decode c K st s j r7 r9 56) by lia.
  reflexivity.
Qed.

Lemma SymSt3_step_neq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_step (SymSt3 c K st s j r7 r9) =
    RetSt1 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. unfold lp_step, RetSt1.
  rewrite (SymSt3_pc_neq c K st s j r7 r9 Hj Heq Hneq).
  rewrite (SymSt3_decode c K st s j r7 r9 79) by lia.
  reflexivity.
Qed.

Lemma RetSt1_step_neq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_step (RetSt1 c K st s j r7 r9) =
    RetSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq. unfold lp_step, RetSt2.
  rewrite (RetSt1_pc c K st s j r7 r9 Hj Heq Hneq).
  rewrite (RetSt1_decode c K st s j r7 r9 80) by lia.
  reflexivity.
Qed.

Lemma SymSt2_run_3_neq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_run 3 (SymSt2 c K st s j r7 r9) =
    RetSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq.
  rewrite (lp_run_succ 2 (SymSt2 c K st s j r7 r9)
    (SymSt2_halted c K st s j r7 r9)).
  rewrite (SymSt2_step_jmp c K st s j r7 r9 Hj Heq).
  rewrite (lp_run_succ 1 (SymSt3 c K st s j r7 r9)
    (SymSt3_halted c K st s j r7 r9)).
  rewrite (SymSt3_step_neq c K st s j r7 r9 Hj Heq Hneq).
  rewrite (lp_run_succ 0 (RetSt1 c K st s j r7 r9)
    (RetSt1_halted c K st s j r7 r9)).
  rewrite (RetSt1_step_neq c K st s j r7 r9 Hj Heq Hneq).
  reflexivity.
Qed.

Lemma SymSt2_safe_3_neq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_run_safe 3 (SymSt2 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq.
  change (lp_run_safe (S 2) (SymSt2 c K st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_S.
  - exact (SymSt2_halted c K st s j r7 r9).
  - rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq).
    rewrite (SymSt2_decode c K st s j r7 r9 56) by lia. reflexivity.
  - rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq). reflexivity.
  - apply LPInstrSide_jmp.
    apply (SymSt2_k_neq3 c K st s j r7 r9 Hj Hneq).
  - change (lp_run_safe 2 (SymSt3 c K st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_S.
    + exact (SymSt3_halted c K st s j r7 r9).
    + rewrite (SymSt3_pc_neq c K st s j r7 r9 Hj Heq Hneq).
      rewrite (SymSt3_decode c K st s j r7 r9 79) by lia. reflexivity.
    + rewrite (SymSt3_pc_neq c K st s j r7 r9 Hj Heq Hneq). reflexivity.
    + apply LPInstrSide_add_local; [lia|lia|lia|lia|].
      rewrite (SymSt3_regN8 c K st s j r7 r9).
      rewrite (SymSt3_regN13 c K st s j r7 r9).
      rewrite Nat2N.id.
      change (j + 1 < 2 ^ 32).
      apply scan_succ_lt_two32_184. exact Hj.
    + change (lp_run_safe 1 (RetSt1 c K st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_S.
      * exact (RetSt1_halted c K st s j r7 r9).
      * rewrite (RetSt1_pc c K st s j r7 r9 Hj Heq Hneq).
        rewrite (RetSt1_decode c K st s j r7 r9 80) by lia. reflexivity.
      * rewrite (RetSt1_pc c K st s j r7 r9 Hj Heq Hneq). reflexivity.
      * apply LPInstrSide_jmp.
        rewrite (RetSt1_k c K st s j r7 r9 Hj). lia.
      * change (lp_run_safe 0 (RetSt2 c K st s j r7 r9) fixture_prog_full).
        cbn. exact I.
Qed.

Lemma ScanSt_run_nine_match :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run 9 (ScanSt c K st s j r7 r9) =
    SymSt2 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  rewrite (lp_run_succ 8 (ScanSt c K st s j r7 r9)
    (ScanSt_halted c K st s j r7 r9)).
  rewrite (ScanSt1_step c K st s j r7 r9).
  rewrite (lp_run_succ 7 (ScanSt1 c K st s j r7 r9)
    (ScanSt1_halted c K st s j r7 r9)).
  rewrite (ScanSt2_step c K st s j r7 r9).
  rewrite (lp_run_succ 6 (ScanSt2 c K st s j r7 r9)
    (ScanSt2_halted c K st s j r7 r9)).
  rewrite (ScanSt3_step c K st s j r7 r9 Hj).
  rewrite (lp_run_succ 5 (ScanSt3 c K st s j r7 r9)
    (ScanSt3_halted c K st s j r7 r9)).
  rewrite (ScanSt4_step c K st s j r7 r9 Hj).
  rewrite (lp_run_succ 4 (ScanSt4 c K st s j r7 r9)
    (ScanSt4_halted c K st s j r7 r9)).
  rewrite (ScanSt5_step c K st s j r7 r9 Hj).
  rewrite (lp_run_succ 3 (ScanSt5 c K st s j r7 r9)
    (ScanSt5_halted c K st s j r7 r9)).
  rewrite (ScanSt6_step c K st s j r7 r9 Hj).
  rewrite (lp_run_succ 2 (ScanSt6 c K st s j r7 r9)
    (ScanSt6_halted c K st s j r7 r9)).
  rewrite (ScanSt7_step c K st s j r7 r9 Hj).
  rewrite (lp_run_succ 1 (ScanSt7 c K st s j r7 r9)
    (ScanSt7_halted c K st s j r7 r9)).
  rewrite (SymSt1_step c K st s j r7 r9 Hj Heq).
  rewrite (lp_run_succ 0 (SymSt1 c K st s j r7 r9)
    (SymSt1_halted c K st s j r7 r9)).
  rewrite (SymSt2_step c K st s j r7 r9 Hj Heq).
  reflexivity.
Qed.

Lemma ScanSt_safe_nine_match :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run_safe 9 (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  change (lp_run_safe (1 + 8) (ScanSt c K st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 8).
  - apply (ScanSt1_safe c K st s j r7 r9).
  - rewrite (ScanSt1_run c K st s j r7 r9).
    change (lp_run_safe (1 + 7) (ScanSt1 c K st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 7).
    + apply (ScanSt2_safe c K st s j r7 r9 Hj).
    + rewrite (ScanSt2_run c K st s j r7 r9 Hj).
      change (lp_run_safe (1 + 6) (ScanSt2 c K st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 6).
      * apply (ScanSt3_safe c K st s j r7 r9 Hj).
      * rewrite (ScanSt3_run c K st s j r7 r9 Hj).
        change (lp_run_safe (1 + 5) (ScanSt3 c K st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 5).
        -- apply (ScanSt4_safe c K st s j r7 r9 Hj).
        -- rewrite (ScanSt4_run c K st s j r7 r9 Hj).
          change (lp_run_safe (1 + 4) (ScanSt4 c K st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_append with (a := 1) (b := 4).
          ++ apply (ScanSt5_safe c K st s j r7 r9 Hj).
          ++ rewrite (ScanSt5_run c K st s j r7 r9 Hj).
            change (lp_run_safe (1 + 3) (ScanSt5 c K st s j r7 r9) fixture_prog_full).
            eapply lp_run_safe_append with (a := 1) (b := 3).
            ** apply (ScanSt6_safe c K st s j r7 r9 Hj).
            ** rewrite (ScanSt6_run c K st s j r7 r9 Hj).
              change (lp_run_safe (1 + 2) (ScanSt6 c K st s j r7 r9) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 2).
              --- apply (ScanSt7_safe c K st s j r7 r9 Hj).
              --- rewrite (ScanSt7_run c K st s j r7 r9 Hj).
                change (lp_run_safe (1 + 1) (ScanSt7 c K st s j r7 r9) fixture_prog_full).
                eapply lp_run_safe_append with (a := 1) (b := 1).
                +++ apply (SymSt1_safe c K st s j r7 r9 Hj Heq).
                +++ rewrite (SymSt1_run c K st s j r7 r9 Hj Heq).
                  change (lp_run_safe (1 + 0) (SymSt1 c K st s j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_append with (a := 1) (b := 0).
                  *** apply (SymSt2_safe c K st s j r7 r9 Hj Heq).
                  *** cbn. exact I.
Qed.

Lemma ScanSt_cycle_run_symbol_mismatch :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    exists r7' r9',
      lp_run 12 (ScanSt c K st s j r7 r9) =
      ScanSt c K st s (j + 1) r7' r9'.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq.
  exists (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7),
         (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9).
  change (lp_run (9 + 3) (ScanSt c K st s j r7 r9) =
          ScanSt c K st s (j + 1)
            (lget_regN (lp_reg (ScanSt4 c K st s j r7 r9)) 7)
            (lget_regN (lp_reg (SymSt1 c K st s j r7 r9)) 9)).
  rewrite (lp_run_add 9 3 (ScanSt c K st s j r7 r9)).
  2: { rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
       exact (SymSt2_halted c K st s j r7 r9). }
  rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
  rewrite (SymSt2_run_3_neq c K st s j r7 r9 Hj Heq Hneq).
  apply (RetSt2_eq_ScanSt c K st s j r7 r9 Hj Heq Hneq).
Qed.

Lemma ScanSt_cycle_safe_symbol_mismatch :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 <> s ->
    lp_run_safe 12 (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq Hneq.
  change (lp_run_safe (9 + 3) (ScanSt c K st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 9) (b := 3).
  - apply (ScanSt_safe_nine_match c K st s j r7 r9 Hj Heq).
  - rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
    apply (SymSt2_safe_3_neq c K st s j r7 r9 Hj Heq Hneq).
Qed.

Lemma SymSt2_run_1_eq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st ->
    lp_run 1 (SymSt2 c K st s j r7 r9) = SymSt3 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq.
  rewrite (lp_run_succ 0 (SymSt2 c K st s j r7 r9)
    (SymSt2_halted c K st s j r7 r9)).
  apply (SymSt2_step_jmp c K st s j r7 r9 Hj Heq).
Qed.

Lemma SymSt2_safe_1_eq :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 = s ->
    lp_run_safe 1 (SymSt2 c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq Hsym.
  eapply lp_run_safe_one_step.
  - apply (SymSt2_halted c K st s j r7 r9).
  - rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq).
    rewrite (SymSt2_decode c K st s j r7 r9 56) by lia. reflexivity.
  - rewrite (SymSt2_pc c K st s j r7 r9 Hj Heq). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (SymSt2_k_eq c K st s j r7 r9 Hj Hsym). lia.
Qed.

Lemma ScanSt_run_ten_match :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 = s ->
    lp_run 10 (ScanSt c K st s j r7 r9) = SymSt3 c K st s j r7 r9.
Proof.
  intros c K st s j r7 r9 Hj Heq Hsym.
  change (lp_run (9 + 1) (ScanSt c K st s j r7 r9) = SymSt3 c K st s j r7 r9).
  rewrite (lp_run_add 9 1 (ScanSt c K st s j r7 r9)).
  2: { rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
       exact (SymSt2_halted c K st s j r7 r9). }
  rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
  apply (SymSt2_run_1_eq c K st s j r7 r9 Hj Heq).
Qed.

Lemma ScanSt_safe_ten_match :
  forall c K st s j r7 r9, j < 184 -> j / 8 = st -> j mod 8 = s ->
    lp_run_safe 10 (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  intros c K st s j r7 r9 Hj Heq Hsym.
  change (lp_run_safe (9 + 1) (ScanSt c K st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 9) (b := 1).
  - apply (ScanSt_safe_nine_match c K st s j r7 r9 Hj Heq).
  - rewrite (ScanSt_run_nine_match c K st s j r7 r9 Hj Heq).
    apply (SymSt2_safe_1_eq c K st s j r7 r9 Hj Heq Hsym).
Qed.

Print Assumptions ScanSt_run_nine_match.
Print Assumptions ScanSt_cycle_run_symbol_mismatch.
Print Assumptions ScanSt_run_ten_match.

(** ** Row arithmetic for the generalized search *)

Lemma div8_lt_of_lt :
  forall j st, j < 8 * st -> j / 8 < st.
Proof.
  intros j st H.
  apply (Nat.div_lt_upper_bound j 8 st); [lia | exact H].
Qed.

Lemma div8_ne_of_lt :
  forall j st, j < 8 * st -> j / 8 <> st.
Proof.
  intros j st H Heq.
  pose proof (div8_lt_of_lt j st H) as Hlt.
  rewrite Heq in Hlt. exact (Nat.lt_irrefl st Hlt).
Qed.

Lemma div8_add :
  forall st k, k < 8 -> (8 * st + k) / 8 = st.
Proof.
  intros st k Hk.
  replace (8 * st + k) with (k + st * 8) by lia.
  rewrite (Nat.div_add k st 8) by lia.
  rewrite (Nat.div_small k 8) by exact Hk. lia.
Qed.

Lemma mod8_add :
  forall st k, k < 8 -> (8 * st + k) mod 8 = k.
Proof.
  intros st k Hk.
  replace (8 * st + k) with (k + st * 8) by lia.
  rewrite (Nat.mod_add k st 8) by lia.
  apply Nat.mod_small. exact Hk.
Qed.

(** ** Skipping rows whose state field differs *)

Lemma ScanSt_skip_mismatch_run :
  forall n c K st s j r7 r9,
    j + n <= 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    exists r7' r9',
      lp_run (9 * n) (ScanSt c K st s j r7 r9) =
      ScanSt c K st s (j + n) r7' r9'.
Proof.
  induction n as [|n IH]; intros c K st s j r7 r9 Hbound Hmis.
  - exists r7, r9. cbn. rewrite Nat.add_0_r. reflexivity.
  - assert (Hj : j < 184) by lia.
    assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    destruct (ScanSt_cycle_run_mismatch c K st s j r7 r9 Hj Hne)
      as [r7' [r9' Hrun]].
    assert (Hle : j + 1 + n <= 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    destruct (IH c K st s (j + 1) r7' r9' Hle Hmis')
      as [r7'' [r9'' Hrun']].
    exists r7'', r9''.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 9 (9 * n) (ScanSt c K st s j r7 r9)).
    2: { rewrite Hrun. apply (ScanSt_halted c K st s (j+1)). }
    rewrite Hrun, Hrun'.
    replace (j + S n) with (j + 1 + n) by lia. reflexivity.
Qed.

Lemma ScanSt_skip_mismatch_safe :
  forall n c K st s j r7 r9,
    j + n <= 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    lp_run_safe (9 * n) (ScanSt c K st s j r7 r9) fixture_prog_full.
Proof.
  induction n as [|n IH]; intros c K st s j r7 r9 Hbound Hmis.
  - cbn. exact I.
  - assert (Hj : j < 184) by lia.
    assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    assert (Hle : j + 1 + n <= 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 9) (b := 9 * n).
    + apply (ScanSt_safe_nine_mismatch c K st s j r7 r9 Hj Hne).
    + destruct (ScanSt_cycle_run_mismatch c K st s j r7 r9 Hj Hne)
        as [r7' [r9' Hrun]].
      rewrite Hrun.
      apply (IH c K st s (j + 1) r7' r9' Hle Hmis').
Qed.

(** ** Searching the eight symbols of a state group *)

Lemma ScanSt_search_from_run :
  forall d k c K st r7 r9,
    st < 23 -> k + d < 8 ->
    exists r7' r9',
      lp_run (12 * d + 10)
        (ScanSt c K st (k + d) (8 * st + k) r7 r9) =
      SymSt3 c K st (k + d) (8 * st + k + d) r7' r9'.
Proof.
  induction d as [|d IH]; intros k c K st r7 r9 Hst Hkd.
  - exists r7, r9.
    assert (Hs : k + 0 = k) by lia.
    rewrite Hs.
    replace (8 * st + k + 0) with (8 * st + k) by lia.
    replace (12 * 0 + 10) with 10 by lia.
    apply (ScanSt_run_ten_match c K st k (8 * st + k) r7 r9).
    + lia.
    + apply (div8_add st k); lia.
    + apply (mod8_add st k); lia.
  - assert (Hk : k < 8) by lia.
    assert (Hge : k <> k + S d) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). exact Hge. }
    destruct (ScanSt_cycle_run_symbol_mismatch c K st (k + S d)
      (8 * st + k) r7 r9 ltac:(lia) (div8_add st k Hk) Hne)
      as [r7' [r9' Hrun]].
    destruct (IH (k + 1) c K st r7' r9' Hst ltac:(lia))
      as [r7'' [r9'' Hsearch]].
    exists r7'', r9''.
    assert (Hfuel : 12 * S d + 10 = 12 + (12 * d + 10)) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 12 (12 * d + 10)
      (ScanSt c K st (k + S d) (8 * st + k) r7 r9)).
    2: { rewrite Hrun.
         apply (ScanSt_halted c K st (k + S d) (8 * st + k + 1)). }
    rewrite Hrun.
    replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
    replace (k + S d) with (k + 1 + d) by lia.
    replace (8 * st + k + S d) with (8 * st + (k + 1) + d) by lia.
    exact Hsearch.
Qed.

Lemma ScanSt_search_from_safe :
  forall d k c K st r7 r9,
    st < 23 -> k + d < 8 ->
    lp_run_safe (12 * d + 10)
      (ScanSt c K st (k + d) (8 * st + k) r7 r9) fixture_prog_full.
Proof.
  induction d as [|d IH]; intros k c K st r7 r9 Hst Hkd.
  - assert (Hs : k + 0 = k) by lia.
    rewrite Hs.
    replace (12 * 0 + 10) with 10 by lia.
    apply (ScanSt_safe_ten_match c K st k (8 * st + k) r7 r9).
    + lia.
    + apply (div8_add st k); lia.
    + apply (mod8_add st k); lia.
  - assert (Hk : k < 8) by lia.
    assert (Hge : k <> k + S d) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). exact Hge. }
    assert (Hfuel : 12 * S d + 10 = 12 + (12 * d + 10)) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 12) (b := 12 * d + 10).
    + apply (ScanSt_cycle_safe_symbol_mismatch c K st (k + S d)
        (8 * st + k) r7 r9 ltac:(lia) (div8_add st k Hk) Hne).
    + destruct (ScanSt_cycle_run_symbol_mismatch c K st (k + S d)
        (8 * st + k) r7 r9 ltac:(lia) (div8_add st k Hk) Hne)
        as [r7' [r9' Hrun]].
      rewrite Hrun.
      replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
      replace (k + S d) with (k + 1 + d) by lia.
      apply (IH (k + 1) c K st r7' r9' Hst). lia.
Qed.

Lemma ScanSt_search_run :
  forall st s c K r7 r9, st < 23 -> s < 8 ->
    exists r7' r9',
      lp_run (9 * (8 * st) + (12 * s + 10))
        (ScanSt c K st s 0 r7 r9) =
      SymSt3 c K st s (8 * st + s) r7' r9'.
Proof.
  intros st s c K r7 r9 Hst Hs.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply (div8_ne_of_lt k st). exact Hk. }
  assert (Hskiprun : exists r7' r9',
    lp_run (9 * (8 * st)) (ScanSt c K st s 0 r7 r9) =
    ScanSt c K st s (0 + 8 * st) r7' r9').
  { apply (ScanSt_skip_mismatch_run (8 * st) c K st s 0 r7 r9).
    - lia.
    - exact Hskip. }
  destruct Hskiprun as [r7' [r9' Hskiprun]].
  destruct (ScanSt_search_from_run s 0 c K st r7' r9' Hst ltac:(lia))
    as [r7'' [r9'' Hsearch]].
  exists r7'', r9''.
  rewrite (lp_run_add (9 * (8 * st)) (12 * s + 10)
    (ScanSt c K st s 0 r7 r9)).
  2: { rewrite Hskiprun.
       apply (ScanSt_halted c K st s (0 + 8 * st)). }
  rewrite Hskiprun.
  replace (0 + 8 * st) with (8 * st + 0) by lia.
  replace (8 * st + 0 + s) with (8 * st + s) in Hsearch by lia.
  exact Hsearch.
Qed.

Lemma ScanSt_search_safe :
  forall st s c K r7 r9, st < 23 -> s < 8 ->
    lp_run_safe (9 * (8 * st) + (12 * s + 10))
      (ScanSt c K st s 0 r7 r9) fixture_prog_full.
Proof.
  intros st s c K r7 r9 Hst Hs.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply (div8_ne_of_lt k st). exact Hk. }
  assert (Hskiprun : exists r7' r9',
    lp_run (9 * (8 * st)) (ScanSt c K st s 0 r7 r9) =
    ScanSt c K st s (0 + 8 * st) r7' r9').
  { apply (ScanSt_skip_mismatch_run (8 * st) c K st s 0 r7 r9).
    - lia.
    - exact Hskip. }
  destruct Hskiprun as [r7' [r9' Hskiprun]].
  eapply lp_run_safe_append with (a := 9 * (8 * st)) (b := 12 * s + 10).
  - apply (ScanSt_skip_mismatch_safe (8 * st) c K st s 0 r7 r9).
    + lia.
    + exact Hskip.
  - rewrite Hskiprun.
    replace (0 + 8 * st) with (8 * st + 0) by lia.
    apply (ScanSt_search_from_safe s 0 c K st _ _ Hst ltac:(lia)).
Qed.

Print Assumptions ScanSt_search_run.
Print Assumptions ScanSt_search_safe.
