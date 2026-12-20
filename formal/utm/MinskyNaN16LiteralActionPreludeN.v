(** * Tape-size-parameterized action invariant

    [ActionInvN tn] is the [N] analogue of [ActionInv]: the memory facts
    are the [N] ones, the head bound is [head < tn], and the register
    facts are unchanged.  At [tn = 256] it is the same predicate. *)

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
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralExecN
  MinskyNaN16LiteralActionPrelude.

Definition ActionInvN (tn : nat) (L : LPState) (j head : nat) : Prop :=
  lp_pc L = 57 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wfN tn (lp_mem L) /\
  CodeOKmN tn (lp_mem L) /\
  TableRowInvN tn (lp_mem L) j /\
  lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104) /\
  lget_regN (lp_reg L) 2 = N.of_nat head /\
  lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) /\
  lget_regN (lp_reg L) 0 = 0%N /\
  lget_regN (lp_reg L) 13 = 1%N /\
  j < 184 /\
  head < tn.

Lemma AIN_pc :
  forall tn L j head, ActionInvN tn L j head -> lp_pc L = 57.
Proof. intros tn L j head H. exact (proj1 H). Qed.

Lemma AIN_halted :
  forall tn L j head, ActionInvN tn L j head -> lp_halted L = false.
Proof. intros tn L j head H. exact (proj1 (proj2 H)). Qed.

Lemma AIN_len :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg L) = 16.
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma AIN_wf :
  forall tn L j head, ActionInvN tn L j head -> MemP_wfN tn (lp_mem L).
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma AIN_code :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem L).
Proof. intros tn L j head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma AIN_table :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem L) j.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))).
Qed.

Lemma AIN_reg7 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))).
Qed.

Lemma AIN_reg2 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 2 = N.of_nat head.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))).
Qed.

Lemma AIN_reg3 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head).
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))).
Qed.

Lemma AIN_reg0 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 0 = 0%N.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))).
Qed.

Lemma AIN_reg13 :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg L) 13 = 1%N.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))))).
Qed.

Lemma AIN_j :
  forall tn L j head, ActionInvN tn L j head -> j < 184.
Proof.
  intros tn L j head H.
  exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))))).
Qed.

Lemma AIN_head :
  forall tn L j head, ActionInvN tn L j head -> head < tn.
Proof.
  intros tn L j head H.
  exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))))).
Qed.

Lemma ActionInvN_256 :
  forall L j head, ActionInvN 256 L j head <-> ActionInv L j head.
Proof.
  intros L j head. split.
  - intros (Hp & Hh & Hl & Hw & Hc & Ht & H7 & H2 & H3 & H0 & H13 & Hj & Hhd).
    split; [exact Hp|].
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj1 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj1 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj1 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H7|].
    split; [exact H2|].
    split; [exact H3|].
    split; [exact H0|].
    split; [exact H13|].
    split; [exact Hj|].
    exact Hhd.
  - intros (Hp & Hh & Hl & Hw & Hc & Ht & H7 & H2 & H3 & H0 & H13 & Hj & Hhd).
    split; [exact Hp|].
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj2 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj2 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj2 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H7|].
    split; [exact H2|].
    split; [exact H3|].
    split; [exact H0|].
    split; [exact H13|].
    split; [exact Hj|].
    exact Hhd.
Qed.

Print Assumptions ActionInvN_256.
Print Assumptions AIN_head.

(** ** Action prelude stages A1-A3 *)

Definition A1N (tn : nat) (L : LPState) : LPState := lp_execN tn L (pLD 9 7 2).
Definition A2N (tn : nat) (L : LPState) : LPState := lp_execN tn (A1N tn L) (pST 9 3 0).
Definition A3N (tn : nat) (L : LPState) : LPState := lp_execN tn (A2N tn L) (pLD 9 7 3).
Definition A4N (tn : nat) (L : LPState) : LPState := lp_execN tn (A3N tn L) (pMOVI 10 0).
Definition A5N (tn : nat) (L : LPState) : LPState := lp_execN tn (A4N tn L) (pCMP 9 10).
Definition A6N (tn : nat) (L : LPState) : LPState := lp_execN tn (A5N tn L) (pJMP pEQ 67).

Lemma A1_pcN :
  forall tn L j head, ActionInvN tn L j head -> lp_pc (A1N tn L) = 58.
Proof. intros. unfold A1N. rewrite lp_execN_ld_pc, (AIN_pc tn L j head H). reflexivity. Qed.

Lemma A1_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A1N tn L) = false.
Proof. intros. unfold A1N. rewrite lp_execN_ld_halted. exact (AIN_halted tn L j head H). Qed.

Lemma A1_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A1N tn L)) = 16.
Proof. intros. unfold A1N. rewrite lp_execN_reg_length. exact (AIN_len tn L j head H). Qed.

Lemma A1_memN : forall tn L, lp_mem (A1N tn L) = lp_mem L.
Proof. intros. unfold A1N. apply literal_lp_memN_pLD. Qed.

Lemma A1_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A1N tn L)).
Proof. intros. rewrite A1_memN. exact (AIN_code tn L j head H). Qed.

Lemma A1_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A1N tn L)) j.
Proof. intros. rewrite A1_memN. exact (AIN_table tn L j head H). Qed.

Lemma A1_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A1N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 7) by lia.
  exact (AIN_reg7 tn L j head H).
Qed.

Lemma A1_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A1N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 2) by lia.
  exact (AIN_reg2 tn L j head H).
Qed.

Lemma A1_regN3N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A1N tn L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 3) by lia.
  exact (AIN_reg3 tn L j head H).
Qed.

Lemma A1_regN0N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A1N tn L)) 0 = 0%N.
Proof.
  intros. unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 0) by lia.
  exact (AIN_reg0 tn L j head H).
Qed.

Lemma A1_regN9N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A1N tn L)) 9 =
    N.of_nat (nth 2 (nth j fixture_table []) 0).
Proof.
  intros tn L j head H. unfold A1N.
  rewrite (lp_execN_ld_regN_eq tn L 9 7 2)
    by (rewrite (AIN_len tn L j head H); lia).
  rewrite (reg7_of_N L j (AIN_reg7 tn L j head H)).
  replace (j * 8 + 104 + 2)
    with (fixture_table_base + 8 * j + 2) by (unfold fixture_table_base; lia).
  exact (AIN_table tn L j head H 2 ltac:(lia)).
Qed.

Lemma A2_pcN :
  forall tn L j head, ActionInvN tn L j head -> lp_pc (A2N tn L) = 59.
Proof. intros. unfold A2N. rewrite lp_execN_st_pc, (A1_pcN tn L j head H). reflexivity. Qed.

Lemma A2_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A2N tn L) = false.
Proof. intros. unfold A2N. rewrite lp_execN_st_halted. exact (A1_haltedN tn L j head H). Qed.

Lemma A2_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A2N tn L)) = 16.
Proof. intros. unfold A2N. rewrite lp_execN_reg_length. exact (A1_lenN tn L j head H). Qed.

Lemma A2_wfN :
  forall tn L j head, ActionInvN tn L j head -> MemP_wfN tn (lp_mem (A2N tn L)).
Proof.
  intros. unfold A2N. apply lp_execN_mem_wf. rewrite A1_memN.
  exact (AIN_wf tn L j head H).
Qed.

Lemma A2_memN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_mem (A2N tn L) =
    mem_setN tn (lp_mem L) (tape_lo + head)
      (nan_mkwordN (lget_regN (lp_reg (A1N tn L)) 9) 10).
Proof.
  intros. unfold A2N. rewrite lp_execN_st_mem, A1_memN.
  change (mem_setN tn (lp_mem L)
    (lget_reg (lp_reg (A1N tn L)) 3 + 0)
    (nan_mkwordN (lget_regN (lp_reg (A1N tn L)) 9) 10) =
    mem_setN tn (lp_mem L) (tape_lo + head)
      (nan_mkwordN (lget_regN (lp_reg (A1N tn L)) 9) 10)).
  rewrite (reg3_of_N (A1N tn L) head (A1_regN3N tn L j head H)).
  replace (tape_lo + head + 0) with (tape_lo + head) by lia.
  reflexivity.
Qed.

Lemma A2_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A2N tn L)).
Proof.
  intros. rewrite (A2_memN tn L j head H).
  apply CodeOKmN_mem_setN_tape.
  - exact (AIN_wf tn L j head H).
  - exact (AIN_head tn L j head H).
  - exact (A1_codeN tn L j head H).
Qed.

Lemma A2_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A2N tn L)) j.
Proof.
  intros. rewrite (A2_memN tn L j head H).
  apply TableRowInvN_mem_setN_tape.
  - exact (AIN_wf tn L j head H).
  - exact (AIN_j tn L j head H).
  - exact (AIN_head tn L j head H).
  - exact (AIN_table tn L j head H).
Qed.

Lemma A2_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A2N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold A2N. rewrite lp_execN_st_regN.
  exact (A1_regN7N tn L j head H).
Qed.

Lemma A2_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A2N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold A2N. rewrite lp_execN_st_regN.
  exact (A1_regN2N tn L j head H).
Qed.

Lemma A2_regN3N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A2N tn L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. unfold A2N. rewrite lp_execN_st_regN.
  exact (A1_regN3N tn L j head H).
Qed.

Lemma A2_regN0N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A2N tn L)) 0 = 0%N.
Proof.
  intros. unfold A2N. rewrite lp_execN_st_regN.
  exact (A1_regN0N tn L j head H).
Qed.

Lemma A3_pcN :
  forall tn L j head, ActionInvN tn L j head -> lp_pc (A3N tn L) = 60.
Proof. intros. unfold A3N. rewrite lp_execN_ld_pc, (A2_pcN tn L j head H). reflexivity. Qed.

Lemma A3_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A3N tn L) = false.
Proof. intros. unfold A3N. rewrite lp_execN_ld_halted. exact (A2_haltedN tn L j head H). Qed.

Lemma A3_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A3N tn L)) = 16.
Proof. intros. unfold A3N. rewrite lp_execN_reg_length. exact (A2_lenN tn L j head H). Qed.

Lemma A3_memN : forall tn L, lp_mem (A3N tn L) = lp_mem (A2N tn L).
Proof. intros. unfold A3N. apply literal_lp_memN_pLD. Qed.

Lemma A3_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A3N tn L)).
Proof. intros. rewrite A3_memN. exact (A2_codeN tn L j head H). Qed.

Lemma A3_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A3N tn L)) j.
Proof. intros. rewrite A3_memN. exact (A2_tableN tn L j head H). Qed.

Lemma A3_regN9N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A3N tn L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros tn L j head H. unfold A3N.
  rewrite (lp_execN_ld_regN_eq tn (A2N tn L) 9 7 3)
    by (rewrite (A2_lenN tn L j head H); lia).
  change (word_payload
    (mem_getN tn (lp_mem (A2N tn L))
      (lget_reg (lp_reg (A2N tn L)) 7 + 3)) =
    N.of_nat (nth 3 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (A2N tn L) j (A2_regN7N tn L j head H)).
  replace (j * 8 + 104 + 3)
    with (fixture_table_base + 8 * j + 3) by (unfold fixture_table_base; lia).
  exact (A2_tableN tn L j head H 3 ltac:(lia)).
Qed.

Print Assumptions A3_regN9N.
