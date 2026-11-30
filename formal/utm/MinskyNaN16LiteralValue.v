(** * Named prefix states and the halt-cell value

    The raw nested [lp_exec] terms make kernel conversion expensive.
    This module names the first ten prefix states and proves the halt
    cell value with the generic memory projections. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader
  MinskyNaN16LiteralStaticSafety MinskyNaN16RunConcrete
  MinskyAddressRefinement.

Definition S0 (c : AddressConfig) (K : nat) : LPState := lp_load_window c K.
Definition S1 (c : AddressConfig) (K : nat) : LPState := lp_exec (S0 c K) (pMOVI 13 1).
Definition S2 (c : AddressConfig) (K : nat) : LPState := lp_exec (S1 c K) (pMOVI 1 5).
Definition S3 (c : AddressConfig) (K : nat) : LPState := lp_exec (S2 c K) (pST 1 0 100).
Definition S4 (c : AddressConfig) (K : nat) : LPState := lp_exec (S3 c K) (pMOVI 1 166).
Definition S5 (c : AddressConfig) (K : nat) : LPState := lp_exec (S4 c K) (pST 1 0 101).
Definition S6 (c : AddressConfig) (K : nat) : LPState := lp_exec (S5 c K) (pST 0 0 102).
Definition S7 (c : AddressConfig) (K : nat) : LPState := lp_exec (S6 c K) (pCALL 29).
Definition S8 (c : AddressConfig) (K : nat) : LPState := lp_exec (S7 c K) (pST 15 0 103).
Definition S9 (c : AddressConfig) (K : nat) : LPState := lp_exec (S8 c K) (pMOVI 11 100).
Definition S10 (c : AddressConfig) (K : nat) : LPState := lp_exec (S9 c K) (pCALL 36).
Definition S11 (c : AddressConfig) (K : nat) : LPState := lp_exec (S10 c K) (pLD 1 0 102).
Definition S12 (c : AddressConfig) (K : nat) : LPState := lp_exec (S11 c K) (pCMP 1 0).
Definition S13 (c : AddressConfig) (K : nat) : LPState := lp_exec (S12 c K) (pJMP pNE 78).
Definition S14 (c : AddressConfig) (K : nat) : LPState := lp_exec (S13 c K) (pLD 1 0 100).

Lemma MemP_wf_S5 :
  forall (c : AddressConfig) K, MemP_wf (lp_mem (S5 c K)).
Proof.
  intros. unfold S5, S4, S3, S2, S1, S0.
  apply MemP_wf_after_five.
Qed.

Lemma S5_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S5 c K)) 0 = 0.
Proof.
  intros. unfold S5, S4, S3, S2, S1, S0.
  apply after_st101_reg0.
Qed.

Lemma S5_regN0 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S5 c K)) 0 = 0%N.
Proof.
  intros. unfold S5, S4, S3, S2, S1, S0.
  apply after_st101_regN0.
Qed.

Lemma MemP_wf_S6 :
  forall (c : AddressConfig) K, MemP_wf (lp_mem (S6 c K)).
Proof.
  intros. unfold S6. apply lp_exec_mem_wf. apply MemP_wf_S5.
Qed.

Lemma halt_word_S6 :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S6 c K)) 102 = nan_mkwordN 0%N 10.
Proof.
  intros. unfold S6. rewrite literal_lp_mem_pST.
  assert (Haddr : lget_reg (lp_reg (S5 c K)) 0 + 102 = 102).
  { rewrite S5_reg0. reflexivity. }
  rewrite Haddr.
  assert (Hval :
    nan_mkwordN (lget_regN (lp_reg (S5 c K)) 0) 10 =
    nan_mkwordN 0%N 10).
  { rewrite S5_regN0. reflexivity. }
  rewrite Hval.
  apply mem_get_mem_set_eq.
  - apply MemP_wf_S5.
  - lia.
Qed.

Lemma MemP_wf_S7 :
  forall (c : AddressConfig) K, MemP_wf (lp_mem (S7 c K)).
Proof.
  intros. unfold S7. apply lp_exec_mem_wf. apply MemP_wf_S6.
Qed.

Lemma S7_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S7 c K)) 0 = 0.
Proof.
  intros. unfold S7, S6, S5, S4, S3, S2, S1, S0.
  apply after_call_reg0.
Qed.

Lemma mem_get_102_after_ten :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S10 c K)) 102 =
    mem_get (lp_mem (S6 c K)) 102.
Proof.
  intros.
  unfold S10. rewrite literal_lp_mem_pCALL.
  unfold S9. rewrite literal_lp_mem_pMOVI.
  unfold S8. rewrite literal_lp_mem_pST.
  assert (Hstep :
    mem_get
      (mem_set (lp_mem (S7 c K))
        (lget_reg (lp_reg (S7 c K)) 0 + 103)
        (nan_mkwordN (lget_regN (lp_reg (S7 c K)) 15) 10)) 102 =
    mem_get (lp_mem (S7 c K)) 102).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S7.
    - rewrite S7_reg0. lia.
    - rewrite S7_reg0. lia. }
  rewrite Hstep.
  unfold S7. rewrite literal_lp_mem_pCALL.
  reflexivity.
Qed.

Lemma halt_payload_after_ten :
  forall (c : AddressConfig) K,
    word_payload (mem_get (lp_mem (S10 c K)) 102) = 0%N.
Proof.
  intros.
  rewrite mem_get_102_after_ten.
  rewrite halt_word_S6.
  rewrite nan_mkwordN_payload.
  reflexivity.
Qed.

Print Assumptions halt_payload_after_ten.


(** ** r1, flags, and the first branch *)

Lemma S10_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S10 c K)) 0 = 0.
Proof.
  intros.
  unfold S10.
  change (lget_reg (lset_word (lp_reg (S9 c K)) 15
    (N.of_nat (S (lp_pc (S9 c K))))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 15 _ 0) by lia.
  unfold S9.
  change (lget_reg (lset_word (lp_reg (S8 c K)) 11 (N.of_nat 100)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 11 _ 0) by lia.
  unfold S8.
  change (lget_reg (lp_reg (S7 c K)) 0 = 0).
  unfold S7.
  change (lget_reg (lset_word (lp_reg (S6 c K)) 15
    (N.of_nat (S (lp_pc (S6 c K))))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 15 _ 0) by lia.
  unfold S6.
  change (lget_reg (lp_reg (S5 c K)) 0 = 0).
  unfold S5.
  change (lget_reg (lp_reg (S4 c K)) 0 = 0).
  unfold S4.
  change (lget_reg (lset_word (lp_reg (S3 c K)) 1 (N.of_nat 166)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  unfold S3.
  change (lget_reg (lp_reg (S2 c K)) 0 = 0).
  unfold S2.
  change (lget_reg (lset_word (lp_reg (S1 c K)) 1 (N.of_nat 5)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  unfold S1.
  change (lget_reg (lset_word (lp_reg (S0 c K)) 13 (N.of_nat 1)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 13 _ 0) by lia.
  unfold S0, lget_reg. rewrite lget_regN_regs0. reflexivity.
Qed.

Lemma S10_regN0 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S10 c K)) 0 = 0%N.
Proof.
  intros.
  unfold S10.
  change (lget_regN (lset_word (lp_reg (S9 c K)) 15
    (N.of_nat (S (lp_pc (S9 c K))))) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 15 _ 0) by lia.
  unfold S9.
  change (lget_regN (lset_word (lp_reg (S8 c K)) 11 (N.of_nat 100)) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 11 _ 0) by lia.
  unfold S8.
  change (lget_regN (lp_reg (S7 c K)) 0 = 0%N).
  unfold S7.
  change (lget_regN (lset_word (lp_reg (S6 c K)) 15
    (N.of_nat (S (lp_pc (S6 c K))))) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 15 _ 0) by lia.
  unfold S6.
  change (lget_regN (lp_reg (S5 c K)) 0 = 0%N).
  unfold S5.
  change (lget_regN (lp_reg (S4 c K)) 0 = 0%N).
  unfold S4.
  change (lget_regN (lset_word (lp_reg (S3 c K)) 1 (N.of_nat 166)) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 1 _ 0) by lia.
  unfold S3.
  change (lget_regN (lp_reg (S2 c K)) 0 = 0%N).
  unfold S2.
  change (lget_regN (lset_word (lp_reg (S1 c K)) 1 (N.of_nat 5)) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 1 _ 0) by lia.
  unfold S1.
  change (lget_regN (lset_word (lp_reg (S0 c K)) 13 (N.of_nat 1)) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 13 _ 0) by lia.
  unfold S0. apply lget_regN_regs0.
Qed.

Lemma S10_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S10 c K)) = 16.
Proof.
  intros.
  unfold S10. rewrite lp_exec_reg_length.
  unfold S9. rewrite lp_exec_reg_length.
  unfold S8. rewrite lp_exec_reg_length.
  unfold S7. rewrite lp_exec_reg_length.
  unfold S6. rewrite lp_exec_reg_length.
  unfold S5. rewrite lp_exec_reg_length.
  unfold S4. rewrite lp_exec_reg_length.
  unfold S3. rewrite lp_exec_reg_length.
  unfold S2. rewrite lp_exec_reg_length.
  unfold S1. rewrite lp_exec_reg_length.
  unfold S0. reflexivity.
Qed.

Lemma S11_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S11 c K)) 1 = 0%N.
Proof.
  intros. unfold S11.
  change (lget_regN
    (lset_word (lp_reg (S10 c K)) 1
      (word_payload (mem_get (lp_mem (S10 c K))
        (lget_reg (lp_reg (S10 c K)) 0 + 102)))) 1 = 0%N).
  rewrite (lget_regN_lset_word_eq (lp_reg (S10 c K)) 1
    (word_payload (mem_get (lp_mem (S10 c K))
      (lget_reg (lp_reg (S10 c K)) 0 + 102))))
    by (rewrite S10_length; lia).
  rewrite S10_reg0.
  change (word_payload
    (mem_get (lp_mem (S10 c K)) (0 + 102)) = 0%N).
  replace (0 + 102) with 102 by reflexivity.
  apply halt_payload_after_ten.
Qed.

Lemma S11_regN0 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S11 c K)) 0 = 0%N.
Proof.
  intros. unfold S11.
  change (lget_regN
    (lset_word (lp_reg (S10 c K)) 1
      (word_payload (mem_get (lp_mem (S10 c K))
        (lget_reg (lp_reg (S10 c K)) 0 + 102)))) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq (lp_reg (S10 c K)) 1 _ 0) by lia.
  change (lget_regN (lp_reg (S10 c K)) 0 = 0%N).
  apply S10_regN0.
Qed.

Lemma S12_k :
  forall (c : AddressConfig) K, lp_k (S12 c K) = 2.
Proof.
  intros. unfold S12.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg (S11 c K)) 1)
      (lget_regN (lp_reg (S11 c K)) 0))
    (N.ltb
      (lget_regN (lp_reg (S11 c K)) 1)
      (lget_regN (lp_reg (S11 c K)) 0)) = 2).
  rewrite S11_regN1, S11_regN0.
  reflexivity.
Qed.

Lemma S12_pc :
  forall (c : AddressConfig) K, lp_pc (S12 c K) = 38.
Proof. intros. unfold S12, S11. reflexivity. Qed.

Lemma S13_pc :
  forall (c : AddressConfig) K, lp_pc (S13 c K) = 39.
Proof.
  intros. unfold S13.
  change ((if pred_passes (pred_nat pNE) (lp_k (S12 c K))
           then 78 else S (lp_pc (S12 c K))) = 39).
  rewrite S12_k, S12_pc.
  reflexivity.
Qed.

Print Assumptions S13_pc.


(** ** pc 39: LD 1 0 100 *)

Lemma literal_lp_mem_pLD :
  forall L d a imm, lp_mem (lp_exec L (pLD d a imm)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_mem_pCMP :
  forall L a b, lp_mem (lp_exec L (pCMP a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma literal_lp_mem_pJMP :
  forall L p target, lp_mem (lp_exec L (pJMP p target)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma S9_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S9 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S9, S8, S7, S6, S5, S4, S3, S2, S1, S0.
  apply run100_entry_decode. exact H.
Qed.

Lemma S13_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S13 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S13. rewrite literal_lp_mem_pJMP.
  unfold S12. rewrite literal_lp_mem_pCMP.
  unfold S11. rewrite literal_lp_mem_pLD.
  unfold S10. rewrite literal_lp_mem_pCALL.
  apply S9_decode. exact H.
Qed.

Lemma lp_run_succ :
  forall n L,
    lp_halted L = false ->
    lp_run (S n) L = lp_run n (lp_step L).
Proof.
  intros. cbn [lp_run]. rewrite H. reflexivity.
Qed.

Lemma lp_step_S10 :
  forall (c : AddressConfig) K, lp_step (S10 c K) = S11 c K.
Proof.
  intros. unfold lp_step, S11.
  assert (Hpc : lp_pc (S10 c K) = 36) by reflexivity.
  assert (Hmem : lp_mem (S10 c K) = lp_mem (S9 c K))
    by (unfold S10; apply literal_lp_mem_pCALL).
  rewrite Hpc, Hmem.
  assert (H36 : 36 < 99) by lia.
  rewrite (S9_decode c K 36 H36).
  reflexivity.
Qed.

Lemma lp_step_S11 :
  forall (c : AddressConfig) K, lp_step (S11 c K) = S12 c K.
Proof.
  intros. unfold lp_step, S12.
  assert (Hpc : lp_pc (S11 c K) = 37) by reflexivity.
  assert (Hmem1 : lp_mem (S11 c K) = lp_mem (S10 c K))
    by (unfold S11; apply literal_lp_mem_pLD).
  assert (Hmem2 : lp_mem (S10 c K) = lp_mem (S9 c K))
    by (unfold S10; apply literal_lp_mem_pCALL).
  rewrite Hpc, Hmem1, Hmem2.
  assert (H37 : 37 < 99) by lia.
  rewrite (S9_decode c K 37 H37).
  reflexivity.
Qed.

Lemma lp_step_S12 :
  forall (c : AddressConfig) K, lp_step (S12 c K) = S13 c K.
Proof.
  intros. unfold lp_step, S13.
  assert (Hpc : lp_pc (S12 c K) = 38) by reflexivity.
  assert (Hmem1 : lp_mem (S12 c K) = lp_mem (S11 c K))
    by (unfold S12; apply literal_lp_mem_pCMP).
  assert (Hmem2 : lp_mem (S11 c K) = lp_mem (S10 c K))
    by (unfold S11; apply literal_lp_mem_pLD).
  assert (Hmem3 : lp_mem (S10 c K) = lp_mem (S9 c K))
    by (unfold S10; apply literal_lp_mem_pCALL).
  rewrite Hpc, Hmem1, Hmem2, Hmem3.
  assert (H38 : 38 < 99) by lia.
  rewrite (S9_decode c K 38 H38).
  reflexivity.
Qed.

Lemma lp_run_thirteen_eq :
  forall (c : AddressConfig) K,
    lp_run 13 (lp_load_window c K) = S13 c K.
Proof.
  intros.
  assert (H10 : lp_run 10 (lp_load_window c K) = S10 c K).
  { rewrite (lp_run_ten_eq c K). reflexivity. }
  assert (Hhalt10 : lp_halted (lp_run 10 (lp_load_window c K)) = false).
  { rewrite H10. reflexivity. }
  change (lp_run (10 + 3) (lp_load_window c K) = S13 c K).
  rewrite (lp_run_add 10 3 (lp_load_window c K) Hhalt10).
  rewrite H10.
  rewrite (lp_run_succ 2 (S10 c K)).
  2: reflexivity.
  rewrite (lp_step_S10 c K).
  rewrite (lp_run_succ 1 (S11 c K)).
  2: reflexivity.
  rewrite (lp_step_S11 c K).
  rewrite (lp_run_succ 0 (S12 c K)).
  2: reflexivity.
  rewrite (lp_step_S12 c K).
  cbn [lp_run]. reflexivity.
Qed.

Lemma lp_run_safe_fourteen :
  forall (c : AddressConfig) K,
    lp_run_safe 14 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (13 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_thirteen.
  - rewrite lp_run_thirteen_eq.
    eapply lp_run_safe_one_step.
    + reflexivity.
    + rewrite S13_pc.
      assert (H39 : 39 < 99) by lia.
      rewrite (S13_decode c K 39 H39).
      reflexivity.
    + rewrite S13_pc. reflexivity.
    + apply LPInstrSide_ld; lia.
Qed.

Print Assumptions lp_run_safe_fourteen.
