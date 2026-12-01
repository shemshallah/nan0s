(** * Named prefix states and the halt-cell value

    The raw nested [lp_exec] terms make kernel conversion expensive.
    This module names the first ten prefix states and proves the halt
    cell value with the generic memory projections. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage MinskyNaN16LiteralBridge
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
Definition S15 (c : AddressConfig) (K : nat) : LPState := lp_exec (S14 c K) (pLD 2 0 101).
Definition S16 (c : AddressConfig) (K : nat) : LPState := lp_exec (S15 c K) (pLD 3 0 99).
Definition S17 (c : AddressConfig) (K : nat) : LPState := lp_exec (S16 c K) (pADD 3 3 2).
Definition S18 (c : AddressConfig) (K : nat) : LPState := lp_exec (S17 c K) (pLD 4 3 0).
Definition S19 (c : AddressConfig) (K : nat) : LPState := lp_exec (S18 c K) (pMOVI 5 104).
Definition S20 (c : AddressConfig) (K : nat) : LPState := lp_exec (S19 c K) (pMOVI 6 184).
Definition S21 (c : AddressConfig) (K : nat) : LPState := lp_exec (S20 c K) (pMOVI 8 0).
Definition S22 (c : AddressConfig) (K : nat) : LPState := lp_exec (S21 c K) (pCMP 8 6).
Definition S23 (c : AddressConfig) (K : nat) : LPState := lp_exec (S22 c K) (pJMP pGE 81).
Definition S24 (c : AddressConfig) (K : nat) : LPState := lp_exec (S23 c K) (pSHL 7 8 3).
Definition S25 (c : AddressConfig) (K : nat) : LPState := lp_exec (S24 c K) (pADD 7 7 5).
Definition S26 (c : AddressConfig) (K : nat) : LPState := lp_exec (S25 c K) (pLD 9 7 0).
Definition S27 (c : AddressConfig) (K : nat) : LPState := lp_exec (S26 c K) (pCMP 9 1).
Definition S28 (c : AddressConfig) (K : nat) : LPState := lp_exec (S27 c K) (pJMP pNE 79).
Definition S29 (c : AddressConfig) (K : nat) : LPState := lp_exec (S28 c K) (pADD 8 8 13).
Definition S30 (c : AddressConfig) (K : nat) : LPState := lp_exec (S29 c K) (pJMP pALWAYS 47).
Definition S31 (c : AddressConfig) (K : nat) : LPState := lp_exec (S30 c K) (pCMP 8 6).
Definition S32 (c : AddressConfig) (K : nat) : LPState := lp_exec (S31 c K) (pJMP pGE 81).
Definition S33 (c : AddressConfig) (K : nat) : LPState := lp_exec (S32 c K) (pSHL 7 8 3).
Definition S34 (c : AddressConfig) (K : nat) : LPState := lp_exec (S33 c K) (pADD 7 7 5).
Definition S35 (c : AddressConfig) (K : nat) : LPState := lp_exec (S34 c K) (pLD 9 7 0).
Definition S36 (c : AddressConfig) (K : nat) : LPState := lp_exec (S35 c K) (pCMP 9 1).
Definition S37 (c : AddressConfig) (K : nat) : LPState := lp_exec (S36 c K) (pJMP pNE 79).
Definition S38 (c : AddressConfig) (K : nat) : LPState := lp_exec (S37 c K) (pADD 8 8 13).
Definition S39 (c : AddressConfig) (K : nat) : LPState := lp_exec (S38 c K) (pJMP pALWAYS 47).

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


(** ** Four-step certificate from S10 and the pc 39 entry *)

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

Lemma S10_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S10 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S10. rewrite literal_lp_mem_pCALL.
  apply S9_decode. exact H.
Qed.

Lemma S11_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S11 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S11. rewrite literal_lp_mem_pLD.
  apply S10_decode. exact H.
Qed.

Lemma S12_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S12 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S12. rewrite literal_lp_mem_pCMP.
  apply S11_decode. exact H.
Qed.

Lemma S13_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S13 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S13. rewrite literal_lp_mem_pJMP.
  apply S12_decode. exact H.
Qed.

Lemma pc_S10 : forall (c : AddressConfig) K, lp_pc (S10 c K) = 36.
Proof. reflexivity. Qed.
Lemma pc_S11 : forall (c : AddressConfig) K, lp_pc (S11 c K) = 37.
Proof. reflexivity. Qed.
Lemma pc_S12 : forall (c : AddressConfig) K, lp_pc (S12 c K) = 38.
Proof. reflexivity. Qed.

Lemma lp_run_safe_four_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 4 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 3) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 3 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    + reflexivity.
    + rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    + rewrite (pc_S11 c K). reflexivity.
    + apply LPInstrSide_cmp; lia.
    + change (lp_run_safe 2 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      * reflexivity.
      * rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      * rewrite (pc_S12 c K). reflexivity.
      * apply LPInstrSide_jmp. rewrite S12_k. lia.
      * change (lp_run_safe 1 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        -- reflexivity.
        -- rewrite S13_pc.
           assert (H39 : 39 < 99) by lia.
           rewrite (S13_decode c K 39 H39). reflexivity.
        -- rewrite S13_pc. reflexivity.
        -- apply LPInstrSide_ld; lia.
        -- cbn. exact I.
Qed.

Lemma lp_run_ten_S10 :
  forall (c : AddressConfig) K,
    lp_run 10 (lp_load_window c K) = S10 c K.
Proof.
  intros. rewrite (lp_run_ten_eq c K).
  unfold S10, S9, S8, S7, S6, S5, S4, S3, S2, S1, S0.
  reflexivity.
Qed.

Lemma lp_run_safe_fourteen :
  forall (c : AddressConfig) K,
    lp_run_safe 14 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 4) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_four_from_ten.
Qed.

Print Assumptions lp_run_safe_fourteen.


(** ** Value analysis at pc 40..43 *)

Lemma literal_lp_mem_pADD :
  forall L d a b, lp_mem (lp_exec L (pADD d a b)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma S14_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S14 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S14. rewrite literal_lp_mem_pLD.
  apply S13_decode. exact H.
Qed.

Lemma S15_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S15 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S15. rewrite literal_lp_mem_pLD.
  apply S14_decode. exact H.
Qed.

Lemma S16_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S16 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S16. rewrite literal_lp_mem_pLD.
  apply S15_decode. exact H.
Qed.

Lemma S17_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S17 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S17. rewrite literal_lp_mem_pADD.
  apply S16_decode. exact H.
Qed.

Lemma pc_S14 :
  forall (c : AddressConfig) K, lp_pc (S14 c K) = 40.
Proof.
  intros. unfold S14.
  change (S (lp_pc (S13 c K)) = 40).
  rewrite S13_pc. reflexivity.
Qed.

Lemma pc_S15 :
  forall (c : AddressConfig) K, lp_pc (S15 c K) = 41.
Proof.
  intros. unfold S15.
  change (S (lp_pc (S14 c K)) = 41).
  rewrite pc_S14. reflexivity.
Qed.

Lemma pc_S16 :
  forall (c : AddressConfig) K, lp_pc (S16 c K) = 42.
Proof.
  intros. unfold S16.
  change (S (lp_pc (S15 c K)) = 42).
  rewrite pc_S15. reflexivity.
Qed.

Lemma pc_S17 :
  forall (c : AddressConfig) K, lp_pc (S17 c K) = 43.
Proof.
  intros. unfold S17.
  change (S (lp_pc (S16 c K)) = 43).
  rewrite pc_S16. reflexivity.
Qed.

(** ** Register and cell values for the ADD bound *)

Lemma S2_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S2 c K)) 0 = 0.
Proof. intros. unfold S2, S1, S0. apply after_two_movi_reg0. Qed.

Lemma MemP_wf_S2 :
  forall (c : AddressConfig) K, MemP_wf (lp_mem (S2 c K)).
Proof.
  intros. unfold S2, S1, S0.
  apply lp_exec_mem_wf. apply lp_exec_mem_wf. apply MemP_wf_lp_load_tape.
Qed.

Lemma MemP_wf_S4 :
  forall (c : AddressConfig) K, MemP_wf (lp_mem (S4 c K)).
Proof. intros. unfold S4, S3, S2, S1, S0. apply MemP_wf_after_four. Qed.

Lemma S4_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S4 c K)) 0 = 0.
Proof. intros. unfold S4, S3, S2, S1, S0. apply after_movi166_reg0. Qed.

Lemma S3_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S3 c K)) = 16.
Proof.
  intros. unfold S3. rewrite lp_exec_reg_length.
  unfold S2. rewrite lp_exec_reg_length.
  unfold S1. rewrite lp_exec_reg_length.
  unfold S0. reflexivity.
Qed.

Lemma S4_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S4 c K)) 1 = 166%N.
Proof.
  intros. unfold S4.
  change (lget_regN (lset_word (lp_reg (S3 c K)) 1 (N.of_nat 166)) 1 = 166%N).
  rewrite (lget_regN_lset_word_eq _ 1 _) by (rewrite S3_length; lia).
  reflexivity.
Qed.

Lemma mem_get_101_S5 :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S5 c K)) 101 = nan_mkwordN 166%N 10.
Proof.
  intros. unfold S5. rewrite literal_lp_mem_pST.
  assert (Haddr : lget_reg (lp_reg (S4 c K)) 0 + 101 = 101).
  { rewrite S4_reg0. reflexivity. }
  rewrite Haddr.
  assert (Hval :
    nan_mkwordN (lget_regN (lp_reg (S4 c K)) 1) 10 =
    nan_mkwordN 166%N 10).
  { rewrite S4_regN1. reflexivity. }
  rewrite Hval.
  apply mem_get_mem_set_eq.
  - apply MemP_wf_S4.
  - lia.
Qed.

Lemma mem_get_S14_eq_S5 :
  forall (c : AddressConfig) K a,
    a <> 102 -> a <> 103 ->
    mem_get (lp_mem (S14 c K)) a = mem_get (lp_mem (S5 c K)) a.
Proof.
  intros c K a H102 H103.
  unfold S14. rewrite literal_lp_mem_pLD.
  unfold S13. rewrite literal_lp_mem_pJMP.
  unfold S12. rewrite literal_lp_mem_pCMP.
  unfold S11. rewrite literal_lp_mem_pLD.
  unfold S10. rewrite literal_lp_mem_pCALL.
  unfold S9. rewrite literal_lp_mem_pMOVI.
  unfold S8. rewrite literal_lp_mem_pST.
  assert (H8 : mem_get
    (mem_set (lp_mem (S7 c K))
      (lget_reg (lp_reg (S7 c K)) 0 + 103)
      (nan_mkwordN (lget_regN (lp_reg (S7 c K)) 15) 10)) a =
    mem_get (lp_mem (S7 c K)) a).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S7.
    - rewrite S7_reg0. lia.
    - rewrite S7_reg0. lia. }
  rewrite H8.
  unfold S7. rewrite literal_lp_mem_pCALL.
  unfold S6. rewrite literal_lp_mem_pST.
  assert (H6 : mem_get
    (mem_set (lp_mem (S5 c K))
      (lget_reg (lp_reg (S5 c K)) 0 + 102)
      (nan_mkwordN (lget_regN (lp_reg (S5 c K)) 0) 10)) a =
    mem_get (lp_mem (S5 c K)) a).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S5.
    - rewrite S5_reg0. lia.
    - rewrite S5_reg0. lia. }
  rewrite H6. reflexivity.
Qed.

Lemma S13_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S13 c K)) 0 = 0.
Proof.
  intros. unfold S13.
  change (lget_reg (lp_reg (S12 c K)) 0 = 0).
  unfold S12.
  change (lget_reg (lp_reg (S11 c K)) 0 = 0).
  unfold S11.
  change (lget_reg
    (lset_word (lp_reg (S10 c K)) 1
      (word_payload (mem_get (lp_mem (S10 c K))
        (lget_reg (lp_reg (S10 c K)) 0 + 102)))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  apply S10_reg0.
Qed.

Lemma S13_regN0 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S13 c K)) 0 = 0%N.
Proof.
  intros. unfold S13.
  change (lget_regN (lp_reg (S12 c K)) 0 = 0%N).
  unfold S12.
  change (lget_regN (lp_reg (S11 c K)) 0 = 0%N).
  unfold S11.
  change (lget_regN
    (lset_word (lp_reg (S10 c K)) 1
      (word_payload (mem_get (lp_mem (S10 c K))
        (lget_reg (lp_reg (S10 c K)) 0 + 102)))) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 1 _ 0) by lia.
  apply S10_regN0.
Qed.

Lemma S14_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S14 c K)) 0 = 0.
Proof.
  intros. unfold S14.
  change (lget_reg
    (lset_word (lp_reg (S13 c K)) 1
      (word_payload (mem_get (lp_mem (S13 c K))
        (lget_reg (lp_reg (S13 c K)) 0 + 100)))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  apply S13_reg0.
Qed.

Lemma S14_regN0 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S14 c K)) 0 = 0%N.
Proof.
  intros. unfold S14.
  change (lget_regN
    (lset_word (lp_reg (S13 c K)) 1
      (word_payload (mem_get (lp_mem (S13 c K))
        (lget_reg (lp_reg (S13 c K)) 0 + 100)))) 0 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 1 _ 0) by lia.
  apply S13_regN0.
Qed.

Lemma S14_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S14 c K)) = 16.
Proof.
  intros. unfold S14. rewrite lp_exec_reg_length.
  unfold S13. rewrite lp_exec_reg_length.
  unfold S12. rewrite lp_exec_reg_length.
  unfold S11. rewrite lp_exec_reg_length.
  apply S10_length.
Qed.

Lemma S15_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S15 c K)) = 16.
Proof.
  intros. unfold S15. rewrite lp_exec_reg_length.
  apply S14_length.
Qed.

Lemma mem_get_99_S5 :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S5 c K)) 99 = mem_get (lp_mem (S0 c K)) 99.
Proof.
  intros.
  unfold S5. rewrite literal_lp_mem_pST.
  assert (H5 : lget_reg (lp_reg (S4 c K)) 0 + 101 = 101)
    by (rewrite S4_reg0; reflexivity).
  rewrite H5.
  assert (H5' : mem_get
    (mem_set (lp_mem (S4 c K)) 101
      (nan_mkwordN (lget_regN (lp_reg (S4 c K)) 1) 10)) 99 =
    mem_get (lp_mem (S4 c K)) 99).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S4.
    - lia.
    - lia. }
  rewrite H5'.
  unfold S4. rewrite literal_lp_mem_pMOVI.
  unfold S3. rewrite literal_lp_mem_pST.
  assert (H3 : lget_reg (lp_reg (S2 c K)) 0 + 100 = 100)
    by (rewrite S2_reg0; reflexivity).
  rewrite H3.
  assert (H3' : mem_get
    (mem_set (lp_mem (S2 c K)) 100
      (nan_mkwordN (lget_regN (lp_reg (S2 c K)) 1) 10)) 99 =
    mem_get (lp_mem (S2 c K)) 99).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S2.
    - lia.
    - lia. }
  rewrite H3'.
  unfold S2. rewrite literal_lp_mem_pMOVI.
  unfold S1. rewrite literal_lp_mem_pMOVI.
  reflexivity.
Qed.

Lemma tape_base_payload :
  forall (c : AddressConfig) K,
    word_payload (mem_get (lp_mem (S0 c K)) 99) = 4096%N.
Proof.
  intros. unfold S0.
  rewrite mem_get_lp_load_window_lt by (unfold fixture_tape_base; lia).
  rewrite mem_get_reset by lia.
  change (word_payload (literal_word_at 99) = 4096%N).
  vm_compute. reflexivity.
Qed.

Lemma S15_reg0 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S15 c K)) 0 = 0.
Proof.
  intros. unfold S15.
  change (lget_reg
    (lset_word (lp_reg (S14 c K)) 2
      (word_payload (mem_get (lp_mem (S14 c K))
        (lget_reg (lp_reg (S14 c K)) 0 + 101)))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 2 _ 0) by lia.
  apply S14_reg0.
Qed.

Lemma S15_regN2 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S15 c K)) 2 = 166%N.
Proof.
  intros. unfold S15.
  change (lget_regN
    (lset_word (lp_reg (S14 c K)) 2
      (word_payload (mem_get (lp_mem (S14 c K))
        (lget_reg (lp_reg (S14 c K)) 0 + 101)))) 2 = 166%N).
  rewrite (lget_regN_lset_word_eq _ 2 _) by (rewrite S14_length; lia).
  rewrite S14_reg0.
  change (word_payload (mem_get (lp_mem (S14 c K)) (0 + 101)) = 166%N).
  replace (0 + 101) with 101 by reflexivity.
  rewrite (mem_get_S14_eq_S5 c K 101) by lia.
  rewrite mem_get_101_S5.
  rewrite nan_mkwordN_payload.
  reflexivity.
Qed.

Lemma S16_regN2 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S16 c K)) 2 = 166%N.
Proof.
  intros. unfold S16.
  change (lget_regN
    (lset_word (lp_reg (S15 c K)) 3
      (word_payload (mem_get (lp_mem (S15 c K))
        (lget_reg (lp_reg (S15 c K)) 0 + 99)))) 2 = 166%N).
  rewrite (lget_regN_lset_word_neq _ 3 _ 2) by lia.
  apply S15_regN2.
Qed.

Lemma S16_regN3 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S16 c K)) 3 = 4096%N.
Proof.
  intros. unfold S16.
  change (lget_regN
    (lset_word (lp_reg (S15 c K)) 3
      (word_payload (mem_get (lp_mem (S15 c K))
        (lget_reg (lp_reg (S15 c K)) 0 + 99)))) 3 = 4096%N).
  rewrite (lget_regN_lset_word_eq _ 3 _) by (rewrite S15_length; lia).
  rewrite S15_reg0.
  change (word_payload (mem_get (lp_mem (S15 c K)) (0 + 99)) = 4096%N).
  replace (0 + 99) with 99 by reflexivity.
  unfold S15. rewrite literal_lp_mem_pLD.
  rewrite (mem_get_S14_eq_S5 c K 99) by lia.
  rewrite mem_get_99_S5.
  apply tape_base_payload.
Qed.

Lemma LPInstrSide_add_local :
  forall L d a b,
    d < 16 -> d <> 15 -> a < 16 -> b < 16 ->
    N.to_nat (lget_regN (lp_reg L) a) +
      N.to_nat (lget_regN (lp_reg L) b) < 2 ^ 32 ->
    LPInstrSide L (pADD d a b).
Proof. intros. unfold LPInstrSide. repeat split; assumption. Qed.

Lemma N_to_nat_4096 : N.to_nat 4096%N = 4096.
Proof. reflexivity. Qed.

Lemma N_to_nat_166 : N.to_nat 166%N = 166.
Proof. reflexivity. Qed.

Lemma add_bound_small : 4096 + 166 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 13).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

(** ** Eight-step certificate from S10 through pc 43 *)

Lemma lp_run_safe_eight_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 8 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 7) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 7 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    + reflexivity.
    + rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    + rewrite (pc_S11 c K). reflexivity.
    + apply LPInstrSide_cmp; lia.
    + change (lp_run_safe 6 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      * reflexivity.
      * rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      * rewrite (pc_S12 c K). reflexivity.
      * apply LPInstrSide_jmp. rewrite S12_k. lia.
      * change (lp_run_safe 5 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        -- reflexivity.
        -- rewrite S13_pc.
           assert (H39 : 39 < 99) by lia.
           rewrite (S13_decode c K 39 H39). reflexivity.
        -- rewrite S13_pc. reflexivity.
        -- apply LPInstrSide_ld; lia.
        -- change (lp_run_safe 4 (S14 c K) fixture_prog_full).
           eapply lp_run_safe_S.
           ++ reflexivity.
           ++ rewrite (pc_S14 c K).
              assert (H40 : 40 < 99) by lia.
              rewrite (S14_decode c K 40 H40). reflexivity.
           ++ rewrite (pc_S14 c K). reflexivity.
           ++ apply LPInstrSide_ld; lia.
           ++ change (lp_run_safe 3 (S15 c K) fixture_prog_full).
              eapply lp_run_safe_S.
              ** reflexivity.
              ** rewrite (pc_S15 c K).
                 assert (H41 : 41 < 99) by lia.
                 rewrite (S15_decode c K 41 H41). reflexivity.
              ** rewrite (pc_S15 c K). reflexivity.
              ** apply LPInstrSide_ld; lia.
              ** change (lp_run_safe 2 (S16 c K) fixture_prog_full).
                 eapply lp_run_safe_S.
                 --- reflexivity.
                 --- rewrite (pc_S16 c K).
                     assert (H42 : 42 < 99) by lia.
                     rewrite (S16_decode c K 42 H42). reflexivity.
                 --- rewrite (pc_S16 c K). reflexivity.
                 --- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                     rewrite S16_regN3, S16_regN2.
                     rewrite N_to_nat_4096, N_to_nat_166.
                     apply add_bound_small.
                 --- change (lp_run_safe 1 (S17 c K) fixture_prog_full).
                     eapply lp_run_safe_S.
                     +++ reflexivity.
                     +++ rewrite (pc_S17 c K).
                         assert (H43 : 43 < 99) by lia.
                         rewrite (S17_decode c K 43 H43). reflexivity.
                     +++ rewrite (pc_S17 c K). reflexivity.
                     +++ apply LPInstrSide_ld; lia.
                     +++ change (lp_run_safe 0 (S18 c K) fixture_prog_full).
                         cbn. exact I.
Qed.

Lemma lp_run_safe_eighteen :
  forall (c : AddressConfig) K,
    lp_run_safe 18 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 8) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_eight_from_ten.
Qed.

Print Assumptions S16_regN3.
Print Assumptions pc_S17.
Print Assumptions lp_run_safe_eighteen.


(** ** Value analysis at pc 44..51 *)

Lemma literal_lp_mem_pSHL :
  forall L d a imm, lp_mem (lp_exec L (pSHL d a imm)) = lp_mem L.
Proof. reflexivity. Qed.

Lemma S18_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S18 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S18. rewrite literal_lp_mem_pLD.
  apply S17_decode. exact H.
Qed.

Lemma S19_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S19 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S19. rewrite literal_lp_mem_pMOVI.
  apply S18_decode. exact H.
Qed.

Lemma S20_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S20 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S20. rewrite literal_lp_mem_pMOVI.
  apply S19_decode. exact H.
Qed.

Lemma S21_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S21 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S21. rewrite literal_lp_mem_pMOVI.
  apply S20_decode. exact H.
Qed.

Lemma S22_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S22 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S22. rewrite literal_lp_mem_pCMP.
  apply S21_decode. exact H.
Qed.

Lemma S23_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S23 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S23. rewrite literal_lp_mem_pJMP.
  apply S22_decode. exact H.
Qed.

Lemma S24_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S24 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S24. rewrite literal_lp_mem_pSHL.
  apply S23_decode. exact H.
Qed.

Lemma S25_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S25 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S25. rewrite literal_lp_mem_pADD.
  apply S24_decode. exact H.
Qed.

Lemma pc_S18 :
  forall (c : AddressConfig) K, lp_pc (S18 c K) = 44.
Proof.
  intros. unfold S18.
  change (S (lp_pc (S17 c K)) = 44).
  rewrite pc_S17. reflexivity.
Qed.

Lemma pc_S19 :
  forall (c : AddressConfig) K, lp_pc (S19 c K) = 45.
Proof.
  intros. unfold S19.
  change (S (lp_pc (S18 c K)) = 45).
  rewrite pc_S18. reflexivity.
Qed.

Lemma pc_S20 :
  forall (c : AddressConfig) K, lp_pc (S20 c K) = 46.
Proof.
  intros. unfold S20.
  change (S (lp_pc (S19 c K)) = 46).
  rewrite pc_S19. reflexivity.
Qed.

Lemma pc_S21 :
  forall (c : AddressConfig) K, lp_pc (S21 c K) = 47.
Proof.
  intros. unfold S21.
  change (S (lp_pc (S20 c K)) = 47).
  rewrite pc_S20. reflexivity.
Qed.

Lemma pc_S22 :
  forall (c : AddressConfig) K, lp_pc (S22 c K) = 48.
Proof.
  intros. unfold S22.
  change (S (lp_pc (S21 c K)) = 48).
  rewrite pc_S21. reflexivity.
Qed.

(** ** Register values through pc 51 *)

Lemma S18_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S18 c K)) = 16.
Proof.
  intros. unfold S18. rewrite lp_exec_reg_length.
  unfold S17. rewrite lp_exec_reg_length.
  unfold S16. rewrite lp_exec_reg_length.
  apply S15_length.
Qed.

Lemma S19_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S19 c K)) = 16.
Proof.
  intros. unfold S19. rewrite lp_exec_reg_length.
  apply S18_length.
Qed.

Lemma S20_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S20 c K)) = 16.
Proof.
  intros. unfold S20. rewrite lp_exec_reg_length.
  apply S19_length.
Qed.

Lemma S21_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S21 c K)) = 16.
Proof.
  intros. unfold S21. rewrite lp_exec_reg_length.
  apply S20_length.
Qed.

Lemma S22_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S22 c K)) = 16.
Proof.
  intros. unfold S22. rewrite lp_exec_reg_length.
  apply S21_length.
Qed.

Lemma S23_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S23 c K)) = 16.
Proof.
  intros. unfold S23. rewrite lp_exec_reg_length.
  apply S22_length.
Qed.

Lemma S19_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S19 c K)) 5 = 104%N.
Proof.
  intros. unfold S19.
  change (lget_regN
    (lset_word (lp_reg (S18 c K)) 5 (N.of_nat 104)) 5 = 104%N).
  rewrite (lget_regN_lset_word_eq _ 5 _) by (rewrite S18_length; lia).
  reflexivity.
Qed.

Lemma S20_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S20 c K)) 5 = 104%N.
Proof.
  intros. unfold S20.
  change (lget_regN
    (lset_word (lp_reg (S19 c K)) 6 (N.of_nat 184)) 5 = 104%N).
  rewrite (lget_regN_lset_word_neq _ 6 _ 5) by lia.
  apply S19_regN5.
Qed.

Lemma S20_regN6 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S20 c K)) 6 = 184%N.
Proof.
  intros. unfold S20.
  change (lget_regN
    (lset_word (lp_reg (S19 c K)) 6 (N.of_nat 184)) 6 = 184%N).
  rewrite (lget_regN_lset_word_eq _ 6 _) by (rewrite S19_length; lia).
  reflexivity.
Qed.

Lemma S21_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S21 c K)) 5 = 104%N.
Proof.
  intros. unfold S21.
  change (lget_regN
    (lset_word (lp_reg (S20 c K)) 8 (N.of_nat 0)) 5 = 104%N).
  rewrite (lget_regN_lset_word_neq _ 8 _ 5) by lia.
  apply S20_regN5.
Qed.

Lemma S21_regN6 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S21 c K)) 6 = 184%N.
Proof.
  intros. unfold S21.
  change (lget_regN
    (lset_word (lp_reg (S20 c K)) 8 (N.of_nat 0)) 6 = 184%N).
  rewrite (lget_regN_lset_word_neq _ 8 _ 6) by lia.
  apply S20_regN6.
Qed.

Lemma S21_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S21 c K)) 8 = 0%N.
Proof.
  intros. unfold S21.
  change (lget_regN
    (lset_word (lp_reg (S20 c K)) 8 (N.of_nat 0)) 8 = 0%N).
  rewrite (lget_regN_lset_word_eq _ 8 _) by (rewrite S20_length; lia).
  reflexivity.
Qed.

Lemma S22_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S22 c K)) 8 = 0%N.
Proof.
  intros. unfold S22.
  change (lget_regN (lp_reg (S21 c K)) 8 = 0%N).
  apply S21_regN8.
Qed.

Lemma S22_regN6 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S22 c K)) 6 = 184%N.
Proof.
  intros. unfold S22.
  change (lget_regN (lp_reg (S21 c K)) 6 = 184%N).
  apply S21_regN6.
Qed.

Lemma S22_k :
  forall (c : AddressConfig) K, lp_k (S22 c K) = 1.
Proof.
  intros. unfold S22.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg (S21 c K)) 8)
      (lget_regN (lp_reg (S21 c K)) 6))
    (N.ltb
      (lget_regN (lp_reg (S21 c K)) 8)
      (lget_regN (lp_reg (S21 c K)) 6)) = 1).
  rewrite S21_regN8, S21_regN6.
  reflexivity.
Qed.

Lemma pc_S23 :
  forall (c : AddressConfig) K, lp_pc (S23 c K) = 49.
Proof.
  intros. unfold S23.
  change ((if pred_passes (pred_nat pGE) (lp_k (S22 c K))
           then 81 else S (lp_pc (S22 c K))) = 49).
  rewrite S22_k, pc_S22.
  reflexivity.
Qed.

Lemma S23_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S23 c K)) 8 = 0%N.
Proof.
  intros. unfold S23.
  change (lget_regN (lp_reg (S22 c K)) 8 = 0%N).
  apply S22_regN8.
Qed.

Lemma S23_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S23 c K)) 5 = 104%N.
Proof.
  intros. unfold S23.
  change (lget_regN (lp_reg (S22 c K)) 5 = 104%N).
  unfold S22.
  change (lget_regN (lp_reg (S21 c K)) 5 = 104%N).
  apply S21_regN5.
Qed.

Lemma pc_S24 :
  forall (c : AddressConfig) K, lp_pc (S24 c K) = 50.
Proof.
  intros. unfold S24.
  change (S (lp_pc (S23 c K)) = 50).
  rewrite pc_S23. reflexivity.
Qed.

Lemma S24_regN7 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S24 c K)) 7 = 0%N.
Proof.
  intros. unfold S24.
  change (lget_regN
    (lset_word (lp_reg (S23 c K)) 7
      (shl32N (lget_regN (lp_reg (S23 c K)) 8) (3 mod 32))) 7 = 0%N).
  rewrite (lget_regN_lset_word_eq _ 7 _) by (rewrite S23_length; lia).
  rewrite S23_regN8.
  reflexivity.
Qed.

Lemma S24_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S24 c K)) 5 = 104%N.
Proof.
  intros. unfold S24.
  change (lget_regN
    (lset_word (lp_reg (S23 c K)) 7
      (shl32N (lget_regN (lp_reg (S23 c K)) 8) (3 mod 32))) 5 = 104%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 5) by lia.
  apply S23_regN5.
Qed.

Lemma pc_S25 :
  forall (c : AddressConfig) K, lp_pc (S25 c K) = 51.
Proof.
  intros. unfold S25.
  change (S (lp_pc (S24 c K)) = 51).
  rewrite pc_S24. reflexivity.
Qed.

Lemma N_to_nat_104 : N.to_nat 104%N = 104.
Proof. reflexivity. Qed.

Lemma zero_lt_two32 : 0 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with 1.
  - lia.
  - apply Nat.lt_le_incl. exact one_lt_two32.
Qed.

Lemma LPInstrSide_shl_local :
  forall L d a imm,
    d < 16 -> d <> 15 -> a < 16 -> imm < 32 ->
    N.to_nat (lget_regN (lp_reg L) a) * 2 ^ imm < 2 ^ 32 ->
    LPInstrSide L (pSHL d a imm).
Proof. intros. unfold LPInstrSide. repeat split; assumption. Qed.

(** ** Sixteen-step certificate from S10 through pc 51 *)

Lemma lp_run_safe_sixteen_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 16 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 15) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 15 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    + reflexivity.
    + rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    + rewrite (pc_S11 c K). reflexivity.
    + apply LPInstrSide_cmp; lia.
    + change (lp_run_safe 14 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      * reflexivity.
      * rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      * rewrite (pc_S12 c K). reflexivity.
      * apply LPInstrSide_jmp. rewrite S12_k. lia.
      * change (lp_run_safe 13 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        -- reflexivity.
        -- rewrite S13_pc.
           assert (H39 : 39 < 99) by lia.
           rewrite (S13_decode c K 39 H39). reflexivity.
        -- rewrite S13_pc. reflexivity.
        -- apply LPInstrSide_ld; lia.
        -- change (lp_run_safe 12 (S14 c K) fixture_prog_full).
           eapply lp_run_safe_S.
           ++ reflexivity.
           ++ rewrite (pc_S14 c K).
              assert (H40 : 40 < 99) by lia.
              rewrite (S14_decode c K 40 H40). reflexivity.
           ++ rewrite (pc_S14 c K). reflexivity.
           ++ apply LPInstrSide_ld; lia.
           ++ change (lp_run_safe 11 (S15 c K) fixture_prog_full).
              eapply lp_run_safe_S.
              ** reflexivity.
              ** rewrite (pc_S15 c K).
                 assert (H41 : 41 < 99) by lia.
                 rewrite (S15_decode c K 41 H41). reflexivity.
              ** rewrite (pc_S15 c K). reflexivity.
              ** apply LPInstrSide_ld; lia.
              ** change (lp_run_safe 10 (S16 c K) fixture_prog_full).
                 eapply lp_run_safe_S.
                 --- reflexivity.
                 --- rewrite (pc_S16 c K).
                     assert (H42 : 42 < 99) by lia.
                     rewrite (S16_decode c K 42 H42). reflexivity.
                 --- rewrite (pc_S16 c K). reflexivity.
                 --- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                     rewrite S16_regN3, S16_regN2.
                     rewrite N_to_nat_4096, N_to_nat_166.
                     apply add_bound_small.
                 --- change (lp_run_safe 9 (S17 c K) fixture_prog_full).
                     eapply lp_run_safe_S.
                     +++ reflexivity.
                     +++ rewrite (pc_S17 c K).
                         assert (H43 : 43 < 99) by lia.
                         rewrite (S17_decode c K 43 H43). reflexivity.
                     +++ rewrite (pc_S17 c K). reflexivity.
                     +++ apply LPInstrSide_ld; lia.
                     +++ change (lp_run_safe 8 (S18 c K) fixture_prog_full).
                         eapply lp_run_safe_S.
                         *** reflexivity.
                         *** rewrite (pc_S18 c K).
                             assert (H44 : 44 < 99) by lia.
                             rewrite (S18_decode c K 44 H44). reflexivity.
                         *** rewrite (pc_S18 c K). reflexivity.
                         *** apply LPInstrSide_movi; [lia|lia|].
                             apply Nat.lt_le_trans with 256.
                             { apply Nat.ltb_lt. vm_compute. reflexivity. }
                             { exact le_256_two32. }
                         *** change (lp_run_safe 7 (S19 c K) fixture_prog_full).
                             eapply lp_run_safe_S.
                             ---- reflexivity.
                             ---- rewrite (pc_S19 c K).
                                  assert (H45 : 45 < 99) by lia.
                                  rewrite (S19_decode c K 45 H45). reflexivity.
                             ---- rewrite (pc_S19 c K). reflexivity.
                             ---- apply LPInstrSide_movi; [lia|lia|].
                                  apply Nat.lt_le_trans with 256.
                                  { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                  { exact le_256_two32. }
                             ---- change (lp_run_safe 6 (S20 c K) fixture_prog_full).
                                  eapply lp_run_safe_S.
                                  ++++ reflexivity.
                                  ++++ rewrite (pc_S20 c K).
                                       assert (H46 : 46 < 99) by lia.
                                       rewrite (S20_decode c K 46 H46). reflexivity.
                                  ++++ rewrite (pc_S20 c K). reflexivity.
                                  ++++ apply LPInstrSide_movi; [lia|lia|].
                                       apply Nat.lt_le_trans with 256.
                                       { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                       { exact le_256_two32. }
                                  ++++ change (lp_run_safe 5 (S21 c K) fixture_prog_full).
                                       eapply lp_run_safe_S.
                                       **** reflexivity.
                                       **** rewrite (pc_S21 c K).
                                            assert (H47 : 47 < 99) by lia.
                                            rewrite (S21_decode c K 47 H47). reflexivity.
                                       **** rewrite (pc_S21 c K). reflexivity.
                                       **** apply LPInstrSide_cmp; lia.
                                       **** change (lp_run_safe 4 (S22 c K) fixture_prog_full).
                                            eapply lp_run_safe_S.
                                            ----- reflexivity.
                                            ----- rewrite (pc_S22 c K).
                                                  assert (H48 : 48 < 99) by lia.
                                                  rewrite (S22_decode c K 48 H48). reflexivity.
                                            ----- rewrite (pc_S22 c K). reflexivity.
                                            ----- apply LPInstrSide_jmp. rewrite S22_k. lia.
                                            ----- change (lp_run_safe 3 (S23 c K) fixture_prog_full).
                                                  eapply lp_run_safe_S.
                                                  +++++ reflexivity.
                                                  +++++ rewrite (pc_S23 c K).
                                                        assert (H49 : 49 < 99) by lia.
                                                        rewrite (S23_decode c K 49 H49). reflexivity.
                                                  +++++ rewrite (pc_S23 c K). reflexivity.
                                                  +++++ apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
                                                        rewrite S23_regN8.
                                                        change (0 < 2 ^ 32).
                                                        exact zero_lt_two32.
                                                  +++++ change (lp_run_safe 2 (S24 c K) fixture_prog_full).
                                                        eapply lp_run_safe_S.
                                                        ****** reflexivity.
                                                        ****** rewrite (pc_S24 c K).
                                                               assert (H50 : 50 < 99) by lia.
                                                               rewrite (S24_decode c K 50 H50). reflexivity.
                                                        ****** rewrite (pc_S24 c K). reflexivity.
                                                        ****** apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                                               rewrite S24_regN7, S24_regN5, N_to_nat_104.
                                                               change (0 + 104 < 2 ^ 32).
                                                               apply Nat.lt_le_trans with 256.
                                                               { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                                               { exact le_256_two32. }
                                                        ****** change (lp_run_safe 1 (S25 c K) fixture_prog_full).
                                                               eapply lp_run_safe_S.
                                                               ------- reflexivity.
                                                               ------- rewrite (pc_S25 c K).
                                                                       assert (H51 : 51 < 99) by lia.
                                                                       rewrite (S25_decode c K 51 H51). reflexivity.
                                                               ------- rewrite (pc_S25 c K). reflexivity.
                                                               ------- apply LPInstrSide_ld; lia.
                                                               ------- change (lp_run_safe 0 (S26 c K) fixture_prog_full).
                                                                       cbn. exact I.
Qed.

Lemma lp_run_safe_twenty_six :
  forall (c : AddressConfig) K,
    lp_run_safe 26 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 16) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_sixteen_from_ten.
Qed.

Print Assumptions S22_k.
Print Assumptions S24_regN7.
Print Assumptions lp_run_safe_twenty_six.


(** ** First scan test: row 0 versus the state register *)

Lemma S1_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S1 c K)) = 16.
Proof.
  intros. unfold S1. rewrite lp_exec_reg_length.
  unfold S0. reflexivity.
Qed.

Lemma S2_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S2 c K)) 1 = 5%N.
Proof.
  intros. unfold S2.
  change (lget_regN (lset_word (lp_reg (S1 c K)) 1 (N.of_nat 5)) 1 = 5%N).
  rewrite (lget_regN_lset_word_eq _ 1 _) by (rewrite S1_length; lia).
  reflexivity.
Qed.

Lemma mem_get_100_S3 :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S3 c K)) 100 = nan_mkwordN 5%N 10.
Proof.
  intros. unfold S3. rewrite literal_lp_mem_pST.
  assert (Haddr : lget_reg (lp_reg (S2 c K)) 0 + 100 = 100).
  { rewrite S2_reg0. reflexivity. }
  rewrite Haddr.
  assert (Hval :
    nan_mkwordN (lget_regN (lp_reg (S2 c K)) 1) 10 =
    nan_mkwordN 5%N 10).
  { rewrite S2_regN1. reflexivity. }
  rewrite Hval.
  apply mem_get_mem_set_eq.
  - apply MemP_wf_S2.
  - lia.
Qed.

Lemma mem_get_100_S14 :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S14 c K)) 100 = nan_mkwordN 5%N 10.
Proof.
  intros.
  rewrite (mem_get_S14_eq_S5 c K 100) by lia.
  unfold S5. rewrite literal_lp_mem_pST.
  assert (Haddr : lget_reg (lp_reg (S4 c K)) 0 + 101 = 101)
    by (rewrite S4_reg0; reflexivity).
  rewrite Haddr.
  assert (Hstep : mem_get
    (mem_set (lp_mem (S4 c K)) 101
      (nan_mkwordN (lget_regN (lp_reg (S4 c K)) 1) 10)) 100 =
    mem_get (lp_mem (S4 c K)) 100).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S4.
    - lia.
    - lia. }
  rewrite Hstep.
  unfold S4. rewrite literal_lp_mem_pMOVI.
  apply mem_get_100_S3.
Qed.

Lemma S13_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S13 c K)) = 16.
Proof.
  intros. unfold S13. rewrite lp_exec_reg_length.
  unfold S12. rewrite lp_exec_reg_length.
  unfold S11. rewrite lp_exec_reg_length.
  apply S10_length.
Qed.

Lemma S14_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S14 c K)) 1 = 5%N.
Proof.
  intros. unfold S14.
  change (lget_regN
    (lset_word (lp_reg (S13 c K)) 1
      (word_payload (mem_get (lp_mem (S13 c K))
        (lget_reg (lp_reg (S13 c K)) 0 + 100)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_eq _ 1 _) by (rewrite S13_length; lia).
  rewrite S13_reg0.
  change (word_payload (mem_get (lp_mem (S13 c K)) (0 + 100)) = 5%N).
  replace (0 + 100) with 100 by reflexivity.
  rewrite <- (literal_lp_mem_pLD (S13 c K) 1 0 100).
  change (word_payload (mem_get (lp_mem (S14 c K)) 100) = 5%N).
  rewrite mem_get_100_S14.
  rewrite nan_mkwordN_payload.
  reflexivity.
Qed.

Lemma S15_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S15 c K)) 1 = 5%N.
Proof.
  intros. unfold S15.
  change (lget_regN
    (lset_word (lp_reg (S14 c K)) 2
      (word_payload (mem_get (lp_mem (S14 c K))
        (lget_reg (lp_reg (S14 c K)) 0 + 101)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 2 _ 1) by lia.
  apply S14_regN1.
Qed.

Lemma S16_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S16 c K)) 1 = 5%N.
Proof.
  intros. unfold S16.
  change (lget_regN
    (lset_word (lp_reg (S15 c K)) 3
      (word_payload (mem_get (lp_mem (S15 c K))
        (lget_reg (lp_reg (S15 c K)) 0 + 99)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 3 _ 1) by lia.
  apply S15_regN1.
Qed.

Lemma S17_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S17 c K)) 1 = 5%N.
Proof.
  intros. unfold S17.
  change (lget_regN
    (lset_word (lp_reg (S16 c K)) 3
      (mod32N (N.add (lget_regN (lp_reg (S16 c K)) 3)
                      (lget_regN (lp_reg (S16 c K)) 2)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 3 _ 1) by lia.
  apply S16_regN1.
Qed.

Lemma S18_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S18 c K)) 1 = 5%N.
Proof.
  intros. unfold S18.
  change (lget_regN
    (lset_word (lp_reg (S17 c K)) 4
      (word_payload (mem_get (lp_mem (S17 c K))
        (lget_reg (lp_reg (S17 c K)) 3 + 0)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 4 _ 1) by lia.
  apply S17_regN1.
Qed.

Lemma S19_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S19 c K)) 1 = 5%N.
Proof.
  intros. unfold S19.
  change (lget_regN
    (lset_word (lp_reg (S18 c K)) 5 (N.of_nat 104)) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 5 _ 1) by lia.
  apply S18_regN1.
Qed.

Lemma S20_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S20 c K)) 1 = 5%N.
Proof.
  intros. unfold S20.
  change (lget_regN
    (lset_word (lp_reg (S19 c K)) 6 (N.of_nat 184)) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 6 _ 1) by lia.
  apply S19_regN1.
Qed.

Lemma S21_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S21 c K)) 1 = 5%N.
Proof.
  intros. unfold S21.
  change (lget_regN
    (lset_word (lp_reg (S20 c K)) 8 (N.of_nat 0)) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  apply S20_regN1.
Qed.

Lemma S22_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S22 c K)) 1 = 5%N.
Proof.
  intros. unfold S22.
  change (lget_regN (lp_reg (S21 c K)) 1 = 5%N).
  apply S21_regN1.
Qed.

Lemma S23_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S23 c K)) 1 = 5%N.
Proof.
  intros. unfold S23.
  change (lget_regN (lp_reg (S22 c K)) 1 = 5%N).
  apply S22_regN1.
Qed.

Lemma S24_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S24 c K)) 1 = 5%N.
Proof.
  intros. unfold S24.
  change (lget_regN
    (lset_word (lp_reg (S23 c K)) 7
      (shl32N (lget_regN (lp_reg (S23 c K)) 8) (3 mod 32))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  apply S23_regN1.
Qed.

Lemma S25_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S25 c K)) 1 = 5%N.
Proof.
  intros. unfold S25.
  change (lget_regN
    (lset_word (lp_reg (S24 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S24 c K)) 7)
                      (lget_regN (lp_reg (S24 c K)) 5)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  apply S24_regN1.
Qed.

Lemma S26_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S26 c K)) 1 = 5%N.
Proof.
  intros. unfold S26.
  change (lget_regN
    (lset_word (lp_reg (S25 c K)) 9
      (word_payload (mem_get (lp_mem (S25 c K))
        (lget_reg (lp_reg (S25 c K)) 7 + 0)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  apply S25_regN1.
Qed.

Lemma S24_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S24 c K)) = 16.
Proof.
  intros. unfold S24. rewrite lp_exec_reg_length.
  apply S23_length.
Qed.

Lemma S25_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S25 c K)) = 16.
Proof.
  intros. unfold S25. rewrite lp_exec_reg_length.
  apply S24_length.
Qed.

Lemma S25_regN7 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S25 c K)) 7 = 104%N.
Proof.
  intros. unfold S25.
  change (lget_regN
    (lset_word (lp_reg (S24 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S24 c K)) 7)
                      (lget_regN (lp_reg (S24 c K)) 5)))) 7 = 104%N).
  rewrite (lget_regN_lset_word_eq _ 7 _) by (rewrite S24_length; lia).
  rewrite S24_regN7, S24_regN5.
  reflexivity.
Qed.

Lemma S25_reg7 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S25 c K)) 7 = 104.
Proof.
  intros. unfold lget_reg. rewrite S25_regN7. reflexivity.
Qed.

Lemma mem_get_S5_eq_S0 :
  forall (c : AddressConfig) K a,
    a <> 100 -> a <> 101 ->
    mem_get (lp_mem (S5 c K)) a = mem_get (lp_mem (S0 c K)) a.
Proof.
  intros c K a H100 H101.
  unfold S5. rewrite literal_lp_mem_pST.
  assert (H5 : lget_reg (lp_reg (S4 c K)) 0 + 101 = 101)
    by (rewrite S4_reg0; reflexivity).
  rewrite H5.
  assert (H5' : mem_get
    (mem_set (lp_mem (S4 c K)) 101
      (nan_mkwordN (lget_regN (lp_reg (S4 c K)) 1) 10)) a =
    mem_get (lp_mem (S4 c K)) a).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S4.
    - lia.
    - lia. }
  rewrite H5'.
  unfold S4. rewrite literal_lp_mem_pMOVI.
  unfold S3. rewrite literal_lp_mem_pST.
  assert (H3 : lget_reg (lp_reg (S2 c K)) 0 + 100 = 100)
    by (rewrite S2_reg0; reflexivity).
  rewrite H3.
  assert (H3' : mem_get
    (mem_set (lp_mem (S2 c K)) 100
      (nan_mkwordN (lget_regN (lp_reg (S2 c K)) 1) 10)) a =
    mem_get (lp_mem (S2 c K)) a).
  { apply mem_get_mem_set_neq_all.
    - apply MemP_wf_S2.
    - lia.
    - lia. }
  rewrite H3'.
  unfold S2. rewrite literal_lp_mem_pMOVI.
  unfold S1. rewrite literal_lp_mem_pMOVI.
  reflexivity.
Qed.

Lemma mem_get_104_after_twenty_six :
  forall (c : AddressConfig) K,
    mem_get (lp_mem (S26 c K)) 104 = mem_get (lp_mem (S0 c K)) 104.
Proof.
  intros.
  unfold S26. rewrite literal_lp_mem_pLD.
  unfold S25. rewrite literal_lp_mem_pADD.
  unfold S24. rewrite literal_lp_mem_pSHL.
  unfold S23. rewrite literal_lp_mem_pJMP.
  unfold S22. rewrite literal_lp_mem_pCMP.
  unfold S21. rewrite literal_lp_mem_pMOVI.
  unfold S20. rewrite literal_lp_mem_pMOVI.
  unfold S19. rewrite literal_lp_mem_pMOVI.
  unfold S18. rewrite literal_lp_mem_pLD.
  unfold S17. rewrite literal_lp_mem_pADD.
  unfold S16. rewrite literal_lp_mem_pLD.
  unfold S15. rewrite literal_lp_mem_pLD.
  rewrite (mem_get_S14_eq_S5 c K 104) by lia.
  apply mem_get_S5_eq_S0; lia.
Qed.

Lemma table_word_104_payload :
  forall (c : AddressConfig) K,
    word_payload (mem_get (lp_mem (S0 c K)) 104) = 0%N.
Proof.
  intros. unfold S0.
  rewrite mem_get_lp_load_window_lt by (unfold fixture_tape_base; lia).
  rewrite mem_get_reset by lia.
  change (word_payload (literal_word_at 104) = 0%N).
  vm_compute. reflexivity.
Qed.

Lemma S26_regN9 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S26 c K)) 9 = 0%N.
Proof.
  intros. unfold S26.
  change (lget_regN
    (lset_word (lp_reg (S25 c K)) 9
      (word_payload (mem_get (lp_mem (S25 c K))
        (lget_reg (lp_reg (S25 c K)) 7 + 0)))) 9 = 0%N).
  rewrite (lget_regN_lset_word_eq _ 9 _) by (rewrite S25_length; lia).
  rewrite S25_reg7.
  change (word_payload (mem_get (lp_mem (S25 c K)) (104 + 0)) = 0%N).
  replace (104 + 0) with 104 by reflexivity.
  rewrite <- (literal_lp_mem_pLD (S25 c K) 9 7 0).
  change (word_payload (mem_get (lp_mem (S26 c K)) 104) = 0%N).
  rewrite mem_get_104_after_twenty_six.
  apply table_word_104_payload.
Qed.

Lemma S24_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S24 c K)) 8 = 0%N.
Proof.
  intros. unfold S24.
  change (lget_regN
    (lset_word (lp_reg (S23 c K)) 7
      (shl32N (lget_regN (lp_reg (S23 c K)) 8) (3 mod 32))) 8 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  apply S23_regN8.
Qed.

Lemma S25_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S25 c K)) 8 = 0%N.
Proof.
  intros. unfold S25.
  change (lget_regN
    (lset_word (lp_reg (S24 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S24 c K)) 7)
                      (lget_regN (lp_reg (S24 c K)) 5)))) 8 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  apply S24_regN8.
Qed.

Lemma S26_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S26 c K)) 8 = 0%N.
Proof.
  intros. unfold S26.
  change (lget_regN
    (lset_word (lp_reg (S25 c K)) 9
      (word_payload (mem_get (lp_mem (S25 c K))
        (lget_reg (lp_reg (S25 c K)) 7 + 0)))) 8 = 0%N).
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  apply S25_regN8.
Qed.

Lemma pc_S26 :
  forall (c : AddressConfig) K, lp_pc (S26 c K) = 52.
Proof.
  intros. unfold S26.
  change (S (lp_pc (S25 c K)) = 52).
  rewrite pc_S25. reflexivity.
Qed.

Lemma S26_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S26 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S26. rewrite literal_lp_mem_pLD.
  apply S25_decode. exact H.
Qed.

Lemma S27_k :
  forall (c : AddressConfig) K, lp_k (S27 c K) = 1.
Proof.
  intros. unfold S27.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg (S26 c K)) 9)
      (lget_regN (lp_reg (S26 c K)) 1))
    (N.ltb
      (lget_regN (lp_reg (S26 c K)) 9)
      (lget_regN (lp_reg (S26 c K)) 1)) = 1).
  rewrite S26_regN9, S26_regN1.
  reflexivity.
Qed.

Lemma pc_S27 :
  forall (c : AddressConfig) K, lp_pc (S27 c K) = 53.
Proof.
  intros. unfold S27.
  change (S (lp_pc (S26 c K)) = 53).
  rewrite pc_S26. reflexivity.
Qed.

Lemma S27_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S27 c K)) 8 = 0%N.
Proof.
  intros. unfold S27.
  change (lget_regN (lp_reg (S26 c K)) 8 = 0%N).
  apply S26_regN8.
Qed.

Lemma S27_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S27 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S27. rewrite literal_lp_mem_pCMP.
  apply S26_decode. exact H.
Qed.

Lemma pc_S28 :
  forall (c : AddressConfig) K, lp_pc (S28 c K) = 79.
Proof.
  intros. unfold S28.
  change ((if pred_passes (pred_nat pNE) (lp_k (S27 c K))
           then 79 else S (lp_pc (S27 c K))) = 79).
  rewrite S27_k, pc_S27.
  reflexivity.
Qed.

Print Assumptions S14_regN1.
Print Assumptions S26_regN9.
Print Assumptions S27_k.
Print Assumptions pc_S28.

(** ** Eighteen-step certificate from S10 through the first scan test *)

Lemma lp_run_safe_eighteen_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 18 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 17) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 17 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    -- reflexivity.
    -- rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    -- rewrite (pc_S11 c K). reflexivity.
    -- apply LPInstrSide_cmp; lia.
    -- change (lp_run_safe 16 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      --- reflexivity.
      --- rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      --- rewrite (pc_S12 c K). reflexivity.
      --- apply LPInstrSide_jmp. rewrite S12_k. lia.
      --- change (lp_run_safe 15 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        ---- reflexivity.
        ---- rewrite (S13_pc c K).
          assert (H39 : 39 < 99) by lia.
          rewrite (S13_decode c K 39 H39). reflexivity.
        ---- rewrite (S13_pc c K). reflexivity.
        ---- apply LPInstrSide_ld; lia.
        ---- change (lp_run_safe 14 (S14 c K) fixture_prog_full).
          eapply lp_run_safe_S.
          ----- reflexivity.
          ----- rewrite (pc_S14 c K).
            assert (H40 : 40 < 99) by lia.
            rewrite (S14_decode c K 40 H40). reflexivity.
          ----- rewrite (pc_S14 c K). reflexivity.
          ----- apply LPInstrSide_ld; lia.
          ----- change (lp_run_safe 13 (S15 c K) fixture_prog_full).
            eapply lp_run_safe_S.
            ------ reflexivity.
            ------ rewrite (pc_S15 c K).
              assert (H41 : 41 < 99) by lia.
              rewrite (S15_decode c K 41 H41). reflexivity.
            ------ rewrite (pc_S15 c K). reflexivity.
            ------ apply LPInstrSide_ld; lia.
            ------ change (lp_run_safe 12 (S16 c K) fixture_prog_full).
              eapply lp_run_safe_S.
              ------- reflexivity.
              ------- rewrite (pc_S16 c K).
                assert (H42 : 42 < 99) by lia.
                rewrite (S16_decode c K 42 H42). reflexivity.
              ------- rewrite (pc_S16 c K). reflexivity.
              ------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                rewrite S16_regN3, S16_regN2.
                rewrite N_to_nat_4096, N_to_nat_166.
                apply add_bound_small.
              ------- change (lp_run_safe 11 (S17 c K) fixture_prog_full).
                eapply lp_run_safe_S.
                -------- reflexivity.
                -------- rewrite (pc_S17 c K).
                  assert (H43 : 43 < 99) by lia.
                  rewrite (S17_decode c K 43 H43). reflexivity.
                -------- rewrite (pc_S17 c K). reflexivity.
                -------- apply LPInstrSide_ld; lia.
                -------- change (lp_run_safe 10 (S18 c K) fixture_prog_full).
                  eapply lp_run_safe_S.
                  --------- reflexivity.
                  --------- rewrite (pc_S18 c K).
                    assert (H44 : 44 < 99) by lia.
                    rewrite (S18_decode c K 44 H44). reflexivity.
                  --------- rewrite (pc_S18 c K). reflexivity.
                  --------- apply LPInstrSide_movi; [lia|lia|].
                    apply Nat.lt_le_trans with 256.
                    { apply Nat.ltb_lt. vm_compute. reflexivity. }
                    { exact le_256_two32. }
                  --------- change (lp_run_safe 9 (S19 c K) fixture_prog_full).
                    eapply lp_run_safe_S.
                    ---------- reflexivity.
                    ---------- rewrite (pc_S19 c K).
                      assert (H45 : 45 < 99) by lia.
                      rewrite (S19_decode c K 45 H45). reflexivity.
                    ---------- rewrite (pc_S19 c K). reflexivity.
                    ---------- apply LPInstrSide_movi; [lia|lia|].
                      apply Nat.lt_le_trans with 256.
                      { apply Nat.ltb_lt. vm_compute. reflexivity. }
                      { exact le_256_two32. }
                    ---------- change (lp_run_safe 8 (S20 c K) fixture_prog_full).
                      eapply lp_run_safe_S.
                      ----------- reflexivity.
                      ----------- rewrite (pc_S20 c K).
                        assert (H46 : 46 < 99) by lia.
                        rewrite (S20_decode c K 46 H46). reflexivity.
                      ----------- rewrite (pc_S20 c K). reflexivity.
                      ----------- apply LPInstrSide_movi; [lia|lia|].
                        apply Nat.lt_le_trans with 256.
                        { apply Nat.ltb_lt. vm_compute. reflexivity. }
                        { exact le_256_two32. }
                      ----------- change (lp_run_safe 7 (S21 c K) fixture_prog_full).
                        eapply lp_run_safe_S.
                        ------------ reflexivity.
                        ------------ rewrite (pc_S21 c K).
                          assert (H47 : 47 < 99) by lia.
                          rewrite (S21_decode c K 47 H47). reflexivity.
                        ------------ rewrite (pc_S21 c K). reflexivity.
                        ------------ apply LPInstrSide_cmp; lia.
                        ------------ change (lp_run_safe 6 (S22 c K) fixture_prog_full).
                          eapply lp_run_safe_S.
                          ------------- reflexivity.
                          ------------- rewrite (pc_S22 c K).
                            assert (H48 : 48 < 99) by lia.
                            rewrite (S22_decode c K 48 H48). reflexivity.
                          ------------- rewrite (pc_S22 c K). reflexivity.
                          ------------- apply LPInstrSide_jmp. rewrite S22_k. lia.
                          ------------- change (lp_run_safe 5 (S23 c K) fixture_prog_full).
                            eapply lp_run_safe_S.
                            -------------- reflexivity.
                            -------------- rewrite (pc_S23 c K).
                              assert (H49 : 49 < 99) by lia.
                              rewrite (S23_decode c K 49 H49). reflexivity.
                            -------------- rewrite (pc_S23 c K). reflexivity.
                            -------------- apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
                              rewrite S23_regN8.
                              change (0 < 2 ^ 32).
                              exact zero_lt_two32.
                            -------------- change (lp_run_safe 4 (S24 c K) fixture_prog_full).
                              eapply lp_run_safe_S.
                              --------------- reflexivity.
                              --------------- rewrite (pc_S24 c K).
                                assert (H50 : 50 < 99) by lia.
                                rewrite (S24_decode c K 50 H50). reflexivity.
                              --------------- rewrite (pc_S24 c K). reflexivity.
                              --------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                rewrite S24_regN7, S24_regN5, N_to_nat_104.
                                change (0 + 104 < 2 ^ 32).
                                apply Nat.lt_le_trans with 256.
                                { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                { exact le_256_two32. }
                              --------------- change (lp_run_safe 3 (S25 c K) fixture_prog_full).
                                eapply lp_run_safe_S.
                                ---------------- reflexivity.
                                ---------------- rewrite (pc_S25 c K).
                                  assert (H51 : 51 < 99) by lia.
                                  rewrite (S25_decode c K 51 H51). reflexivity.
                                ---------------- rewrite (pc_S25 c K). reflexivity.
                                ---------------- apply LPInstrSide_ld; lia.
                                ---------------- change (lp_run_safe 2 (S26 c K) fixture_prog_full).
                                  eapply lp_run_safe_S.
                                  ----------------- reflexivity.
                                  ----------------- rewrite (pc_S26 c K).
                                    assert (H52 : 52 < 99) by lia.
                                    rewrite (S26_decode c K 52 H52). reflexivity.
                                  ----------------- rewrite (pc_S26 c K). reflexivity.
                                  ----------------- apply LPInstrSide_cmp; lia.
                                  ----------------- change (lp_run_safe 1 (S27 c K) fixture_prog_full).
                                    eapply lp_run_safe_S.
                                    ------------------ reflexivity.
                                    ------------------ rewrite (pc_S27 c K).
                                      assert (H53 : 53 < 99) by lia.
                                      rewrite (S27_decode c K 53 H53). reflexivity.
                                    ------------------ rewrite (pc_S27 c K). reflexivity.
                                    ------------------ apply LPInstrSide_jmp. rewrite S27_k. lia.
                                    ------------------ change (lp_run_safe 0 (S28 c K) fixture_prog_full).
                                      cbn. exact I.
Qed.

Lemma lp_run_safe_twenty_eight :
  forall (c : AddressConfig) K,
    lp_run_safe 28 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 18) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_eighteen_from_ten.
Qed.

Print Assumptions lp_run_safe_twenty_eight.


(** ** Loop return: increment the scan index and go back to pc 47 *)

Lemma S28_regN13 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S28 c K)) 13 = 1%N.
Proof. intros. reflexivity. Qed.

Lemma S28_regN6 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S28 c K)) 6 = 184%N.
Proof. intros. reflexivity. Qed.

Lemma S28_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S28 c K)) 5 = 104%N.
Proof. intros. reflexivity. Qed.

Lemma S28_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S28 c K)) 8 = 0%N.
Proof.
  intros. unfold S28.
  change (lget_regN (lp_reg (S27 c K)) 8 = 0%N).
  apply S27_regN8.
Qed.

Lemma S28_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S28 c K)) = 16.
Proof.
  intros. unfold S28. rewrite lp_exec_reg_length.
  unfold S27. rewrite lp_exec_reg_length.
  unfold S26. rewrite lp_exec_reg_length.
  apply S25_length.
Qed.

Lemma S28_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S28 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S28. rewrite literal_lp_mem_pJMP.
  apply S27_decode. exact H.
Qed.

Lemma S29_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S29 c K)) 8 = 1%N.
Proof.
  intros. unfold S29.
  change (lget_regN
    (lset_word (lp_reg (S28 c K)) 8
      (mod32N (N.add (lget_regN (lp_reg (S28 c K)) 8)
                      (lget_regN (lp_reg (S28 c K)) 13)))) 8 = 1%N).
  rewrite (lget_regN_lset_word_eq _ 8 _) by (rewrite S28_length; lia).
  rewrite S28_regN8, S28_regN13.
  reflexivity.
Qed.

Lemma S29_k :
  forall (c : AddressConfig) K, lp_k (S29 c K) = 0.
Proof.
  intros. unfold S29.
  change (pack_k
    (N.eqb (mod32N (N.add
      (lget_regN (lp_reg (S28 c K)) 8)
      (lget_regN (lp_reg (S28 c K)) 13))) 0%N)
    (N.leb two32 (N.add
      (lget_regN (lp_reg (S28 c K)) 8)
      (lget_regN (lp_reg (S28 c K)) 13))) = 0).
  rewrite S28_regN8, S28_regN13.
  reflexivity.
Qed.

Lemma pc_S29 :
  forall (c : AddressConfig) K, lp_pc (S29 c K) = 80.
Proof.
  intros. unfold S29.
  change (S (lp_pc (S28 c K)) = 80).
  rewrite pc_S28. reflexivity.
Qed.

Lemma S29_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S29 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S29. rewrite literal_lp_mem_pADD.
  apply S28_decode. exact H.
Qed.

Lemma pc_S30 :
  forall (c : AddressConfig) K, lp_pc (S30 c K) = 47.
Proof.
  intros. unfold S30.
  change ((if pred_passes (pred_nat pALWAYS) (lp_k (S29 c K))
           then 47 else S (lp_pc (S29 c K))) = 47).
  rewrite S29_k, pc_S29.
  reflexivity.
Qed.

Lemma S30_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S30 c K)) 8 = 1%N.
Proof.
  intros. unfold S30.
  change (lget_regN (lp_reg (S29 c K)) 8 = 1%N).
  apply S29_regN8.
Qed.

Print Assumptions S28_regN13.
Print Assumptions S28_regN6.
Print Assumptions S28_regN5.
Print Assumptions S29_k.
Print Assumptions pc_S30.

(** ** Twenty-step certificate from S10 through the loop return at pc 47 *)

Lemma lp_run_safe_twenty_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 20 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 19) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 19 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    -- reflexivity.
    -- rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    -- rewrite (pc_S11 c K). reflexivity.
    -- apply LPInstrSide_cmp; lia.
    -- change (lp_run_safe 18 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      --- reflexivity.
      --- rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      --- rewrite (pc_S12 c K). reflexivity.
      --- apply LPInstrSide_jmp. rewrite S12_k. lia.
      --- change (lp_run_safe 17 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        ---- reflexivity.
        ---- rewrite (S13_pc c K).
          assert (H39 : 39 < 99) by lia.
          rewrite (S13_decode c K 39 H39). reflexivity.
        ---- rewrite (S13_pc c K). reflexivity.
        ---- apply LPInstrSide_ld; lia.
        ---- change (lp_run_safe 16 (S14 c K) fixture_prog_full).
          eapply lp_run_safe_S.
          ----- reflexivity.
          ----- rewrite (pc_S14 c K).
            assert (H40 : 40 < 99) by lia.
            rewrite (S14_decode c K 40 H40). reflexivity.
          ----- rewrite (pc_S14 c K). reflexivity.
          ----- apply LPInstrSide_ld; lia.
          ----- change (lp_run_safe 15 (S15 c K) fixture_prog_full).
            eapply lp_run_safe_S.
            ------ reflexivity.
            ------ rewrite (pc_S15 c K).
              assert (H41 : 41 < 99) by lia.
              rewrite (S15_decode c K 41 H41). reflexivity.
            ------ rewrite (pc_S15 c K). reflexivity.
            ------ apply LPInstrSide_ld; lia.
            ------ change (lp_run_safe 14 (S16 c K) fixture_prog_full).
              eapply lp_run_safe_S.
              ------- reflexivity.
              ------- rewrite (pc_S16 c K).
                assert (H42 : 42 < 99) by lia.
                rewrite (S16_decode c K 42 H42). reflexivity.
              ------- rewrite (pc_S16 c K). reflexivity.
              ------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                rewrite S16_regN3, S16_regN2.
                rewrite N_to_nat_4096, N_to_nat_166.
                apply add_bound_small.
              ------- change (lp_run_safe 13 (S17 c K) fixture_prog_full).
                eapply lp_run_safe_S.
                -------- reflexivity.
                -------- rewrite (pc_S17 c K).
                  assert (H43 : 43 < 99) by lia.
                  rewrite (S17_decode c K 43 H43). reflexivity.
                -------- rewrite (pc_S17 c K). reflexivity.
                -------- apply LPInstrSide_ld; lia.
                -------- change (lp_run_safe 12 (S18 c K) fixture_prog_full).
                  eapply lp_run_safe_S.
                  --------- reflexivity.
                  --------- rewrite (pc_S18 c K).
                    assert (H44 : 44 < 99) by lia.
                    rewrite (S18_decode c K 44 H44). reflexivity.
                  --------- rewrite (pc_S18 c K). reflexivity.
                  --------- apply LPInstrSide_movi; [lia|lia|].
                    apply Nat.lt_le_trans with 256.
                    { apply Nat.ltb_lt. vm_compute. reflexivity. }
                    { exact le_256_two32. }
                  --------- change (lp_run_safe 11 (S19 c K) fixture_prog_full).
                    eapply lp_run_safe_S.
                    ---------- reflexivity.
                    ---------- rewrite (pc_S19 c K).
                      assert (H45 : 45 < 99) by lia.
                      rewrite (S19_decode c K 45 H45). reflexivity.
                    ---------- rewrite (pc_S19 c K). reflexivity.
                    ---------- apply LPInstrSide_movi; [lia|lia|].
                      apply Nat.lt_le_trans with 256.
                      { apply Nat.ltb_lt. vm_compute. reflexivity. }
                      { exact le_256_two32. }
                    ---------- change (lp_run_safe 10 (S20 c K) fixture_prog_full).
                      eapply lp_run_safe_S.
                      ----------- reflexivity.
                      ----------- rewrite (pc_S20 c K).
                        assert (H46 : 46 < 99) by lia.
                        rewrite (S20_decode c K 46 H46). reflexivity.
                      ----------- rewrite (pc_S20 c K). reflexivity.
                      ----------- apply LPInstrSide_movi; [lia|lia|].
                        apply Nat.lt_le_trans with 256.
                        { apply Nat.ltb_lt. vm_compute. reflexivity. }
                        { exact le_256_two32. }
                      ----------- change (lp_run_safe 9 (S21 c K) fixture_prog_full).
                        eapply lp_run_safe_S.
                        ------------ reflexivity.
                        ------------ rewrite (pc_S21 c K).
                          assert (H47 : 47 < 99) by lia.
                          rewrite (S21_decode c K 47 H47). reflexivity.
                        ------------ rewrite (pc_S21 c K). reflexivity.
                        ------------ apply LPInstrSide_cmp; lia.
                        ------------ change (lp_run_safe 8 (S22 c K) fixture_prog_full).
                          eapply lp_run_safe_S.
                          ------------- reflexivity.
                          ------------- rewrite (pc_S22 c K).
                            assert (H48 : 48 < 99) by lia.
                            rewrite (S22_decode c K 48 H48). reflexivity.
                          ------------- rewrite (pc_S22 c K). reflexivity.
                          ------------- apply LPInstrSide_jmp. rewrite S22_k. lia.
                          ------------- change (lp_run_safe 7 (S23 c K) fixture_prog_full).
                            eapply lp_run_safe_S.
                            -------------- reflexivity.
                            -------------- rewrite (pc_S23 c K).
                              assert (H49 : 49 < 99) by lia.
                              rewrite (S23_decode c K 49 H49). reflexivity.
                            -------------- rewrite (pc_S23 c K). reflexivity.
                            -------------- apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
                              rewrite S23_regN8.
                              change (0 < 2 ^ 32).
                              exact zero_lt_two32.
                            -------------- change (lp_run_safe 6 (S24 c K) fixture_prog_full).
                              eapply lp_run_safe_S.
                              --------------- reflexivity.
                              --------------- rewrite (pc_S24 c K).
                                assert (H50 : 50 < 99) by lia.
                                rewrite (S24_decode c K 50 H50). reflexivity.
                              --------------- rewrite (pc_S24 c K). reflexivity.
                              --------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                rewrite S24_regN7, S24_regN5, N_to_nat_104.
                                change (0 + 104 < 2 ^ 32).
                                apply Nat.lt_le_trans with 256.
                                { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                { exact le_256_two32. }
                              --------------- change (lp_run_safe 5 (S25 c K) fixture_prog_full).
                                eapply lp_run_safe_S.
                                ---------------- reflexivity.
                                ---------------- rewrite (pc_S25 c K).
                                  assert (H51 : 51 < 99) by lia.
                                  rewrite (S25_decode c K 51 H51). reflexivity.
                                ---------------- rewrite (pc_S25 c K). reflexivity.
                                ---------------- apply LPInstrSide_ld; lia.
                                ---------------- change (lp_run_safe 4 (S26 c K) fixture_prog_full).
                                  eapply lp_run_safe_S.
                                  ----------------- reflexivity.
                                  ----------------- rewrite (pc_S26 c K).
                                    assert (H52 : 52 < 99) by lia.
                                    rewrite (S26_decode c K 52 H52). reflexivity.
                                  ----------------- rewrite (pc_S26 c K). reflexivity.
                                  ----------------- apply LPInstrSide_cmp; lia.
                                  ----------------- change (lp_run_safe 3 (S27 c K) fixture_prog_full).
                                    eapply lp_run_safe_S.
                                    ------------------ reflexivity.
                                    ------------------ rewrite (pc_S27 c K).
                                      assert (H53 : 53 < 99) by lia.
                                      rewrite (S27_decode c K 53 H53). reflexivity.
                                    ------------------ rewrite (pc_S27 c K). reflexivity.
                                    ------------------ apply LPInstrSide_jmp. rewrite S27_k. lia.
                                    ------------------ change (lp_run_safe 2 (S28 c K) fixture_prog_full).
                                      eapply lp_run_safe_S.
                                      ------------------- reflexivity.
                                      ------------------- rewrite (pc_S28 c K).
                                        assert (H79 : 79 < 99) by lia.
                                        rewrite (S28_decode c K 79 H79). reflexivity.
                                      ------------------- rewrite (pc_S28 c K). reflexivity.
                                      ------------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                        rewrite S28_regN8, S28_regN13.
                                        change (0 + 1 < 2 ^ 32).
                                        exact one_lt_two32.
                                      ------------------- change (lp_run_safe 1 (S29 c K) fixture_prog_full).
                                        eapply lp_run_safe_S.
                                        -------------------- reflexivity.
                                        -------------------- rewrite (pc_S29 c K).
                                          assert (H80 : 80 < 99) by lia.
                                          rewrite (S29_decode c K 80 H80). reflexivity.
                                        -------------------- rewrite (pc_S29 c K). reflexivity.
                                        -------------------- apply LPInstrSide_jmp. rewrite S29_k. lia.
                                        -------------------- change (lp_run_safe 0 (S30 c K) fixture_prog_full).
                                          cbn. exact I.
Qed.

Lemma lp_run_safe_thirty :
  forall (c : AddressConfig) K,
    lp_run_safe 30 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 20) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_twenty_from_ten.
Qed.

Print Assumptions lp_run_safe_thirty.


(** ** Second scan iteration: row 1 also has state field 0 *)

Lemma S30_regN6 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S30 c K)) 6 = 184%N.
Proof. intros. reflexivity. Qed.

Lemma S30_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S30 c K)) 5 = 104%N.
Proof. intros. reflexivity. Qed.

Lemma S27_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S27 c K)) 1 = 5%N.
Proof.
  intros. unfold S27.
  change (lget_regN (lp_reg (S26 c K)) 1 = 5%N).
  apply S26_regN1.
Qed.

Lemma S28_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S28 c K)) 1 = 5%N.
Proof.
  intros. unfold S28.
  change (lget_regN (lp_reg (S27 c K)) 1 = 5%N).
  apply S27_regN1.
Qed.

Lemma S29_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S29 c K)) 1 = 5%N.
Proof.
  intros. unfold S29.
  change (lget_regN
    (lset_word (lp_reg (S28 c K)) 8
      (mod32N (N.add (lget_regN (lp_reg (S28 c K)) 8)
                      (lget_regN (lp_reg (S28 c K)) 13)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  apply S28_regN1.
Qed.

Lemma S30_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S30 c K)) 1 = 5%N.
Proof.
  intros. unfold S30.
  change (lget_regN (lp_reg (S29 c K)) 1 = 5%N).
  apply S29_regN1.
Qed.

Lemma S31_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S31 c K)) 1 = 5%N.
Proof.
  intros. unfold S31.
  change (lget_regN (lp_reg (S30 c K)) 1 = 5%N).
  apply S30_regN1.
Qed.

Lemma S32_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S32 c K)) 1 = 5%N.
Proof.
  intros. unfold S32.
  change (lget_regN (lp_reg (S31 c K)) 1 = 5%N).
  apply S31_regN1.
Qed.

Lemma S33_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S33 c K)) 1 = 5%N.
Proof.
  intros. unfold S33.
  change (lget_regN
    (lset_word (lp_reg (S32 c K)) 7
      (shl32N (lget_regN (lp_reg (S32 c K)) 8) (3 mod 32))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  apply S32_regN1.
Qed.

Lemma S34_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S34 c K)) 1 = 5%N.
Proof.
  intros. unfold S34.
  change (lget_regN
    (lset_word (lp_reg (S33 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S33 c K)) 7)
                      (lget_regN (lp_reg (S33 c K)) 5)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  apply S33_regN1.
Qed.

Lemma S35_regN1 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S35 c K)) 1 = 5%N.
Proof.
  intros. unfold S35.
  change (lget_regN
    (lset_word (lp_reg (S34 c K)) 9
      (word_payload (mem_get (lp_mem (S34 c K))
        (lget_reg (lp_reg (S34 c K)) 7 + 0)))) 1 = 5%N).
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  apply S34_regN1.
Qed.

Lemma S31_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S31 c K)) 8 = 1%N.
Proof.
  intros. unfold S31.
  change (lget_regN (lp_reg (S30 c K)) 8 = 1%N).
  apply S30_regN8.
Qed.

Lemma S32_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S32 c K)) 8 = 1%N.
Proof.
  intros. unfold S32.
  change (lget_regN (lp_reg (S31 c K)) 8 = 1%N).
  apply S31_regN8.
Qed.

Lemma S33_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S33 c K)) 8 = 1%N.
Proof.
  intros. unfold S33.
  change (lget_regN
    (lset_word (lp_reg (S32 c K)) 7
      (shl32N (lget_regN (lp_reg (S32 c K)) 8) (3 mod 32))) 8 = 1%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  apply S32_regN8.
Qed.

Lemma S34_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S34 c K)) 8 = 1%N.
Proof.
  intros. unfold S34.
  change (lget_regN
    (lset_word (lp_reg (S33 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S33 c K)) 7)
                      (lget_regN (lp_reg (S33 c K)) 5)))) 8 = 1%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  apply S33_regN8.
Qed.

Lemma S35_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S35 c K)) 8 = 1%N.
Proof.
  intros. unfold S35.
  change (lget_regN
    (lset_word (lp_reg (S34 c K)) 9
      (word_payload (mem_get (lp_mem (S34 c K))
        (lget_reg (lp_reg (S34 c K)) 7 + 0)))) 8 = 1%N).
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  apply S34_regN8.
Qed.

Lemma S31_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S31 c K)) 5 = 104%N.
Proof.
  intros. unfold S31.
  change (lget_regN (lp_reg (S30 c K)) 5 = 104%N).
  apply S30_regN5.
Qed.

Lemma S32_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S32 c K)) 5 = 104%N.
Proof.
  intros. unfold S32.
  change (lget_regN (lp_reg (S31 c K)) 5 = 104%N).
  apply S31_regN5.
Qed.

Lemma S33_regN5 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S33 c K)) 5 = 104%N.
Proof.
  intros. unfold S33.
  change (lget_regN
    (lset_word (lp_reg (S32 c K)) 7
      (shl32N (lget_regN (lp_reg (S32 c K)) 8) (3 mod 32))) 5 = 104%N).
  rewrite (lget_regN_lset_word_neq _ 7 _ 5) by lia.
  apply S32_regN5.
Qed.

Lemma S29_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S29 c K)) = 16.
Proof.
  intros. unfold S29. rewrite lp_exec_reg_length.
  apply S28_length.
Qed.

Lemma S30_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S30 c K)) = 16.
Proof.
  intros. unfold S30. rewrite lp_exec_reg_length.
  apply S29_length.
Qed.

Lemma S31_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S31 c K)) = 16.
Proof.
  intros. unfold S31. rewrite lp_exec_reg_length.
  apply S30_length.
Qed.

Lemma S32_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S32 c K)) = 16.
Proof.
  intros. unfold S32. rewrite lp_exec_reg_length.
  apply S31_length.
Qed.

Lemma S33_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S33 c K)) = 16.
Proof.
  intros. unfold S33. rewrite lp_exec_reg_length.
  apply S32_length.
Qed.

Lemma S34_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S34 c K)) = 16.
Proof.
  intros. unfold S34. rewrite lp_exec_reg_length.
  apply S33_length.
Qed.

Lemma S35_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S35 c K)) = 16.
Proof.
  intros. unfold S35. rewrite lp_exec_reg_length.
  apply S34_length.
Qed.

Lemma S36_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S36 c K)) = 16.
Proof.
  intros. unfold S36. rewrite lp_exec_reg_length.
  apply S35_length.
Qed.

Lemma S37_length :
  forall (c : AddressConfig) K, List.length (lp_reg (S37 c K)) = 16.
Proof.
  intros. unfold S37. rewrite lp_exec_reg_length.
  apply S36_length.
Qed.

Lemma S31_k :
  forall (c : AddressConfig) K, lp_k (S31 c K) = 1.
Proof.
  intros. unfold S31.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg (S30 c K)) 8)
      (lget_regN (lp_reg (S30 c K)) 6))
    (N.ltb
      (lget_regN (lp_reg (S30 c K)) 8)
      (lget_regN (lp_reg (S30 c K)) 6)) = 1).
  rewrite S30_regN8, S30_regN6.
  reflexivity.
Qed.

Lemma pc_S31 :
  forall (c : AddressConfig) K, lp_pc (S31 c K) = 48.
Proof.
  intros. unfold S31.
  change (S (lp_pc (S30 c K)) = 48).
  rewrite pc_S30. reflexivity.
Qed.

Lemma pc_S32 :
  forall (c : AddressConfig) K, lp_pc (S32 c K) = 49.
Proof.
  intros. unfold S32.
  change ((if pred_passes (pred_nat pGE) (lp_k (S31 c K))
           then 81 else S (lp_pc (S31 c K))) = 49).
  rewrite S31_k, pc_S31.
  reflexivity.
Qed.

Lemma S33_regN7 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S33 c K)) 7 = 8%N.
Proof.
  intros. unfold S33.
  change (lget_regN
    (lset_word (lp_reg (S32 c K)) 7
      (shl32N (lget_regN (lp_reg (S32 c K)) 8) (3 mod 32))) 7 = 8%N).
  rewrite (lget_regN_lset_word_eq _ 7 _) by (rewrite S32_length; lia).
  rewrite S32_regN8.
  reflexivity.
Qed.

Lemma pc_S33 :
  forall (c : AddressConfig) K, lp_pc (S33 c K) = 50.
Proof.
  intros. unfold S33.
  change (S (lp_pc (S32 c K)) = 50).
  rewrite pc_S32. reflexivity.
Qed.

Lemma S34_regN7 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S34 c K)) 7 = 112%N.
Proof.
  intros. unfold S34.
  change (lget_regN
    (lset_word (lp_reg (S33 c K)) 7
      (mod32N (N.add (lget_regN (lp_reg (S33 c K)) 7)
                      (lget_regN (lp_reg (S33 c K)) 5)))) 7 = 112%N).
  rewrite (lget_regN_lset_word_eq _ 7 _) by (rewrite S33_length; lia).
  rewrite S33_regN7, S33_regN5.
  reflexivity.
Qed.

Lemma S34_reg7 :
  forall (c : AddressConfig) K, lget_reg (lp_reg (S34 c K)) 7 = 112.
Proof.
  intros. unfold lget_reg. rewrite S34_regN7. reflexivity.
Qed.

Lemma pc_S34 :
  forall (c : AddressConfig) K, lp_pc (S34 c K) = 51.
Proof.
  intros. unfold S34.
  change (S (lp_pc (S33 c K)) = 51).
  rewrite pc_S33. reflexivity.
Qed.

Lemma mem_get_table_after_twenty_six :
  forall (c : AddressConfig) K a,
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_get (lp_mem (S26 c K)) a = mem_get (lp_mem (S0 c K)) a.
Proof.
  intros c K a H100 H101 H102 H103.
  unfold S26. rewrite literal_lp_mem_pLD.
  unfold S25. rewrite literal_lp_mem_pADD.
  unfold S24. rewrite literal_lp_mem_pSHL.
  unfold S23. rewrite literal_lp_mem_pJMP.
  unfold S22. rewrite literal_lp_mem_pCMP.
  unfold S21. rewrite literal_lp_mem_pMOVI.
  unfold S20. rewrite literal_lp_mem_pMOVI.
  unfold S19. rewrite literal_lp_mem_pMOVI.
  unfold S18. rewrite literal_lp_mem_pLD.
  unfold S17. rewrite literal_lp_mem_pADD.
  unfold S16. rewrite literal_lp_mem_pLD.
  unfold S15. rewrite literal_lp_mem_pLD.
  rewrite (mem_get_S14_eq_S5 c K a) by lia.
  apply mem_get_S5_eq_S0; lia.
Qed.

Lemma mem_get_table_after_thirty_four :
  forall (c : AddressConfig) K a,
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_get (lp_mem (S34 c K)) a = mem_get (lp_mem (S0 c K)) a.
Proof.
  intros c K a H100 H101 H102 H103.
  unfold S34. rewrite literal_lp_mem_pADD.
  unfold S33. rewrite literal_lp_mem_pSHL.
  unfold S32. rewrite literal_lp_mem_pJMP.
  unfold S31. rewrite literal_lp_mem_pCMP.
  unfold S30. rewrite literal_lp_mem_pJMP.
  unfold S29. rewrite literal_lp_mem_pADD.
  unfold S28. rewrite literal_lp_mem_pJMP.
  unfold S27. rewrite literal_lp_mem_pCMP.
  apply mem_get_table_after_twenty_six; assumption.
Qed.

Lemma table_word_112_payload :
  forall (c : AddressConfig) K,
    word_payload (mem_get (lp_mem (S0 c K)) 112) = 0%N.
Proof.
  intros. unfold S0.
  rewrite mem_get_lp_load_window_lt by (unfold fixture_tape_base; lia).
  rewrite mem_get_reset by lia.
  change (word_payload (literal_word_at 112) = 0%N).
  vm_compute. reflexivity.
Qed.

Lemma S35_regN9 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S35 c K)) 9 = 0%N.
Proof.
  intros. unfold S35.
  change (lget_regN
    (lset_word (lp_reg (S34 c K)) 9
      (word_payload (mem_get (lp_mem (S34 c K))
        (lget_reg (lp_reg (S34 c K)) 7 + 0)))) 9 = 0%N).
  rewrite (lget_regN_lset_word_eq _ 9 _) by (rewrite S34_length; lia).
  rewrite S34_reg7.
  change (word_payload (mem_get (lp_mem (S34 c K)) (112 + 0)) = 0%N).
  replace (112 + 0) with 112 by reflexivity.
  rewrite (mem_get_table_after_thirty_four c K 112) by lia.
  apply table_word_112_payload.
Qed.

Lemma pc_S35 :
  forall (c : AddressConfig) K, lp_pc (S35 c K) = 52.
Proof.
  intros. unfold S35.
  change (S (lp_pc (S34 c K)) = 52).
  rewrite pc_S34. reflexivity.
Qed.

Lemma S36_k :
  forall (c : AddressConfig) K, lp_k (S36 c K) = 1.
Proof.
  intros. unfold S36.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg (S35 c K)) 9)
      (lget_regN (lp_reg (S35 c K)) 1))
    (N.ltb
      (lget_regN (lp_reg (S35 c K)) 9)
      (lget_regN (lp_reg (S35 c K)) 1)) = 1).
  rewrite S35_regN9, S35_regN1.
  reflexivity.
Qed.

Lemma pc_S36 :
  forall (c : AddressConfig) K, lp_pc (S36 c K) = 53.
Proof.
  intros. unfold S36.
  change (S (lp_pc (S35 c K)) = 53).
  rewrite pc_S35. reflexivity.
Qed.

Lemma S36_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S36 c K)) 8 = 1%N.
Proof.
  intros. unfold S36.
  change (lget_regN (lp_reg (S35 c K)) 8 = 1%N).
  apply S35_regN8.
Qed.

Lemma pc_S37 :
  forall (c : AddressConfig) K, lp_pc (S37 c K) = 79.
Proof.
  intros. unfold S37.
  change ((if pred_passes (pred_nat pNE) (lp_k (S36 c K))
           then 79 else S (lp_pc (S36 c K))) = 79).
  rewrite S36_k, pc_S36.
  reflexivity.
Qed.

Lemma S37_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S37 c K)) 8 = 1%N.
Proof.
  intros. unfold S37.
  change (lget_regN (lp_reg (S36 c K)) 8 = 1%N).
  apply S36_regN8.
Qed.

Lemma S37_regN13 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S37 c K)) 13 = 1%N.
Proof. intros. reflexivity. Qed.

Lemma S38_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S38 c K)) 8 = 2%N.
Proof.
  intros. unfold S38.
  change (lget_regN
    (lset_word (lp_reg (S37 c K)) 8
      (mod32N (N.add (lget_regN (lp_reg (S37 c K)) 8)
                      (lget_regN (lp_reg (S37 c K)) 13)))) 8 = 2%N).
  rewrite (lget_regN_lset_word_eq _ 8 _) by (rewrite S37_length; lia).
  rewrite S37_regN8, S37_regN13.
  reflexivity.
Qed.

Lemma S38_k :
  forall (c : AddressConfig) K, lp_k (S38 c K) = 0.
Proof.
  intros. unfold S38.
  change (pack_k
    (N.eqb (mod32N (N.add
      (lget_regN (lp_reg (S37 c K)) 8)
      (lget_regN (lp_reg (S37 c K)) 13))) 0%N)
    (N.leb two32 (N.add
      (lget_regN (lp_reg (S37 c K)) 8)
      (lget_regN (lp_reg (S37 c K)) 13))) = 0).
  rewrite S37_regN8, S37_regN13.
  reflexivity.
Qed.

Lemma pc_S38 :
  forall (c : AddressConfig) K, lp_pc (S38 c K) = 80.
Proof.
  intros. unfold S38.
  change (S (lp_pc (S37 c K)) = 80).
  rewrite pc_S37. reflexivity.
Qed.

Lemma pc_S39 :
  forall (c : AddressConfig) K, lp_pc (S39 c K) = 47.
Proof.
  intros. unfold S39.
  change ((if pred_passes (pred_nat pALWAYS) (lp_k (S38 c K))
           then 47 else S (lp_pc (S38 c K))) = 47).
  rewrite S38_k, pc_S38.
  reflexivity.
Qed.

Lemma S39_regN8 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S39 c K)) 8 = 2%N.
Proof.
  intros. unfold S39.
  change (lget_regN (lp_reg (S38 c K)) 8 = 2%N).
  apply S38_regN8.
Qed.

Lemma N_to_nat_8 : N.to_nat 8%N = 8.
Proof. reflexivity. Qed.

Lemma S30_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S30 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S30. rewrite literal_lp_mem_pJMP.
  apply S29_decode. exact H.
Qed.

Lemma S31_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S31 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S31. rewrite literal_lp_mem_pCMP.
  apply S30_decode. exact H.
Qed.

Lemma S32_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S32 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S32. rewrite literal_lp_mem_pJMP.
  apply S31_decode. exact H.
Qed.

Lemma S33_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S33 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S33. rewrite literal_lp_mem_pSHL.
  apply S32_decode. exact H.
Qed.

Lemma S34_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S34 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S34. rewrite literal_lp_mem_pADD.
  apply S33_decode. exact H.
Qed.

Lemma S35_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S35 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S35. rewrite literal_lp_mem_pLD.
  apply S34_decode. exact H.
Qed.

Lemma S36_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S36 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S36. rewrite literal_lp_mem_pCMP.
  apply S35_decode. exact H.
Qed.

Lemma S37_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S37 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S37. rewrite literal_lp_mem_pJMP.
  apply S36_decode. exact H.
Qed.

Lemma S38_decode :
  forall (c : AddressConfig) K pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (S38 c K)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold S38. rewrite literal_lp_mem_pADD.
  apply S37_decode. exact H.
Qed.

Print Assumptions S35_regN9.
Print Assumptions S38_regN8.
Print Assumptions pc_S39.

(** ** Twenty-nine-step certificate from S10 through the second loop return *)

Lemma lp_run_safe_twenty_nine_from_ten :
  forall (c : AddressConfig) K,
    lp_run_safe 29 (S10 c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 28) (S10 c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (pc_S10 c K).
    assert (H36 : 36 < 99) by lia.
    rewrite (S10_decode c K 36 H36). reflexivity.
  - rewrite (pc_S10 c K). reflexivity.
  - apply LPInstrSide_ld; lia.
  - change (lp_run_safe 28 (S11 c K) fixture_prog_full).
    eapply lp_run_safe_S.
    -- reflexivity.
    -- rewrite (pc_S11 c K).
      assert (H37 : 37 < 99) by lia.
      rewrite (S11_decode c K 37 H37). reflexivity.
    -- rewrite (pc_S11 c K). reflexivity.
    -- apply LPInstrSide_cmp; lia.
    -- change (lp_run_safe 27 (S12 c K) fixture_prog_full).
      eapply lp_run_safe_S.
      --- reflexivity.
      --- rewrite (pc_S12 c K).
        assert (H38 : 38 < 99) by lia.
        rewrite (S12_decode c K 38 H38). reflexivity.
      --- rewrite (pc_S12 c K). reflexivity.
      --- apply LPInstrSide_jmp. rewrite S12_k. lia.
      --- change (lp_run_safe 26 (S13 c K) fixture_prog_full).
        eapply lp_run_safe_S.
        ---- reflexivity.
        ---- rewrite (S13_pc c K).
          assert (H39 : 39 < 99) by lia.
          rewrite (S13_decode c K 39 H39). reflexivity.
        ---- rewrite (S13_pc c K). reflexivity.
        ---- apply LPInstrSide_ld; lia.
        ---- change (lp_run_safe 25 (S14 c K) fixture_prog_full).
          eapply lp_run_safe_S.
          ----- reflexivity.
          ----- rewrite (pc_S14 c K).
            assert (H40 : 40 < 99) by lia.
            rewrite (S14_decode c K 40 H40). reflexivity.
          ----- rewrite (pc_S14 c K). reflexivity.
          ----- apply LPInstrSide_ld; lia.
          ----- change (lp_run_safe 24 (S15 c K) fixture_prog_full).
            eapply lp_run_safe_S.
            ------ reflexivity.
            ------ rewrite (pc_S15 c K).
              assert (H41 : 41 < 99) by lia.
              rewrite (S15_decode c K 41 H41). reflexivity.
            ------ rewrite (pc_S15 c K). reflexivity.
            ------ apply LPInstrSide_ld; lia.
            ------ change (lp_run_safe 23 (S16 c K) fixture_prog_full).
              eapply lp_run_safe_S.
              ------- reflexivity.
              ------- rewrite (pc_S16 c K).
                assert (H42 : 42 < 99) by lia.
                rewrite (S16_decode c K 42 H42). reflexivity.
              ------- rewrite (pc_S16 c K). reflexivity.
              ------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                rewrite S16_regN3, S16_regN2.
                rewrite N_to_nat_4096, N_to_nat_166.
                apply add_bound_small.
              ------- change (lp_run_safe 22 (S17 c K) fixture_prog_full).
                eapply lp_run_safe_S.
                -------- reflexivity.
                -------- rewrite (pc_S17 c K).
                  assert (H43 : 43 < 99) by lia.
                  rewrite (S17_decode c K 43 H43). reflexivity.
                -------- rewrite (pc_S17 c K). reflexivity.
                -------- apply LPInstrSide_ld; lia.
                -------- change (lp_run_safe 21 (S18 c K) fixture_prog_full).
                  eapply lp_run_safe_S.
                  --------- reflexivity.
                  --------- rewrite (pc_S18 c K).
                    assert (H44 : 44 < 99) by lia.
                    rewrite (S18_decode c K 44 H44). reflexivity.
                  --------- rewrite (pc_S18 c K). reflexivity.
                  --------- apply LPInstrSide_movi; [lia|lia|].
                    apply Nat.lt_le_trans with 256.
                    { apply Nat.ltb_lt. vm_compute. reflexivity. }
                    { exact le_256_two32. }
                  --------- change (lp_run_safe 20 (S19 c K) fixture_prog_full).
                    eapply lp_run_safe_S.
                    ---------- reflexivity.
                    ---------- rewrite (pc_S19 c K).
                      assert (H45 : 45 < 99) by lia.
                      rewrite (S19_decode c K 45 H45). reflexivity.
                    ---------- rewrite (pc_S19 c K). reflexivity.
                    ---------- apply LPInstrSide_movi; [lia|lia|].
                      apply Nat.lt_le_trans with 256.
                      { apply Nat.ltb_lt. vm_compute. reflexivity. }
                      { exact le_256_two32. }
                    ---------- change (lp_run_safe 19 (S20 c K) fixture_prog_full).
                      eapply lp_run_safe_S.
                      ----------- reflexivity.
                      ----------- rewrite (pc_S20 c K).
                        assert (H46 : 46 < 99) by lia.
                        rewrite (S20_decode c K 46 H46). reflexivity.
                      ----------- rewrite (pc_S20 c K). reflexivity.
                      ----------- apply LPInstrSide_movi; [lia|lia|].
                        apply Nat.lt_le_trans with 256.
                        { apply Nat.ltb_lt. vm_compute. reflexivity. }
                        { exact le_256_two32. }
                      ----------- change (lp_run_safe 18 (S21 c K) fixture_prog_full).
                        eapply lp_run_safe_S.
                        ------------ reflexivity.
                        ------------ rewrite (pc_S21 c K).
                          assert (H47 : 47 < 99) by lia.
                          rewrite (S21_decode c K 47 H47). reflexivity.
                        ------------ rewrite (pc_S21 c K). reflexivity.
                        ------------ apply LPInstrSide_cmp; lia.
                        ------------ change (lp_run_safe 17 (S22 c K) fixture_prog_full).
                          eapply lp_run_safe_S.
                          ------------- reflexivity.
                          ------------- rewrite (pc_S22 c K).
                            assert (H48 : 48 < 99) by lia.
                            rewrite (S22_decode c K 48 H48). reflexivity.
                          ------------- rewrite (pc_S22 c K). reflexivity.
                          ------------- apply LPInstrSide_jmp. rewrite S22_k. lia.
                          ------------- change (lp_run_safe 16 (S23 c K) fixture_prog_full).
                            eapply lp_run_safe_S.
                            -------------- reflexivity.
                            -------------- rewrite (pc_S23 c K).
                              assert (H49 : 49 < 99) by lia.
                              rewrite (S23_decode c K 49 H49). reflexivity.
                            -------------- rewrite (pc_S23 c K). reflexivity.
                            -------------- apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
                              rewrite S23_regN8.
                              change (0 < 2 ^ 32).
                              exact zero_lt_two32.
                            -------------- change (lp_run_safe 15 (S24 c K) fixture_prog_full).
                              eapply lp_run_safe_S.
                              --------------- reflexivity.
                              --------------- rewrite (pc_S24 c K).
                                assert (H50 : 50 < 99) by lia.
                                rewrite (S24_decode c K 50 H50). reflexivity.
                              --------------- rewrite (pc_S24 c K). reflexivity.
                              --------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                rewrite S24_regN7, S24_regN5, N_to_nat_104.
                                change (0 + 104 < 2 ^ 32).
                                apply Nat.lt_le_trans with 256.
                                { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                { exact le_256_two32. }
                              --------------- change (lp_run_safe 14 (S25 c K) fixture_prog_full).
                                eapply lp_run_safe_S.
                                ---------------- reflexivity.
                                ---------------- rewrite (pc_S25 c K).
                                  assert (H51 : 51 < 99) by lia.
                                  rewrite (S25_decode c K 51 H51). reflexivity.
                                ---------------- rewrite (pc_S25 c K). reflexivity.
                                ---------------- apply LPInstrSide_ld; lia.
                                ---------------- change (lp_run_safe 13 (S26 c K) fixture_prog_full).
                                  eapply lp_run_safe_S.
                                  ----------------- reflexivity.
                                  ----------------- rewrite (pc_S26 c K).
                                    assert (H52 : 52 < 99) by lia.
                                    rewrite (S26_decode c K 52 H52). reflexivity.
                                  ----------------- rewrite (pc_S26 c K). reflexivity.
                                  ----------------- apply LPInstrSide_cmp; lia.
                                  ----------------- change (lp_run_safe 12 (S27 c K) fixture_prog_full).
                                    eapply lp_run_safe_S.
                                    ------------------ reflexivity.
                                    ------------------ rewrite (pc_S27 c K).
                                      assert (H53 : 53 < 99) by lia.
                                      rewrite (S27_decode c K 53 H53). reflexivity.
                                    ------------------ rewrite (pc_S27 c K). reflexivity.
                                    ------------------ apply LPInstrSide_jmp. rewrite S27_k. lia.
                                    ------------------ change (lp_run_safe 11 (S28 c K) fixture_prog_full).
                                      eapply lp_run_safe_S.
                                      ------------------- reflexivity.
                                      ------------------- rewrite (pc_S28 c K).
                                        assert (H79 : 79 < 99) by lia.
                                        rewrite (S28_decode c K 79 H79). reflexivity.
                                      ------------------- rewrite (pc_S28 c K). reflexivity.
                                      ------------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                        rewrite S28_regN8, S28_regN13.
                                        change (0 + 1 < 2 ^ 32).
                                        exact one_lt_two32.
                                      ------------------- change (lp_run_safe 10 (S29 c K) fixture_prog_full).
                                        eapply lp_run_safe_S.
                                        -------------------- reflexivity.
                                        -------------------- rewrite (pc_S29 c K).
                                          assert (H80 : 80 < 99) by lia.
                                          rewrite (S29_decode c K 80 H80). reflexivity.
                                        -------------------- rewrite (pc_S29 c K). reflexivity.
                                        -------------------- apply LPInstrSide_jmp. rewrite S29_k. lia.
                                        -------------------- change (lp_run_safe 9 (S30 c K) fixture_prog_full).
                                          eapply lp_run_safe_S.
                                          --------------------- reflexivity.
                                          --------------------- rewrite (pc_S30 c K).
                                            assert (H47 : 47 < 99) by lia.
                                            rewrite (S30_decode c K 47 H47). reflexivity.
                                          --------------------- rewrite (pc_S30 c K). reflexivity.
                                          --------------------- apply LPInstrSide_cmp; lia.
                                          --------------------- change (lp_run_safe 8 (S31 c K) fixture_prog_full).
                                            eapply lp_run_safe_S.
                                            ---------------------- reflexivity.
                                            ---------------------- rewrite (pc_S31 c K).
                                              assert (H48 : 48 < 99) by lia.
                                              rewrite (S31_decode c K 48 H48). reflexivity.
                                            ---------------------- rewrite (pc_S31 c K). reflexivity.
                                            ---------------------- apply LPInstrSide_jmp. rewrite S31_k. lia.
                                            ---------------------- change (lp_run_safe 7 (S32 c K) fixture_prog_full).
                                              eapply lp_run_safe_S.
                                              ----------------------- reflexivity.
                                              ----------------------- rewrite (pc_S32 c K).
                                                assert (H49 : 49 < 99) by lia.
                                                rewrite (S32_decode c K 49 H49). reflexivity.
                                              ----------------------- rewrite (pc_S32 c K). reflexivity.
                                              ----------------------- apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
                                                rewrite S32_regN8.
                                                change (1 * 8 < 2 ^ 32).
                                                apply Nat.lt_le_trans with 256.
                                                { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                                { exact le_256_two32. }
                                              ----------------------- change (lp_run_safe 6 (S33 c K) fixture_prog_full).
                                                eapply lp_run_safe_S.
                                                ------------------------ reflexivity.
                                                ------------------------ rewrite (pc_S33 c K).
                                                  assert (H50 : 50 < 99) by lia.
                                                  rewrite (S33_decode c K 50 H50). reflexivity.
                                                ------------------------ rewrite (pc_S33 c K). reflexivity.
                                                ------------------------ apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                                  rewrite S33_regN7, S33_regN5, N_to_nat_8, N_to_nat_104.
                                                  change (8 + 104 < 2 ^ 32).
                                                  apply Nat.lt_le_trans with 256.
                                                  { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                                  { exact le_256_two32. }
                                                ------------------------ change (lp_run_safe 5 (S34 c K) fixture_prog_full).
                                                  eapply lp_run_safe_S.
                                                  ------------------------- reflexivity.
                                                  ------------------------- rewrite (pc_S34 c K).
                                                    assert (H51 : 51 < 99) by lia.
                                                    rewrite (S34_decode c K 51 H51). reflexivity.
                                                  ------------------------- rewrite (pc_S34 c K). reflexivity.
                                                  ------------------------- apply LPInstrSide_ld; lia.
                                                  ------------------------- change (lp_run_safe 4 (S35 c K) fixture_prog_full).
                                                    eapply lp_run_safe_S.
                                                    -------------------------- reflexivity.
                                                    -------------------------- rewrite (pc_S35 c K).
                                                      assert (H52 : 52 < 99) by lia.
                                                      rewrite (S35_decode c K 52 H52). reflexivity.
                                                    -------------------------- rewrite (pc_S35 c K). reflexivity.
                                                    -------------------------- apply LPInstrSide_cmp; lia.
                                                    -------------------------- change (lp_run_safe 3 (S36 c K) fixture_prog_full).
                                                      eapply lp_run_safe_S.
                                                      --------------------------- reflexivity.
                                                      --------------------------- rewrite (pc_S36 c K).
                                                        assert (H53 : 53 < 99) by lia.
                                                        rewrite (S36_decode c K 53 H53). reflexivity.
                                                      --------------------------- rewrite (pc_S36 c K). reflexivity.
                                                      --------------------------- apply LPInstrSide_jmp. rewrite S36_k. lia.
                                                      --------------------------- change (lp_run_safe 2 (S37 c K) fixture_prog_full).
                                                        eapply lp_run_safe_S.
                                                        ---------------------------- reflexivity.
                                                        ---------------------------- rewrite (pc_S37 c K).
                                                          assert (H79 : 79 < 99) by lia.
                                                          rewrite (S37_decode c K 79 H79). reflexivity.
                                                        ---------------------------- rewrite (pc_S37 c K). reflexivity.
                                                        ---------------------------- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                                                          rewrite S37_regN8, S37_regN13.
                                                          change (1 + 1 < 2 ^ 32).
                                                          apply Nat.lt_le_trans with 256.
                                                          { apply Nat.ltb_lt. vm_compute. reflexivity. }
                                                          { exact le_256_two32. }
                                                        ---------------------------- change (lp_run_safe 1 (S38 c K) fixture_prog_full).
                                                          eapply lp_run_safe_S.
                                                          ----------------------------- reflexivity.
                                                          ----------------------------- rewrite (pc_S38 c K).
                                                            assert (H80 : 80 < 99) by lia.
                                                            rewrite (S38_decode c K 80 H80). reflexivity.
                                                          ----------------------------- rewrite (pc_S38 c K). reflexivity.
                                                          ----------------------------- apply LPInstrSide_jmp. rewrite S38_k. lia.
                                                          ----------------------------- change (lp_run_safe 0 (S39 c K) fixture_prog_full).
                                                            cbn. exact I.
Qed.

Lemma lp_run_safe_thirty_nine :
  forall (c : AddressConfig) K,
    lp_run_safe 39 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 29) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite lp_run_ten_S10.
    apply lp_run_safe_twenty_nine_from_ten.
Qed.

Print Assumptions lp_run_safe_thirty_nine.


(** ** Generic skip-phase table value: rows 0..39 have state field below 5 *)

Definition state_field_below_5 (row : list nat) : bool :=
  Nat.ltb (nth 0 row 0) 5.

Lemma first40_state_below_5 :
  forallb state_field_below_5 (firstn 40 fixture_table) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_state_field_below_5_below_40 :
  forall j, j < 40 -> nth 0 (nth j fixture_table []) 0 < 5.
Proof.
  intros j Hj.
  assert (Hjlen : j < List.length (firstn 40 fixture_table)).
  { rewrite List.length_firstn, fixture_table_length. cbn. lia. }
  assert (Hin : In (nth j (firstn 40 fixture_table) [])
                  (firstn 40 fixture_table)).
  { apply nth_In. exact Hjlen. }
  pose proof (forallb_forall_in (list nat) state_field_below_5
    (firstn 40 fixture_table) first40_state_below_5
    (nth j (firstn 40 fixture_table) []) Hin) as Hfield.
  unfold state_field_below_5 in Hfield.
  apply Nat.ltb_lt in Hfield.
  rewrite (nth_firstn_lt (list nat) 40 j fixture_table []) in Hfield
    by exact Hj.
  exact Hfield.
Qed.

Lemma table_payload_below_5_below_40 :
  forall j, j < 40 ->
    payload_word (literal_word_at (fixture_table_base + 8 * j)) < 5.
Proof.
  intros j Hj.
  replace (fixture_table_base + 8 * j)
    with (fixture_table_base + 8 * j + 0) by lia.
  assert (Hrow := literal_table_payload_row j 0
    ltac:(rewrite fixture_table_length; lia) ltac:(lia)).
  rewrite Hrow.
  apply fixture_state_field_below_5_below_40. exact Hj.
Qed.

Lemma table_word_payload_below_5_below_40 :
  forall j, j < 40 ->
    (word_payload (literal_word_at (fixture_table_base + 8 * j)) < 5%N)%N.
Proof.
  intros j Hj.
  apply N_lt_of_to_nat_lt.
  change (payload_word
    (literal_word_at (fixture_table_base + 8 * j)) < 5).
  apply table_payload_below_5_below_40. exact Hj.
Qed.

Lemma mem_get_table_after_thirty :
  forall (c : AddressConfig) K a,
    a <> 100 -> a <> 101 -> a <> 102 -> a <> 103 ->
    mem_get (lp_mem (S30 c K)) a = mem_get (lp_mem (S0 c K)) a.
Proof.
  intros c K a H100 H101 H102 H103.
  unfold S30. rewrite literal_lp_mem_pJMP.
  unfold S29. rewrite literal_lp_mem_pADD.
  unfold S28. rewrite literal_lp_mem_pJMP.
  unfold S27. rewrite literal_lp_mem_pCMP.
  apply mem_get_table_after_twenty_six; assumption.
Qed.

Lemma scan_table_word_below_5_below_40 :
  forall (c : AddressConfig) K j,
    j < 40 ->
    (word_payload
      (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j)) < 5%N)%N.
Proof.
  intros c K j Hj.
  rewrite (mem_get_table_after_thirty c K (fixture_table_base + 8 * j))
    by (unfold fixture_table_base; lia).
  unfold S0.
  rewrite mem_get_lp_load_window_lt
    by (unfold fixture_table_base, fixture_tape_base; lia).
  rewrite mem_get_reset by (unfold fixture_table_base; lia).
  change ((word_payload
    (literal_word_at (fixture_table_base + 8 * j)) < 5%N)%N).
  apply table_word_payload_below_5_below_40. exact Hj.
Qed.

Lemma scan_table_word_eqb_5_false :
  forall (c : AddressConfig) K j,
    j < 40 ->
    N.eqb
      (word_payload
        (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j)))
      5%N = false.
Proof.
  intros c K j Hj.
  apply N.eqb_neq.
  pose proof (scan_table_word_below_5_below_40 c K j Hj) as Hlt.
  intros Heq. rewrite Heq in Hlt.
  exact (N.lt_irrefl _ Hlt).
Qed.

Lemma scan_table_word_ltb_5_true :
  forall (c : AddressConfig) K j,
    j < 40 ->
    N.ltb
      (word_payload
        (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j)))
      5%N = true.
Proof.
  intros c K j Hj.
  apply N.ltb_lt.
  apply scan_table_word_below_5_below_40. exact Hj.
Qed.

Print Assumptions fixture_state_field_below_5_below_40.
Print Assumptions scan_table_word_below_5_below_40.
Print Assumptions scan_table_word_eqb_5_false.
Print Assumptions scan_table_word_ltb_5_true.

(** ** Parameterized scan loop head *)

Lemma lset_word_same :
  forall (l : list N) i v w,
    lset_word (lset_word l i v) i w = lset_word l i w.
Proof.
  induction l as [|x xs IH]; intros i v w.
  - destruct i; reflexivity.
  - destruct i as [|i]; simpl.
    + reflexivity.
    + rewrite IH. reflexivity.
Qed.

Lemma lset_word_comm :
  forall (l : list N) i j vi vj,
    i <> j ->
    lset_word (lset_word l i vi) j vj =
    lset_word (lset_word l j vj) i vi.
Proof.
  induction l as [|x xs IH]; intros i j vi vj Hneq.
  - destruct i, j; reflexivity.
  - destruct i as [|i], j as [|j]; simpl.
    + exfalso. apply Hneq. reflexivity.
    + reflexivity.
    + reflexivity.
    + rewrite IH by lia. reflexivity.
Qed.

Definition Scan (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  {| lp_pc := 47;
     lp_reg :=
       lset_word
         (lset_word
           (lset_word (lp_reg (S30 c K)) 7 r7)
           9 r9)
         8 (N.of_nat j);
     lp_mem := lp_mem (S30 c K);
     lp_k := 0;
     lp_halted := lp_halted (S30 c K);
     lp_out := lp_out (S30 c K) |}.

Lemma S30_halted :
  forall (c : AddressConfig) K, lp_halted (S30 c K) = false.
Proof. intros. reflexivity. Qed.

Lemma Scan_pc :
  forall (c : AddressConfig) K j r7 r9, lp_pc (Scan c K j r7 r9) = 47.
Proof. intros. reflexivity. Qed.

Lemma Scan_halted :
  forall (c : AddressConfig) K j r7 r9,
    lp_halted (Scan c K j r7 r9) = false.
Proof.
  intros. unfold Scan. exact (S30_halted c K).
Qed.

Lemma Scan_length :
  forall (c : AddressConfig) K j r7 r9,
    List.length (lp_reg (Scan c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan.
  repeat rewrite lset_word_length.
  exact (S30_length c K).
Qed.

Lemma Scan_regN8 :
  forall (c : AddressConfig) K j r7 r9,
    lget_regN (lp_reg (Scan c K j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold Scan.
  change (lget_regN (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9) 8 (N.of_nat j)) 8 = N.of_nat j).
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (repeat rewrite lset_word_length; rewrite S30_length; lia).
  reflexivity.
Qed.

Lemma Scan_regN1 :
  forall (c : AddressConfig) K j r7 r9,
    lget_regN (lp_reg (Scan c K j r7 r9)) 1 = 5%N.
Proof.
  intros. unfold Scan.
  change (lget_regN (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9) 8 (N.of_nat j)) 1 = 5%N).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  exact (S30_regN1 c K).
Qed.

Lemma Scan_regN5 :
  forall (c : AddressConfig) K j r7 r9,
    lget_regN (lp_reg (Scan c K j r7 r9)) 5 = 104%N.
Proof.
  intros. unfold Scan.
  change (lget_regN (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9) 8 (N.of_nat j)) 5 = 104%N).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ 5) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ 5) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ 5) by lia.
  exact (S30_regN5 c K).
Qed.

Lemma Scan_regN6 :
  forall (c : AddressConfig) K j r7 r9,
    lget_regN (lp_reg (Scan c K j r7 r9)) 6 = 184%N.
Proof.
  intros. unfold Scan.
  change (lget_regN (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9) 8 (N.of_nat j)) 6 = 184%N).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ 6) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ 6) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ 6) by lia.
  exact (S30_regN6 c K).
Qed.

Lemma S30_regN13 :
  forall (c : AddressConfig) K, lget_regN (lp_reg (S30 c K)) 13 = 1%N.
Proof. intros. reflexivity. Qed.

Lemma Scan_regN13 :
  forall (c : AddressConfig) K j r7 r9,
    lget_regN (lp_reg (Scan c K j r7 r9)) 13 = 1%N.
Proof.
  intros. unfold Scan.
  change (lget_regN (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9) 8 (N.of_nat j)) 13 = 1%N).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ 13) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ 13) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ 13) by lia.
  exact (S30_regN13 c K).
Qed.

Lemma Scan_decode :
  forall (c : AddressConfig) K j r7 r9 pc,
    pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan. exact (S30_decode c K pc H).
Qed.

Lemma scan_lt_512_lt_two32 :
  forall n, n < 512 -> n < 2 ^ 32.
Proof.
  intros n Hn.
  apply Nat.lt_le_trans with (m := 2 ^ 9).
  - change (n < 512). exact Hn.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma scan_succ_lt_two32 :
  forall j, j < 40 -> j + 1 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_mul8_lt_two32 :
  forall j, j < 40 -> j * 8 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_add104_lt_two32 :
  forall j, j < 40 -> j * 8 + 104 < 2 ^ 32.
Proof.
  intros j Hj.
  apply scan_lt_512_lt_two32. lia.
Qed.

Lemma scan_succ_lt_two32N :
  forall j, j < 40 ->
    (N.add (N.of_nat j) (N.of_nat 1) < two32)%N.
Proof.
  intros j Hj.
  apply N_lt_two32_of_nat.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id.
  change (j + 1 < 2 ^ 32).
  apply scan_succ_lt_two32. exact Hj.
Qed.

Lemma scan_mod32N_succ :
  forall j, j < 40 ->
    mod32N (N.add (N.of_nat j) (N.of_nat 1)) = N.of_nat (j + 1).
Proof.
  intros j Hj.
  pose proof (scan_succ_lt_two32N j Hj) as Hs.
  unfold mod32N.
  rewrite (N_land_mask_small _ Hs).
  apply N2Nat.inj.
  rewrite N2Nat.inj_add.
  rewrite Nat2N.id, Nat2N.id, Nat2N.id.
  reflexivity.
Qed.

Lemma scan_to_nat_shl :
  forall j, j < 40 ->
    N.to_nat (shl32N (N.of_nat j) 3) = j * 8.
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
    apply scan_mul8_lt_two32. exact Hj.
Qed.

Lemma scan_add_k_zero :
  forall j, j < 40 ->
    pack_k
      (N.eqb (mod32N (N.add (N.of_nat j) (N.of_nat 1))) 0%N)
      (N.leb two32 (N.add (N.of_nat j) (N.of_nat 1))) = 0.
Proof.
  intros j Hj.
  rewrite (scan_mod32N_succ j Hj).
  assert (Hle : N.leb two32 (N.add (N.of_nat j) (N.of_nat 1)) = false).
  { apply (proj2 (N.leb_gt two32
      (N.add (N.of_nat j) (N.of_nat 1)))).
    exact (scan_succ_lt_two32N j Hj). }
  rewrite Hle.
  assert (Heq : N.eqb (N.of_nat (j + 1)) 0%N = false).
  { apply N.eqb_neq. intro H0.
    apply (f_equal N.to_nat) in H0.
    rewrite Nat2N.id in H0. cbn in H0. lia. }
  rewrite Heq.
  reflexivity.
Qed.

Print Assumptions Scan_regN8.
Print Assumptions scan_to_nat_shl.
Print Assumptions scan_mod32N_succ.
Print Assumptions scan_add_k_zero.


(** ** The nine-instruction scan step *)

Definition Scan1 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan c K j r7 r9) (pCMP 8 6).
Definition Scan2 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan1 c K j r7 r9) (pJMP pGE 81).
Definition Scan3 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan2 c K j r7 r9) (pSHL 7 8 3).
Definition Scan4 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan3 c K j r7 r9) (pADD 7 7 5).
Definition Scan5 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan4 c K j r7 r9) (pLD 9 7 0).
Definition Scan6 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan5 c K j r7 r9) (pCMP 9 1).
Definition Scan7 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan6 c K j r7 r9) (pJMP pNE 79).
Definition Scan8 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan7 c K j r7 r9) (pADD 8 8 13).
Definition Scan9 (c : AddressConfig) (K j : nat) (r7 r9 : N) : LPState :=
  lp_exec (Scan8 c K j r7 r9) (pJMP pALWAYS 47).

Lemma lp_exec_cmp_halted :
  forall L a b, lp_halted (lp_exec L (pCMP a b)) = lp_halted L.
Proof. reflexivity. Qed.
Lemma lp_exec_jmp_halted :
  forall L p t, lp_halted (lp_exec L (pJMP p t)) = lp_halted L.
Proof. reflexivity. Qed.
Lemma lp_exec_shl_halted :
  forall L d a imm, lp_halted (lp_exec L (pSHL d a imm)) = lp_halted L.
Proof. reflexivity. Qed.
Lemma lp_exec_add_halted :
  forall L d a b, lp_halted (lp_exec L (pADD d a b)) = lp_halted L.
Proof. reflexivity. Qed.
Lemma lp_exec_ld_halted :
  forall L d a imm, lp_halted (lp_exec L (pLD d a imm)) = lp_halted L.
Proof. reflexivity. Qed.
Lemma lp_exec_cmp_regN :
  forall L a b i,
    lget_regN (lp_reg (lp_exec L (pCMP a b))) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.
Lemma lp_exec_jmp_regN :
  forall L p t i,
    lget_regN (lp_reg (lp_exec L (pJMP p t))) i = lget_regN (lp_reg L) i.
Proof. reflexivity. Qed.

Lemma Scan1_halted :
  forall c K j r7 r9, lp_halted (Scan1 c K j r7 r9) = false.
Proof.
  intros. unfold Scan1. rewrite lp_exec_cmp_halted.
  exact (Scan_halted c K j r7 r9).
Qed.
Lemma Scan2_halted :
  forall c K j r7 r9, lp_halted (Scan2 c K j r7 r9) = false.
Proof.
  intros. unfold Scan2. rewrite lp_exec_jmp_halted.
  exact (Scan1_halted c K j r7 r9).
Qed.
Lemma Scan3_halted :
  forall c K j r7 r9, lp_halted (Scan3 c K j r7 r9) = false.
Proof.
  intros. unfold Scan3. rewrite lp_exec_shl_halted.
  exact (Scan2_halted c K j r7 r9).
Qed.
Lemma Scan4_halted :
  forall c K j r7 r9, lp_halted (Scan4 c K j r7 r9) = false.
Proof.
  intros. unfold Scan4. rewrite lp_exec_add_halted.
  exact (Scan3_halted c K j r7 r9).
Qed.
Lemma Scan5_halted :
  forall c K j r7 r9, lp_halted (Scan5 c K j r7 r9) = false.
Proof.
  intros. unfold Scan5. rewrite lp_exec_ld_halted.
  exact (Scan4_halted c K j r7 r9).
Qed.
Lemma Scan6_halted :
  forall c K j r7 r9, lp_halted (Scan6 c K j r7 r9) = false.
Proof.
  intros. unfold Scan6. rewrite lp_exec_cmp_halted.
  exact (Scan5_halted c K j r7 r9).
Qed.
Lemma Scan7_halted :
  forall c K j r7 r9, lp_halted (Scan7 c K j r7 r9) = false.
Proof.
  intros. unfold Scan7. rewrite lp_exec_jmp_halted.
  exact (Scan6_halted c K j r7 r9).
Qed.
Lemma Scan8_halted :
  forall c K j r7 r9, lp_halted (Scan8 c K j r7 r9) = false.
Proof.
  intros. unfold Scan8. rewrite lp_exec_add_halted.
  exact (Scan7_halted c K j r7 r9).
Qed.
Lemma Scan9_halted :
  forall c K j r7 r9, lp_halted (Scan9 c K j r7 r9) = false.
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_halted.
  exact (Scan8_halted c K j r7 r9).
Qed.

Lemma Scan1_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan1 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan1. rewrite literal_lp_mem_pCMP.
  exact (Scan_decode c K j r7 r9 pc H).
Qed.
Lemma Scan2_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan2 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan2. rewrite literal_lp_mem_pJMP.
  exact (Scan1_decode c K j r7 r9 pc H).
Qed.
Lemma Scan3_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan3 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan3. rewrite literal_lp_mem_pSHL.
  exact (Scan2_decode c K j r7 r9 pc H).
Qed.
Lemma Scan4_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan4 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan4. rewrite literal_lp_mem_pADD.
  exact (Scan3_decode c K j r7 r9 pc H).
Qed.
Lemma Scan5_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan5 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan5. rewrite literal_lp_mem_pLD.
  exact (Scan4_decode c K j r7 r9 pc H).
Qed.
Lemma Scan6_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan6 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan6. rewrite literal_lp_mem_pCMP.
  exact (Scan5_decode c K j r7 r9 pc H).
Qed.
Lemma Scan7_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan7 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan7. rewrite literal_lp_mem_pJMP.
  exact (Scan6_decode c K j r7 r9 pc H).
Qed.
Lemma Scan8_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan8 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan8. rewrite literal_lp_mem_pADD.
  exact (Scan7_decode c K j r7 r9 pc H).
Qed.
Lemma Scan9_decode :
  forall c K j r7 r9 pc, pc < 99 ->
    decode_word_p (mem_get (lp_mem (Scan9 c K j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros. unfold Scan9. rewrite literal_lp_mem_pJMP.
  exact (Scan8_decode c K j r7 r9 pc H).
Qed.

Lemma Scan1_length :
  forall c K j r7 r9, List.length (lp_reg (Scan1 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan1. rewrite lp_exec_reg_length.
  exact (Scan_length c K j r7 r9).
Qed.
Lemma Scan2_length :
  forall c K j r7 r9, List.length (lp_reg (Scan2 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan2. rewrite lp_exec_reg_length.
  exact (Scan1_length c K j r7 r9).
Qed.
Lemma Scan3_length :
  forall c K j r7 r9, List.length (lp_reg (Scan3 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan3. rewrite lp_exec_reg_length.
  exact (Scan2_length c K j r7 r9).
Qed.
Lemma Scan4_length :
  forall c K j r7 r9, List.length (lp_reg (Scan4 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan4. rewrite lp_exec_reg_length.
  exact (Scan3_length c K j r7 r9).
Qed.
Lemma Scan5_length :
  forall c K j r7 r9, List.length (lp_reg (Scan5 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan5. rewrite lp_exec_reg_length.
  exact (Scan4_length c K j r7 r9).
Qed.
Lemma Scan6_length :
  forall c K j r7 r9, List.length (lp_reg (Scan6 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan6. rewrite lp_exec_reg_length.
  exact (Scan5_length c K j r7 r9).
Qed.
Lemma Scan7_length :
  forall c K j r7 r9, List.length (lp_reg (Scan7 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan7. rewrite lp_exec_reg_length.
  exact (Scan6_length c K j r7 r9).
Qed.
Lemma Scan8_length :
  forall c K j r7 r9, List.length (lp_reg (Scan8 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan8. rewrite lp_exec_reg_length.
  exact (Scan7_length c K j r7 r9).
Qed.

Lemma Scan9_length :
  forall c K j r7 r9, List.length (lp_reg (Scan9 c K j r7 r9)) = 16.
Proof.
  intros. unfold Scan9. rewrite lp_exec_reg_length.
  exact (Scan8_length c K j r7 r9).
Qed.

Lemma Scan1_pc :
  forall c K j r7 r9, lp_pc (Scan1 c K j r7 r9) = 48.
Proof.
  intros. unfold Scan1.
  change (S (lp_pc (Scan c K j r7 r9)) = 48).
  rewrite (Scan_pc c K j r7 r9). reflexivity.
Qed.

Lemma Scan1_k :
  forall c K j r7 r9, j < 40 -> lp_k (Scan1 c K j r7 r9) = 1.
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

Lemma Scan2_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan2 c K j r7 r9) = 49.
Proof.
  intros c K j r7 r9 Hj. unfold Scan2.
  change ((if pred_passes (pred_nat pGE) (lp_k (Scan1 c K j r7 r9))
           then 81 else S (lp_pc (Scan1 c K j r7 r9))) = 49).
  rewrite (Scan1_k c K j r7 r9 Hj).
  rewrite (Scan1_pc c K j r7 r9). reflexivity.
Qed.

Lemma Scan3_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan3 c K j r7 r9) = 50.
Proof.
  intros c K j r7 r9 Hj. unfold Scan3.
  change (S (lp_pc (Scan2 c K j r7 r9)) = 50).
  rewrite (Scan2_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan4_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan4 c K j r7 r9) = 51.
Proof.
  intros c K j r7 r9 Hj. unfold Scan4.
  change (S (lp_pc (Scan3 c K j r7 r9)) = 51).
  rewrite (Scan3_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan5_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan5 c K j r7 r9) = 52.
Proof.
  intros c K j r7 r9 Hj. unfold Scan5.
  change (S (lp_pc (Scan4 c K j r7 r9)) = 52).
  rewrite (Scan4_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan6_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan6 c K j r7 r9) = 53.
Proof.
  intros c K j r7 r9 Hj. unfold Scan6.
  change (S (lp_pc (Scan5 c K j r7 r9)) = 53).
  rewrite (Scan5_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan2_regN8 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan2 c K j r7 r9)) 8 = N.of_nat j.
Proof. intros. reflexivity. Qed.

Lemma Scan2_regN5 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan2 c K j r7 r9)) 5 = N.of_nat 104.
Proof. intros. reflexivity. Qed.

Lemma Scan3_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan3 c K j r7 r9)) 7 = shl32N (N.of_nat j) 3.
Proof.
  intros. unfold Scan3.
  change (lget_regN
    (lset_word (lp_reg (Scan2 c K j r7 r9)) 7
      (shl32N (lget_regN (lp_reg (Scan2 c K j r7 r9)) 8)
        (3 mod 32))) 7 = shl32N (N.of_nat j) 3).
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (rewrite Scan2_length; lia).
  rewrite (Scan2_regN8 c K j r7 r9). reflexivity.
Qed.

Lemma Scan3_regN5 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan3 c K j r7 r9)) 5 = N.of_nat 104.
Proof.
  intros. unfold Scan3.
  change (lget_regN
    (lset_word (lp_reg (Scan2 c K j r7 r9)) 7
      (shl32N (lget_regN (lp_reg (Scan2 c K j r7 r9)) 8)
        (3 mod 32))) 5 = N.of_nat 104).
  rewrite (lget_regN_lset_word_neq _ 7 _ 5) by lia.
  exact (Scan2_regN5 c K j r7 r9).
Qed.

Lemma Scan4_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold Scan4.
  change (lget_regN
    (lset_word (lp_reg (Scan3 c K j r7 r9)) 7
      (mod32N (N.add (lget_regN (lp_reg (Scan3 c K j r7 r9)) 7)
                      (lget_regN (lp_reg (Scan3 c K j r7 r9)) 5)))) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104))).
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (rewrite Scan3_length; lia).
  rewrite (Scan3_regN7 c K j r7 r9).
  rewrite (Scan3_regN5 c K j r7 r9). reflexivity.
Qed.

Lemma Scan4_reg7 :
  forall c K j r7 r9, j < 40 ->
    lget_reg (lp_reg (Scan4 c K j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros c K j r7 r9 Hj. unfold lget_reg.
  rewrite (Scan4_regN7 c K j r7 r9).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl j Hj). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl j Hj). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32).
    apply scan_add104_lt_two32. exact Hj.
Qed.

Lemma Scan4_mem :
  forall c K j r7 r9 a,
    mem_get (lp_mem (Scan4 c K j r7 r9)) a =
    mem_get (lp_mem (S30 c K)) a.
Proof.
  intros. unfold Scan4. rewrite literal_lp_mem_pADD.
  unfold Scan3. rewrite literal_lp_mem_pSHL.
  unfold Scan2. rewrite literal_lp_mem_pJMP.
  unfold Scan1. rewrite literal_lp_mem_pCMP.
  unfold Scan. reflexivity.
Qed.

Lemma Scan5_regN9 :
  forall c K j r7 r9, j < 40 ->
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
  rewrite (Scan4_reg7 c K j r7 r9 Hj).
  change (word_payload
    (mem_get (lp_mem (Scan4 c K j r7 r9)) (j * 8 + 104 + 0)) =
    word_payload (mem_get (lp_mem (S30 c K)) (fixture_table_base + 8 * j))).
  replace (j * 8 + 104 + 0)
    with (fixture_table_base + 8 * j) by (unfold fixture_table_base; lia).
  rewrite (Scan4_mem c K j r7 r9 (fixture_table_base + 8 * j)).
  reflexivity.
Qed.

Lemma Scan5_regN1 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan5 c K j r7 r9)) 1 = 5%N.
Proof.
  intros. unfold Scan5, Scan4, Scan3, Scan2, Scan1, Scan.
  change (lget_regN (lp_reg (S30 c K)) 1 = 5%N).
  exact (S30_regN1 c K).
Qed.

Lemma Scan5_regN8 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan5 c K j r7 r9)) 8 = N.of_nat j.
Proof. intros. reflexivity. Qed.

Lemma Scan6_k :
  forall c K j r7 r9, j < 40 -> lp_k (Scan6 c K j r7 r9) = 1.
Proof.
  intros c K j r7 r9 Hj. unfold Scan6.
  change (pack_k
    (N.eqb (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Scan5 c K j r7 r9)) 1))
    (N.ltb (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)
           (lget_regN (lp_reg (Scan5 c K j r7 r9)) 1)) = 1).
  rewrite (Scan5_regN9 c K j r7 r9 Hj).
  rewrite (Scan5_regN1 c K j r7 r9).
  rewrite (scan_table_word_eqb_5_false c K j Hj).
  rewrite (scan_table_word_ltb_5_true c K j Hj).
  reflexivity.
Qed.

Lemma Scan6_regN8 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan6 c K j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold Scan6. rewrite lp_exec_cmp_regN.
  exact (Scan5_regN8 c K j r7 r9).
Qed.

Lemma Scan7_regN8 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan7 c K j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold Scan7. rewrite lp_exec_jmp_regN.
  exact (Scan6_regN8 c K j r7 r9).
Qed.

Lemma Scan7_regN13 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan7 c K j r7 r9)) 13 = 1%N.
Proof. intros. reflexivity. Qed.

Lemma Scan7_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan7 c K j r7 r9) = 79.
Proof.
  intros c K j r7 r9 Hj. unfold Scan7.
  change ((if pred_passes (pred_nat pNE) (lp_k (Scan6 c K j r7 r9))
           then 79 else S (lp_pc (Scan6 c K j r7 r9))) = 79).
  rewrite (Scan6_k c K j r7 r9 Hj).
  rewrite (Scan6_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan8_regN8 :
  forall c K j r7 r9, j < 40 ->
    lget_regN (lp_reg (Scan8 c K j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros c K j r7 r9 Hj. unfold Scan8.
  change (lget_regN
    (lset_word (lp_reg (Scan7 c K j r7 r9)) 8
      (mod32N (N.add (lget_regN (lp_reg (Scan7 c K j r7 r9)) 8)
                      (lget_regN (lp_reg (Scan7 c K j r7 r9)) 13)))) 8 =
    N.of_nat (j + 1)).
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (rewrite Scan7_length; lia).
  rewrite (Scan7_regN8 c K j r7 r9).
  rewrite (Scan7_regN13 c K j r7 r9).
  apply scan_mod32N_succ. exact Hj.
Qed.

Lemma Scan8_k :
  forall c K j r7 r9, j < 40 -> lp_k (Scan8 c K j r7 r9) = 0.
Proof.
  intros c K j r7 r9 Hj. unfold Scan8.
  change (pack_k
    (N.eqb (mod32N (N.add
      (lget_regN (lp_reg (Scan7 c K j r7 r9)) 8)
      (lget_regN (lp_reg (Scan7 c K j r7 r9)) 13))) 0%N)
    (N.leb two32 (N.add
      (lget_regN (lp_reg (Scan7 c K j r7 r9)) 8)
      (lget_regN (lp_reg (Scan7 c K j r7 r9)) 13))) = 0).
  rewrite (Scan7_regN8 c K j r7 r9).
  rewrite (Scan7_regN13 c K j r7 r9).
  apply scan_add_k_zero. exact Hj.
Qed.

Lemma Scan8_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan8 c K j r7 r9) = 80.
Proof.
  intros c K j r7 r9 Hj. unfold Scan8.
  change (S (lp_pc (Scan7 c K j r7 r9)) = 80).
  rewrite (Scan7_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma Scan9_pc :
  forall c K j r7 r9, j < 40 -> lp_pc (Scan9 c K j r7 r9) = 47.
Proof.
  intros c K j r7 r9 Hj. unfold Scan9.
  change ((if pred_passes (pred_nat pALWAYS) (lp_k (Scan8 c K j r7 r9))
           then 47 else S (lp_pc (Scan8 c K j r7 r9))) = 47).
  rewrite (Scan8_k c K j r7 r9 Hj).
  rewrite (Scan8_pc c K j r7 r9 Hj). reflexivity.
Qed.

Lemma lp_run_succ :
  forall n L, lp_halted L = false -> lp_run (S n) L = lp_run n (lp_step L).
Proof.
  intros. cbn [lp_run]. rewrite H. reflexivity.
Qed.

Lemma Scan_step1 :
  forall c K j r7 r9, lp_step (Scan c K j r7 r9) = Scan1 c K j r7 r9.
Proof.
  intros. unfold lp_step, Scan1.
  rewrite (Scan_pc c K j r7 r9).
  rewrite (Scan_decode c K j r7 r9 47) by lia.
  reflexivity.
Qed.
Lemma Scan_step2 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan1 c K j r7 r9) = Scan2 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan2.
  rewrite (Scan1_pc c K j r7 r9).
  rewrite (Scan1_decode c K j r7 r9 48) by lia.
  reflexivity.
Qed.
Lemma Scan_step3 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan2 c K j r7 r9) = Scan3 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan3.
  rewrite (Scan2_pc c K j r7 r9 Hj).
  rewrite (Scan2_decode c K j r7 r9 49) by lia.
  reflexivity.
Qed.
Lemma Scan_step4 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan3 c K j r7 r9) = Scan4 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan4.
  rewrite (Scan3_pc c K j r7 r9 Hj).
  rewrite (Scan3_decode c K j r7 r9 50) by lia.
  reflexivity.
Qed.
Lemma Scan_step5 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan4 c K j r7 r9) = Scan5 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan5.
  rewrite (Scan4_pc c K j r7 r9 Hj).
  rewrite (Scan4_decode c K j r7 r9 51) by lia.
  reflexivity.
Qed.
Lemma Scan_step6 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan5 c K j r7 r9) = Scan6 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan6.
  rewrite (Scan5_pc c K j r7 r9 Hj).
  rewrite (Scan5_decode c K j r7 r9 52) by lia.
  reflexivity.
Qed.
Lemma Scan_step7 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan6 c K j r7 r9) = Scan7 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan7.
  rewrite (Scan6_pc c K j r7 r9 Hj).
  rewrite (Scan6_decode c K j r7 r9 53) by lia.
  reflexivity.
Qed.
Lemma Scan_step8 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan7 c K j r7 r9) = Scan8 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan8.
  rewrite (Scan7_pc c K j r7 r9 Hj).
  rewrite (Scan7_decode c K j r7 r9 79) by lia.
  reflexivity.
Qed.
Lemma Scan_step9 :
  forall c K j r7 r9, j < 40 ->
    lp_step (Scan8 c K j r7 r9) = Scan9 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj. unfold lp_step, Scan9.
  rewrite (Scan8_pc c K j r7 r9 Hj).
  rewrite (Scan8_decode c K j r7 r9 80) by lia.
  reflexivity.
Qed.

Lemma Scan_run_nine :
  forall c K j r7 r9, j < 40 ->
    lp_run 9 (Scan c K j r7 r9) = Scan9 c K j r7 r9.
Proof.
  intros c K j r7 r9 Hj.
  rewrite (lp_run_succ 8 (Scan c K j r7 r9)
    (Scan_halted c K j r7 r9)).
  rewrite (Scan_step1 c K j r7 r9).
  rewrite (lp_run_succ 7 (Scan1 c K j r7 r9)
    (Scan1_halted c K j r7 r9)).
  rewrite (Scan_step2 c K j r7 r9 Hj).
  rewrite (lp_run_succ 6 (Scan2 c K j r7 r9)
    (Scan2_halted c K j r7 r9)).
  rewrite (Scan_step3 c K j r7 r9 Hj).
  rewrite (lp_run_succ 5 (Scan3 c K j r7 r9)
    (Scan3_halted c K j r7 r9)).
  rewrite (Scan_step4 c K j r7 r9 Hj).
  rewrite (lp_run_succ 4 (Scan4 c K j r7 r9)
    (Scan4_halted c K j r7 r9)).
  rewrite (Scan_step5 c K j r7 r9 Hj).
  rewrite (lp_run_succ 3 (Scan5 c K j r7 r9)
    (Scan5_halted c K j r7 r9)).
  rewrite (Scan_step6 c K j r7 r9 Hj).
  rewrite (lp_run_succ 2 (Scan6 c K j r7 r9)
    (Scan6_halted c K j r7 r9)).
  rewrite (Scan_step7 c K j r7 r9 Hj).
  rewrite (lp_run_succ 1 (Scan7 c K j r7 r9)
    (Scan7_halted c K j r7 r9)).
  rewrite (Scan_step8 c K j r7 r9 Hj).
  rewrite (lp_run_succ 0 (Scan8 c K j r7 r9)
    (Scan8_halted c K j r7 r9)).
  rewrite (Scan_step9 c K j r7 r9 Hj).
  reflexivity.
Qed.

Print Assumptions Scan6_k.
Print Assumptions Scan_run_nine.

(** ** Safety certificate for the nine-instruction block *)

Lemma Scan_run_safe_nine :
  forall c K j r7 r9, j < 40 ->
    lp_run_safe 9 (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros c K j r7 r9 Hj.
  change (lp_run_safe (S 8) (Scan c K j r7 r9) fixture_prog_full).
  eapply lp_run_safe_S.
  - exact (Scan_halted c K j r7 r9).
  - rewrite (Scan_pc c K j r7 r9).
    rewrite (Scan_decode c K j r7 r9 47) by lia. reflexivity.
  - rewrite (Scan_pc c K j r7 r9). reflexivity.
  - apply LPInstrSide_cmp; lia.
  - change (lp_run_safe 8 (Scan1 c K j r7 r9) fixture_prog_full).
    eapply lp_run_safe_S.
    + exact (Scan1_halted c K j r7 r9).
    + rewrite (Scan1_pc c K j r7 r9).
      rewrite (Scan1_decode c K j r7 r9 48) by lia. reflexivity.
    + rewrite (Scan1_pc c K j r7 r9). reflexivity.
    + apply LPInstrSide_jmp. rewrite (Scan1_k c K j r7 r9 Hj). lia.
    + change (lp_run_safe 7 (Scan2 c K j r7 r9) fixture_prog_full).
      eapply lp_run_safe_S.
      * exact (Scan2_halted c K j r7 r9).
      * rewrite (Scan2_pc c K j r7 r9 Hj).
        rewrite (Scan2_decode c K j r7 r9 49) by lia. reflexivity.
      * rewrite (Scan2_pc c K j r7 r9 Hj). reflexivity.
      * apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
        rewrite (Scan2_regN8 c K j r7 r9).
        rewrite Nat2N.id.
        change (j * 8 < 2 ^ 32).
        apply scan_mul8_lt_two32. exact Hj.
      * change (lp_run_safe 6 (Scan3 c K j r7 r9) fixture_prog_full).
        eapply lp_run_safe_S.
        -- exact (Scan3_halted c K j r7 r9).
        -- rewrite (Scan3_pc c K j r7 r9 Hj).
           rewrite (Scan3_decode c K j r7 r9 50) by lia. reflexivity.
        -- rewrite (Scan3_pc c K j r7 r9 Hj). reflexivity.
        -- apply LPInstrSide_add_local; [lia|lia|lia|lia|].
           rewrite (Scan3_regN7 c K j r7 r9).
           rewrite (Scan3_regN5 c K j r7 r9).
           rewrite (scan_to_nat_shl j Hj). rewrite Nat2N.id.
           change (j * 8 + 104 < 2 ^ 32).
           apply scan_add104_lt_two32. exact Hj.
        -- change (lp_run_safe 5 (Scan4 c K j r7 r9) fixture_prog_full).
           eapply lp_run_safe_S.
           ++ exact (Scan4_halted c K j r7 r9).
           ++ rewrite (Scan4_pc c K j r7 r9 Hj).
              rewrite (Scan4_decode c K j r7 r9 51) by lia. reflexivity.
           ++ rewrite (Scan4_pc c K j r7 r9 Hj). reflexivity.
           ++ apply LPInstrSide_ld; lia.
           ++ change (lp_run_safe 4 (Scan5 c K j r7 r9) fixture_prog_full).
              eapply lp_run_safe_S.
              ** exact (Scan5_halted c K j r7 r9).
              ** rewrite (Scan5_pc c K j r7 r9 Hj).
                 rewrite (Scan5_decode c K j r7 r9 52) by lia. reflexivity.
              ** rewrite (Scan5_pc c K j r7 r9 Hj). reflexivity.
              ** apply LPInstrSide_cmp; lia.
              ** change (lp_run_safe 3 (Scan6 c K j r7 r9) fixture_prog_full).
                 eapply lp_run_safe_S.
                 --- exact (Scan6_halted c K j r7 r9).
                 --- rewrite (Scan6_pc c K j r7 r9 Hj).
                     rewrite (Scan6_decode c K j r7 r9 53) by lia. reflexivity.
                 --- rewrite (Scan6_pc c K j r7 r9 Hj). reflexivity.
                 --- apply LPInstrSide_jmp.
                     rewrite (Scan6_k c K j r7 r9 Hj). lia.
                 --- change (lp_run_safe 2 (Scan7 c K j r7 r9) fixture_prog_full).
                     eapply lp_run_safe_S.
                     +++ exact (Scan7_halted c K j r7 r9).
                     +++ rewrite (Scan7_pc c K j r7 r9 Hj).
                         rewrite (Scan7_decode c K j r7 r9 79) by lia.
                         reflexivity.
                     +++ rewrite (Scan7_pc c K j r7 r9 Hj). reflexivity.
                     +++ apply LPInstrSide_add_local; [lia|lia|lia|lia|].
                         rewrite (Scan7_regN8 c K j r7 r9).
                         rewrite (Scan7_regN13 c K j r7 r9).
                         rewrite Nat2N.id.
                         change (j + 1 < 2 ^ 32).
                         apply scan_succ_lt_two32. exact Hj.
                     +++ change (lp_run_safe 1 (Scan8 c K j r7 r9) fixture_prog_full).
                         eapply lp_run_safe_S.
                         *** exact (Scan8_halted c K j r7 r9).
                         *** rewrite (Scan8_pc c K j r7 r9 Hj).
                             rewrite (Scan8_decode c K j r7 r9 80) by lia.
                             reflexivity.
                         *** rewrite (Scan8_pc c K j r7 r9 Hj). reflexivity.
                         *** apply LPInstrSide_jmp.
                             rewrite (Scan8_k c K j r7 r9 Hj). lia.
                         *** change (lp_run_safe 0 (Scan9 c K j r7 r9)
                                      fixture_prog_full).
                             cbn. exact I.
Qed.

Print Assumptions Scan_run_safe_nine.

(** ** Post-state identity of one scan step *)

Lemma lp_exec_add_regN_neq :
  forall L d a b i, i <> d ->
    lget_regN (lp_reg (lp_exec L (pADD d a b))) i = lget_regN (lp_reg L) i.
Proof.
  intros.
  change (lget_regN (lset_word (lp_reg L) d
    (mod32N (N.add (lget_regN (lp_reg L) a)
                    (lget_regN (lp_reg L) b)))) i = lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact H.
  reflexivity.
Qed.
Lemma lp_exec_shl_regN_neq :
  forall L d a imm i, i <> d ->
    lget_regN (lp_reg (lp_exec L (pSHL d a imm))) i = lget_regN (lp_reg L) i.
Proof.
  intros.
  change (lget_regN (lset_word (lp_reg L) d
    (shl32N (lget_regN (lp_reg L) a) (imm mod 32))) i =
    lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact H.
  reflexivity.
Qed.
Lemma lp_exec_ld_regN_neq :
  forall L d a imm i, i <> d ->
    lget_regN (lp_reg (lp_exec L (pLD d a imm))) i = lget_regN (lp_reg L) i.
Proof.
  intros.
  change (lget_regN (lset_word (lp_reg L) d
    (word_payload (mem_get (lp_mem L)
      (lget_reg (lp_reg L) a + imm)))) i = lget_regN (lp_reg L) i).
  rewrite (lget_regN_lset_word_neq _ d _ i) by exact H.
  reflexivity.
Qed.

Lemma nth_ext_nat :
  forall (A : Type) (l1 l2 : list A) (d : A),
    List.length l1 = List.length l2 ->
    (forall n, List.nth n l1 d = List.nth n l2 d) ->
    l1 = l2.
Proof.
  intros A l1. induction l1 as [|x1 xs IH]; intros l2 d Hlen Hnth.
  - destruct l2 as [|x2 xs2]; [reflexivity | simpl in Hlen; discriminate].
  - destruct l2 as [|x2 xs2]; [simpl in Hlen; discriminate |].
    simpl in Hlen. f_equal.
    + specialize (Hnth 0). simpl in Hnth. exact Hnth.
    + apply IH with d.
      * simpl in Hlen. lia.
      * intro n. specialize (Hnth (S n)). simpl in Hnth. exact Hnth.
Qed.

Lemma reg_ext :
  forall (r1 r2 : list N),
    List.length r1 = List.length r2 ->
    (forall i, lget_regN r1 i = lget_regN r2 i) -> r1 = r2.
Proof.
  intros r1 r2 Hlen H.
  apply nth_ext_nat with (d := 0%N); [exact Hlen |].
  intro n. unfold lget_regN. apply H.
Qed.

Lemma Scan_regN7 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan c K j r7 r9)) 7 = r7.
Proof.
  intros. unfold Scan.
  change (lget_regN
    (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9)
      8 (N.of_nat j)) 7 = r7).
  rewrite (lget_regN_lset_word_neq _ 8 _ 7) by lia.
  rewrite (lget_regN_lset_word_neq _ 9 _ 7) by lia.
  rewrite (lget_regN_lset_word_eq _ 7 _) by (rewrite S30_length; lia).
  reflexivity.
Qed.

Lemma Scan_regN9 :
  forall c K j r7 r9, lget_regN (lp_reg (Scan c K j r7 r9)) 9 = r9.
Proof.
  intros. unfold Scan.
  change (lget_regN
    (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9)
      8 (N.of_nat j)) 9 = r9).
  rewrite (lget_regN_lset_word_neq _ 8 _ 9) by lia.
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (rewrite lset_word_length; rewrite S30_length; lia).
  reflexivity.
Qed.

Lemma Scan_regN_other :
  forall c K j r7 r9 i,
    i <> 7 -> i <> 8 -> i <> 9 ->
    lget_regN (lp_reg (Scan c K j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros. unfold Scan.
  change (lget_regN
    (lset_word (lset_word (lset_word (lp_reg (S30 c K)) 7 r7) 9 r9)
      8 (N.of_nat j)) i = lget_regN (lp_reg (S30 c K)) i).
  repeat rewrite (lget_regN_lset_word_neq _ 8 _ i) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 9 _ i) by lia.
  repeat rewrite (lget_regN_lset_word_neq _ 7 _ i) by lia.
  reflexivity.
Qed.

Lemma Scan9_regN7 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan9 c K j r7 r9)) 7 =
    lget_regN (lp_reg (Scan4 c K j r7 r9)) 7.
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_regN.
  unfold Scan8. rewrite (lp_exec_add_regN_neq _ 8 _ _ 7) by lia.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 7) by lia.
  reflexivity.
Qed.

Lemma Scan9_regN9 :
  forall c K j r7 r9,
    lget_regN (lp_reg (Scan9 c K j r7 r9)) 9 =
    lget_regN (lp_reg (Scan5 c K j r7 r9)) 9.
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_regN.
  unfold Scan8. rewrite (lp_exec_add_regN_neq _ 8 _ _ 9) by lia.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  reflexivity.
Qed.

Lemma Scan9_regN8 :
  forall c K j r7 r9, j < 40 ->
    lget_regN (lp_reg (Scan9 c K j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_regN.
  apply (Scan8_regN8 c K j r7 r9). exact H.
Qed.

Lemma Scan9_regN_other :
  forall c K j r7 r9 i,
    i <> 7 -> i <> 8 -> i <> 9 ->
    lget_regN (lp_reg (Scan9 c K j r7 r9)) i =
    lget_regN (lp_reg (S30 c K)) i.
Proof.
  intros c K j r7 r9 i H7 H8 H9.
  unfold Scan9. rewrite lp_exec_jmp_regN.
  unfold Scan8. rewrite (lp_exec_add_regN_neq _ 8 _ _ i) by exact H8.
  unfold Scan7. rewrite lp_exec_jmp_regN.
  unfold Scan6. rewrite lp_exec_cmp_regN.
  unfold Scan5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 i) by exact H9.
  unfold Scan4. rewrite (lp_exec_add_regN_neq _ 7 _ _ i) by exact H7.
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

Lemma Scan9_reg_eq :
  forall c K j r7 r9, j < 40 ->
    lp_reg (Scan9 c K j r7 r9) =
    lp_reg (Scan c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
Proof.
  intros c K j r7 r9 Hj.
  apply reg_ext.
  - rewrite Scan9_length, Scan_length. reflexivity.
  - intro i.
    destruct (Nat.eq_dec i 7) as [-> | Hi7].
    + rewrite (Scan9_regN7 c K j r7 r9).
      rewrite (Scan_regN7 c K (j+1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
      reflexivity.
    + destruct (Nat.eq_dec i 8) as [-> | Hi8].
      * rewrite (Scan9_regN8 c K j r7 r9 Hj).
        rewrite (Scan_regN8 c K (j+1)
          (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
          (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
        reflexivity.
      * destruct (Nat.eq_dec i 9) as [-> | Hi9].
        -- rewrite (Scan9_regN9 c K j r7 r9).
           rewrite (Scan_regN9 c K (j+1)
             (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
             (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
           reflexivity.
        -- rewrite (Scan9_regN_other c K j r7 r9 i Hi7 Hi8 Hi9).
           rewrite (Scan_regN_other c K (j+1)
             (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
             (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) i
             Hi7 Hi8 Hi9).
           reflexivity.
Qed.

Print Assumptions Scan9_reg_eq.

(** ** Full state identity and skip-phase iteration *)

Lemma lp_exec_cmp_out :
  forall L a b, lp_out (lp_exec L (pCMP a b)) = lp_out L.
Proof. reflexivity. Qed.
Lemma lp_exec_jmp_out :
  forall L p t, lp_out (lp_exec L (pJMP p t)) = lp_out L.
Proof. reflexivity. Qed.
Lemma lp_exec_shl_out :
  forall L d a imm, lp_out (lp_exec L (pSHL d a imm)) = lp_out L.
Proof. reflexivity. Qed.
Lemma lp_exec_add_out :
  forall L d a b, lp_out (lp_exec L (pADD d a b)) = lp_out L.
Proof. reflexivity. Qed.
Lemma lp_exec_ld_out :
  forall L d a imm, lp_out (lp_exec L (pLD d a imm)) = lp_out L.
Proof. reflexivity. Qed.

Lemma Scan_mem :
  forall c K j r7 r9, lp_mem (Scan c K j r7 r9) = lp_mem (S30 c K).
Proof. intros. reflexivity. Qed.

Lemma Scan_out :
  forall c K j r7 r9, lp_out (Scan c K j r7 r9) = lp_out (S30 c K).
Proof. intros. reflexivity. Qed.

Lemma Scan9_mem :
  forall c K j r7 r9, lp_mem (Scan9 c K j r7 r9) = lp_mem (S30 c K).
Proof.
  intros. unfold Scan9. rewrite literal_lp_mem_pJMP.
  unfold Scan8. rewrite literal_lp_mem_pADD.
  unfold Scan7. rewrite literal_lp_mem_pJMP.
  unfold Scan6. rewrite literal_lp_mem_pCMP.
  unfold Scan5. rewrite literal_lp_mem_pLD.
  unfold Scan4. rewrite literal_lp_mem_pADD.
  unfold Scan3. rewrite literal_lp_mem_pSHL.
  unfold Scan2. rewrite literal_lp_mem_pJMP.
  unfold Scan1. rewrite literal_lp_mem_pCMP.
  unfold Scan. reflexivity.
Qed.

Lemma Scan9_out :
  forall c K j r7 r9, lp_out (Scan9 c K j r7 r9) = lp_out (S30 c K).
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_out.
  unfold Scan8. rewrite lp_exec_add_out.
  unfold Scan7. rewrite lp_exec_jmp_out.
  unfold Scan6. rewrite lp_exec_cmp_out.
  unfold Scan5. rewrite lp_exec_ld_out.
  unfold Scan4. rewrite lp_exec_add_out.
  unfold Scan3. rewrite lp_exec_shl_out.
  unfold Scan2. rewrite lp_exec_jmp_out.
  unfold Scan1. rewrite lp_exec_cmp_out.
  unfold Scan. reflexivity.
Qed.

Lemma lp_state_eq :
  forall L1 L2,
    lp_pc L1 = lp_pc L2 ->
    lp_reg L1 = lp_reg L2 ->
    lp_mem L1 = lp_mem L2 ->
    lp_k L1 = lp_k L2 ->
    lp_halted L1 = lp_halted L2 ->
    lp_out L1 = lp_out L2 ->
    L1 = L2.
Proof.
  intros [p1 r1 m1 k1 h1 o1] [p2 r2 m2 k2 h2 o2].
  simpl. intros. subst. reflexivity.
Qed.

Lemma lp_exec_jmp_k :
  forall L p t, lp_k (lp_exec L (pJMP p t)) = lp_k L.
Proof. reflexivity. Qed.

Lemma Scan_k :
  forall c K j r7 r9, lp_k (Scan c K j r7 r9) = 0.
Proof. intros. reflexivity. Qed.

Lemma Scan9_k :
  forall c K j r7 r9, j < 40 -> lp_k (Scan9 c K j r7 r9) = 0.
Proof.
  intros. unfold Scan9. rewrite lp_exec_jmp_k.
  exact (Scan8_k c K j r7 r9 H).
Qed.

Lemma Scan9_eq_Scan_succ :
  forall c K j r7 r9, j < 40 ->
    Scan9 c K j r7 r9 =
    Scan c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9).
Proof.
  intros c K j r7 r9 Hj.
  apply lp_state_eq.
  - rewrite (Scan9_pc c K j r7 r9 Hj). reflexivity.
  - apply (Scan9_reg_eq c K j r7 r9 Hj).
  - rewrite (Scan9_mem c K j r7 r9).
    rewrite (Scan_mem c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
    reflexivity.
  - rewrite (Scan9_k c K j r7 r9 Hj). reflexivity.
  - rewrite (Scan9_halted c K j r7 r9). reflexivity.
  - rewrite (Scan9_out c K j r7 r9).
    rewrite (Scan_out c K (j + 1)
      (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
      (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9)).
    reflexivity.
Qed.

Lemma Scan_step_full :
  forall c K j r7 r9, j < 40 ->
    lp_run 9 (Scan c K j r7 r9) =
      Scan c K (j + 1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) /\
    lp_run_safe 9 (Scan c K j r7 r9) fixture_prog_full.
Proof.
  intros. split.
  - rewrite (Scan_run_nine c K j r7 r9 H).
    apply (Scan9_eq_Scan_succ c K j r7 r9 H).
  - apply (Scan_run_safe_nine c K j r7 r9 H).
Qed.

Fixpoint scan_run
    (c : AddressConfig) (K j : nat) (r7 r9 : N) (n : nat) : LPState :=
  match n with
  | 0 => Scan c K j r7 r9
  | S n' =>
      scan_run c K (j + 1)
        (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
        (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) n'
  end.

Lemma scan_iter_spec :
  forall c K j r7 r9 n,
    j + n <= 40 ->
    lp_run_safe (9 * n) (Scan c K j r7 r9) fixture_prog_full /\
    lp_run (9 * n) (Scan c K j r7 r9) = scan_run c K j r7 r9 n.
Proof.
  intros c K j r7 r9 n. revert j r7 r9.
  induction n as [|n IH]; intros j r7 r9 Hle.
  - simpl. split; [exact I | reflexivity].
  - assert (Hj : j < 40) by lia.
    assert (Hle' : j + 1 + n <= 40) by lia.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    change (lp_run_safe (9 * S n) (Scan c K j r7 r9) fixture_prog_full /\
            lp_run (9 * S n) (Scan c K j r7 r9) =
            scan_run c K (j + 1)
              (lget_regN (lp_reg (Scan4 c K j r7 r9)) 7)
              (lget_regN (lp_reg (Scan5 c K j r7 r9)) 9) n).
    split.
    + rewrite Hfuel.
      eapply lp_run_safe_append with (a := 9) (b := 9 * n).
      * apply (Scan_run_safe_nine c K j r7 r9 Hj).
      * rewrite (Scan_run_nine c K j r7 r9 Hj).
        rewrite (Scan9_eq_Scan_succ c K j r7 r9 Hj).
        exact (proj1 (IH (j+1) _ _ Hle')).
    + rewrite Hfuel.
      rewrite (lp_run_add 9 (9 * n) (Scan c K j r7 r9)).
      2: { rewrite (Scan_run_nine c K j r7 r9 Hj).
           exact (Scan9_halted c K j r7 r9). }
      rewrite (Scan_run_nine c K j r7 r9 Hj).
      rewrite (Scan9_eq_Scan_succ c K j r7 r9 Hj).
      exact (proj2 (IH (j+1) _ _ Hle')).
Qed.

Print Assumptions Scan_step_full.
Print Assumptions scan_iter_spec.
