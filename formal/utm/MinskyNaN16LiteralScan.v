(** * Generic skip-phase safety for the literal scan loop

    This module keeps the skip-phase induction out of
    [MinskyNaN16LiteralValue.v].  It uses only the nine-step safety
    certificate and the run equality of one scan block; no iterated-state
    Fixpoint is needed for safety. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement MinskyNaN16LiteralValue.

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
