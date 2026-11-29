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
