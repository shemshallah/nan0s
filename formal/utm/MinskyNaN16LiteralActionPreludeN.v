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

(** ** Action prelude stages A4-A6 *)

Lemma A4_pcN :
  forall tn L j head, ActionInvN tn L j head -> lp_pc (A4N tn L) = 61.
Proof. intros. unfold A4N. rewrite lp_execN_movi_pc, (A3_pcN tn L j head H). reflexivity. Qed.

Lemma A4_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A4N tn L) = false.
Proof. intros. unfold A4N. rewrite lp_execN_movi_halted. exact (A3_haltedN tn L j head H). Qed.

Lemma A4_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A4N tn L)) = 16.
Proof. intros. unfold A4N. rewrite lp_execN_reg_length. exact (A3_lenN tn L j head H). Qed.

Lemma A4_memN : forall tn L, lp_mem (A4N tn L) = lp_mem (A3N tn L).
Proof. intros. unfold A4N. apply literal_lp_memN_pMOVI. Qed.

Lemma A4_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A4N tn L)).
Proof. intros. rewrite A4_memN. exact (A3_codeN tn L j head H). Qed.

Lemma A4_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A4N tn L)) j.
Proof. intros. rewrite A4_memN. exact (A3_tableN tn L j head H). Qed.

Lemma A4_regN9N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A4N tn L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros. unfold A4N. rewrite (lp_execN_movi_regN_neq tn _ 10 0 9) by lia.
  exact (A3_regN9N tn L j head H).
Qed.

Lemma A4_regN10N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A4N tn L)) 10 = 0%N.
Proof.
  intros. unfold A4N.
  rewrite (lp_execN_movi_regN_eq tn _ 10 0)
    by (rewrite (A3_lenN tn L j head H); lia).
  reflexivity.
Qed.

Lemma A5_pcN :
  forall tn L j head, ActionInvN tn L j head -> lp_pc (A5N tn L) = 62.
Proof. intros. unfold A5N. rewrite lp_execN_cmp_pc, (A4_pcN tn L j head H). reflexivity. Qed.

Lemma A5_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A5N tn L) = false.
Proof. intros. unfold A5N. rewrite lp_execN_cmp_halted. exact (A4_haltedN tn L j head H). Qed.

Lemma A5_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A5N tn L)) = 16.
Proof. intros. unfold A5N. rewrite lp_execN_reg_length. exact (A4_lenN tn L j head H). Qed.

Lemma A5_memN : forall tn L, lp_mem (A5N tn L) = lp_mem (A4N tn L).
Proof. intros. unfold A5N. apply literal_lp_memN_pCMP. Qed.

Lemma A5_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A5N tn L)).
Proof. intros. rewrite A5_memN. exact (A4_codeN tn L j head H). Qed.

Lemma A5_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A5N tn L)) j.
Proof. intros. rewrite A5_memN. exact (A4_tableN tn L j head H). Qed.

Lemma A5_kN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_k (A5N tn L) =
    pack_k
      (N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N)
      (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N).
Proof.
  intros. unfold A5N. rewrite lp_execN_cmp_k.
  rewrite (A4_regN9N tn L j head H), (A4_regN10N tn L j head H).
  reflexivity.
Qed.

Lemma A6_pc_move0N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_pc (A6N tn L) = 67.
Proof.
  intros. unfold A6N.
  rewrite lp_execN_jmp_pc, (A5_pcN tn L j head H), (A5_kN tn L j head H).
  rewrite H0, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma A6_pc_move_ne0N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_pc (A6N tn L) = 63.
Proof.
  intros. unfold A6N.
  rewrite lp_execN_jmp_pc, (A5_pcN tn L j head H), (A5_kN tn L j head H).
  assert (Heqb : N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E.
    repeat rewrite Nat2N.id in E. cbn in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 0%N);
    reflexivity.
Qed.

Lemma A6_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A6N tn L)) 2 = N.of_nat head.
Proof.
  intros tn L j head H. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 2) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 2) by lia.
  exact (A2_regN2N tn L j head H).
Qed.

Lemma A6_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A6N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 7) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 7) by lia.
  exact (A2_regN7N tn L j head H).
Qed.

Lemma A6_regN13N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A6N tn L)) 13 = 1%N.
Proof.
  intros tn L j head H. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 13) by lia.
  unfold A2N. rewrite lp_execN_st_regN.
  unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 13) by lia.
  exact (AIN_reg13 tn L j head H).
Qed.

Lemma A6_regN9N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (A6N tn L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros tn L j head H. unfold A6N, A5N, A4N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 9) by lia.
  exact (A3_regN9N tn L j head H).
Qed.

Lemma A6_regN15_genN :
  forall tn L, lget_regN (lp_reg (A6N tn L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros tn L. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 15) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 15) by lia.
  unfold A2N. rewrite lp_execN_st_regN.
  unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 15) by lia.
  reflexivity.
Qed.

Lemma A6_regN0_genN :
  forall tn L, lget_regN (lp_reg (A6N tn L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros tn L. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 0) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 0) by lia.
  unfold A2N. rewrite lp_execN_st_regN.
  unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 0) by lia.
  reflexivity.
Qed.

Lemma A6_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (A6N tn L) = false.
Proof.
  intros. unfold A6N. rewrite lp_execN_jmp_halted. exact (A5_haltedN tn L j head H).
Qed.

Lemma A6_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (A6N tn L)) = 16.
Proof. intros. unfold A6N. rewrite lp_execN_reg_length. exact (A5_lenN tn L j head H). Qed.

Lemma A6_memN : forall tn L, lp_mem (A6N tn L) = lp_mem (A5N tn L).
Proof. intros. unfold A6N. apply literal_lp_memN_pJMP. Qed.

Lemma A6_wfN :
  forall tn L j head, ActionInvN tn L j head -> MemP_wfN tn (lp_mem (A6N tn L)).
Proof.
  intros. rewrite A6_memN, A5_memN, A4_memN, A3_memN.
  apply (A2_wfN tn L j head H).
Qed.

Lemma A6_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (A6N tn L)).
Proof. intros. rewrite A6_memN. exact (A5_codeN tn L j head H). Qed.

Lemma A6_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (A6N tn L)) j.
Proof. intros. rewrite A6_memN. exact (A5_tableN tn L j head H). Qed.

Print Assumptions A6_tableN.

(** ** Action prelude steps and run *)

Lemma A1_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn L = A1N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A1N.
  rewrite (AIN_pc tn L j head H).
  rewrite (AIN_code tn L j head H 57 ltac:(lia)). reflexivity.
Qed.

Lemma A2_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn (A1N tn L) = A2N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A2N.
  rewrite (A1_pcN tn L j head H).
  rewrite (A1_codeN tn L j head H 58 ltac:(lia)). reflexivity.
Qed.

Lemma A3_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn (A2N tn L) = A3N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A3N.
  rewrite (A2_pcN tn L j head H).
  rewrite (A2_codeN tn L j head H 59 ltac:(lia)). reflexivity.
Qed.

Lemma A4_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn (A3N tn L) = A4N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A4N.
  rewrite (A3_pcN tn L j head H).
  rewrite (A3_codeN tn L j head H 60 ltac:(lia)). reflexivity.
Qed.

Lemma A5_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn (A4N tn L) = A5N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A5N.
  rewrite (A4_pcN tn L j head H).
  rewrite (A4_codeN tn L j head H 61 ltac:(lia)). reflexivity.
Qed.

Lemma A6_stepN :
  forall tn L j head, ActionInvN tn L j head -> lp_stepN tn (A5N tn L) = A6N tn L.
Proof.
  intros tn L j head H. unfold lp_stepN, A6N.
  rewrite (A5_pcN tn L j head H).
  rewrite (A5_codeN tn L j head H 62 ltac:(lia)). reflexivity.
Qed.

Lemma action_prelude_runN :
  forall tn L j head, ActionInvN tn L j head -> lp_runN tn 6 L = A6N tn L.
Proof.
  intros tn L j head H.
  rewrite (lp_run_succN tn 5 L (AIN_halted tn L j head H)).
  rewrite (A1_stepN tn L j head H).
  rewrite (lp_run_succN tn 4 (A1N tn L) (A1_haltedN tn L j head H)).
  rewrite (A2_stepN tn L j head H).
  rewrite (lp_run_succN tn 3 (A2N tn L) (A2_haltedN tn L j head H)).
  rewrite (A3_stepN tn L j head H).
  rewrite (lp_run_succN tn 2 (A3N tn L) (A3_haltedN tn L j head H)).
  rewrite (A4_stepN tn L j head H).
  rewrite (lp_run_succN tn 1 (A4N tn L) (A4_haltedN tn L j head H)).
  rewrite (A5_stepN tn L j head H).
  rewrite (lp_run_succN tn 0 (A5N tn L) (A5_haltedN tn L j head H)).
  rewrite (A6_stepN tn L j head H).
  reflexivity.
Qed.

Print Assumptions action_prelude_runN.

(** ** Move stage DL1-DL2 *)

Definition DL1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (A6N tn L) (pSUB 2 2 13).
Definition DL2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (DL1N tn L) (pJMP pALWAYS 70).

Lemma DL1_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 -> lp_pc (DL1N tn L) = 68.
Proof.
  intros. unfold DL1N. rewrite lp_execN_sub_pc.
  rewrite (A6_pc_move0N tn L j head H H0). reflexivity.
Qed.

Lemma DL1_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DL1N tn L) = false.
Proof.
  intros. unfold DL1N. rewrite lp_execN_sub_halted. exact (A6_haltedN tn L j head H).
Qed.

Lemma DL1_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DL1N tn L)) = 16.
Proof.
  intros. unfold DL1N. rewrite lp_execN_reg_length. exact (A6_lenN tn L j head H).
Qed.

Lemma DL1_memN : forall tn L, lp_mem (DL1N tn L) = lp_mem (A6N tn L).
Proof. intros. unfold DL1N. apply lp_execN_sub_mem. Qed.

Lemma DL1_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DL1N tn L)).
Proof. intros. rewrite DL1_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DL1_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DL1N tn L)) j.
Proof. intros. rewrite DL1_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DL1_k_lt4N :
  forall tn L j head, ActionInvN tn L j head -> lp_k (DL1N tn L) < 4.
Proof.
  intros. unfold DL1N. rewrite lp_execN_sub_k. apply pack_k_lt4.
Qed.

Lemma DL1_regN2N :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 -> 0 < head ->
    lget_regN (lp_reg (DL1N tn L)) 2 = N.of_nat (head - 1).
Proof.
  intros tn L j head H Htn Hpos. unfold DL1N.
  rewrite (lp_execN_sub_regN_eq tn (A6N tn L) 2 2 13)
    by (rewrite (A6_lenN tn L j head H); lia).
  rewrite (A6_regN2N tn L j head H).
  rewrite (A6_regN13N tn L j head H).
  replace (N.of_nat 1) with 1%N by reflexivity.
  rewrite (sub32N_pred head Hpos
    (Nat.lt_trans head tn (2 ^ 32) (AIN_head tn L j head H) Htn)).
  reflexivity.
Qed.

Lemma DL1_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DL1N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DL1N.
  rewrite (lp_execN_sub_regN_neq tn (A6N tn L) 2 2 13 7) by lia.
  exact (A6_regN7N tn L j head H).
Qed.

Lemma DL2_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 -> lp_pc (DL2N tn L) = 70.
Proof.
  intros. unfold DL2N. rewrite lp_execN_jmp_pc.
  rewrite (DL1_pcN tn L j head H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (DL1N tn L))
    (DL1_k_lt4N tn L j head H)).
  reflexivity.
Qed.

Lemma DL2_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DL2N tn L) = false.
Proof.
  intros. unfold DL2N. rewrite lp_execN_jmp_halted. exact (DL1_haltedN tn L j head H).
Qed.

Lemma DL2_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DL2N tn L)) = 16.
Proof.
  intros. unfold DL2N. rewrite lp_execN_reg_length. exact (DL1_lenN tn L j head H).
Qed.

Lemma DL2_memN : forall tn L, lp_mem (DL2N tn L) = lp_mem (A6N tn L).
Proof.
  intros. unfold DL2N. rewrite literal_lp_memN_pJMP, DL1_memN. reflexivity.
Qed.

Lemma DL2_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DL2N tn L)).
Proof. intros. rewrite DL2_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DL2_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DL2N tn L)) j.
Proof. intros. rewrite DL2_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DL2_regN2N :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 -> 0 < head ->
    lget_regN (lp_reg (DL2N tn L)) 2 = N.of_nat (head - 1).
Proof.
  intros. unfold DL2N. rewrite lp_execN_jmp_regN.
  exact (DL1_regN2N tn L j head H H0 H1).
Qed.

Lemma DL2_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DL2N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DL2N. rewrite lp_execN_jmp_regN.
  exact (DL1_regN7N tn L j head H).
Qed.

Lemma DL2_regN15_genN :
  forall tn L, lget_regN (lp_reg (DL2N tn L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DL2N, DL1N.
  rewrite lp_execN_jmp_regN.
  rewrite (lp_execN_sub_regN_neq tn _ 2 2 13 15) by lia.
  apply A6_regN15_genN.
Qed.

Lemma DL2_regN0_genN :
  forall tn L, lget_regN (lp_reg (DL2N tn L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DL2N, DL1N.
  rewrite lp_execN_jmp_regN.
  rewrite (lp_execN_sub_regN_neq tn _ 2 2 13 0) by lia.
  apply A6_regN0_genN.
Qed.

Lemma DL1_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_stepN tn (A6N tn L) = DL1N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DL1N.
  rewrite (A6_pc_move0N tn L j head H Hmove).
  rewrite (A6_codeN tn L j head H 67 ltac:(lia)). reflexivity.
Qed.

Lemma DL2_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_stepN tn (DL1N tn L) = DL2N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DL2N.
  rewrite (DL1_pcN tn L j head H Hmove).
  rewrite (DL1_codeN tn L j head H 68 ltac:(lia)). reflexivity.
Qed.

Lemma action_move0_runN :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 -> 0 < head ->
    nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 2 (A6N tn L) = DL2N tn L /\
    lp_pc (DL2N tn L) = 70 /\
    lp_halted (DL2N tn L) = false /\
    lget_regN (lp_reg (DL2N tn L)) 2 = N.of_nat (head - 1) /\
    lget_regN (lp_reg (DL2N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H Htn Hpos Hmove.
  assert (Hrun : lp_runN tn 2 (A6N tn L) = DL2N tn L).
  { rewrite (lp_run_succN tn 1 (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DL1_stepN tn L j head H Hmove).
    rewrite (lp_run_succN tn 0 (DL1N tn L) (DL1_haltedN tn L j head H)).
    apply (DL2_stepN tn L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DL2_pcN tn L j head H Hmove)|].
  split; [apply (DL2_haltedN tn L j head H)|].
  split; [apply (DL2_regN2N tn L j head H Htn Hpos)|].
  apply (DL2_regN7N tn L j head H).
Qed.

Print Assumptions action_move0_runN.

(** ** Move stage DR1-DR4 and DM *)

Definition DR1N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (A6N tn L) (pMOVI 10 2).
Definition DR2N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (DR1N tn L) (pCMP 9 10).
Definition DR3N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (DR2N tn L) (pJMP pEQ 69).
Definition DMN (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (DR3N tn L) (pJMP pALWAYS 70).
Definition DR4N (tn : nat) (L : LPState) : LPState :=
  lp_execN tn (DR3N tn L) (pADD 2 2 13).

Lemma DR1_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 -> lp_pc (DR1N tn L) = 64.
Proof.
  intros. unfold DR1N. rewrite lp_execN_movi_pc.
  rewrite (A6_pc_move_ne0N tn L j head H H0). reflexivity.
Qed.

Lemma DR1_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DR1N tn L) = false.
Proof.
  intros. unfold DR1N. rewrite lp_execN_movi_halted. exact (A6_haltedN tn L j head H).
Qed.

Lemma DR1_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DR1N tn L)) = 16.
Proof.
  intros. unfold DR1N. rewrite lp_execN_reg_length. exact (A6_lenN tn L j head H).
Qed.

Lemma DR1_memN : forall tn L, lp_mem (DR1N tn L) = lp_mem (A6N tn L).
Proof. intros. unfold DR1N. apply literal_lp_memN_pMOVI. Qed.

Lemma DR1_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DR1N tn L)).
Proof. intros. rewrite DR1_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DR1_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DR1N tn L)) j.
Proof. intros. rewrite DR1_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DR1_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR1N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold DR1N.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 2) by lia.
  exact (A6_regN2N tn L j head H).
Qed.

Lemma DR1_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR1N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR1N.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 7) by lia.
  exact (A6_regN7N tn L j head H).
Qed.

Lemma DR1_regN9N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR1N tn L)) 9 =
    N.of_nat (nth 3 (nth j fixture_table []) 0).
Proof.
  intros. unfold DR1N.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 9) by lia.
  exact (A6_regN9N tn L j head H).
Qed.

Lemma DR1_regN10N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR1N tn L)) 10 = 2%N.
Proof.
  intros. unfold DR1N.
  rewrite (lp_execN_movi_regN_eq tn _ 10 2)
    by (rewrite (A6_lenN tn L j head H); lia).
  reflexivity.
Qed.

Lemma DR2_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 -> lp_pc (DR2N tn L) = 65.
Proof.
  intros. unfold DR2N. rewrite lp_execN_cmp_pc.
  rewrite (DR1_pcN tn L j head H H0). reflexivity.
Qed.

Lemma DR2_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DR2N tn L) = false.
Proof.
  intros. unfold DR2N. rewrite lp_execN_cmp_halted. exact (DR1_haltedN tn L j head H).
Qed.

Lemma DR2_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DR2N tn L)) = 16.
Proof.
  intros. unfold DR2N. rewrite lp_execN_reg_length. exact (DR1_lenN tn L j head H).
Qed.

Lemma DR2_memN : forall tn L, lp_mem (DR2N tn L) = lp_mem (A6N tn L).
Proof.
  intros. unfold DR2N. rewrite literal_lp_memN_pCMP, DR1_memN. reflexivity.
Qed.

Lemma DR2_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DR2N tn L)).
Proof. intros. rewrite DR2_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DR2_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DR2N tn L)) j.
Proof. intros. rewrite DR2_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DR2_kN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_k (DR2N tn L) =
    pack_k
      (N.eqb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 2%N)
      (N.ltb (N.of_nat (nth 3 (nth j fixture_table []) 0)) 2%N).
Proof.
  intros. unfold DR2N. rewrite lp_execN_cmp_k.
  rewrite (DR1_regN9N tn L j head H), (DR1_regN10N tn L j head H).
  reflexivity.
Qed.

Lemma DR2_k_lt4N :
  forall tn L j head, ActionInvN tn L j head -> lp_k (DR2N tn L) < 4.
Proof.
  intros. rewrite (DR2_kN tn L j head H). apply pack_k_lt4.
Qed.

Lemma DR3_pc_move1N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_pc (DR3N tn L) = 66.
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_pc.
  rewrite (DR2_pcN tn L j head H ltac:(lia)).
  rewrite (DR2_kN tn L j head H).
  rewrite H0. reflexivity.
Qed.

Lemma DR3_pc_move2N :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_pc (DR3N tn L) = 69.
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_pc.
  rewrite (DR2_pcN tn L j head H ltac:(lia)).
  rewrite (DR2_kN tn L j head H).
  rewrite H0. reflexivity.
Qed.

Lemma DR3_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DR3N tn L) = false.
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_halted. exact (DR2_haltedN tn L j head H).
Qed.

Lemma DR3_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DR3N tn L)) = 16.
Proof.
  intros. unfold DR3N. rewrite lp_execN_reg_length. exact (DR2_lenN tn L j head H).
Qed.

Lemma DR3_memN : forall tn L, lp_mem (DR3N tn L) = lp_mem (A6N tn L).
Proof.
  intros. unfold DR3N. rewrite literal_lp_memN_pJMP, DR2_memN. reflexivity.
Qed.

Lemma DR3_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DR3N tn L)).
Proof. intros. rewrite DR3_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DR3_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DR3N tn L)) j.
Proof. intros. rewrite DR3_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DR3_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR3N tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_regN.
  unfold DR2N. rewrite lp_execN_cmp_regN.
  exact (DR1_regN2N tn L j head H).
Qed.

Lemma DR3_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR3N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_regN.
  unfold DR2N. rewrite lp_execN_cmp_regN.
  exact (DR1_regN7N tn L j head H).
Qed.

Lemma DR3_regN13N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR3N tn L)) 13 = 1%N.
Proof.
  intros. unfold DR3N. rewrite lp_execN_jmp_regN.
  unfold DR2N. rewrite lp_execN_cmp_regN.
  unfold DR1N. rewrite (lp_execN_movi_regN_neq tn _ 10 2 13) by lia.
  exact (A6_regN13N tn L j head H).
Qed.

Lemma DM_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_pc (DMN tn L) = 70.
Proof.
  intros. unfold DMN. rewrite lp_execN_jmp_pc.
  rewrite (DR3_pc_move1N tn L j head H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (DR3N tn L))
    ltac:(unfold DR3N; rewrite lp_execN_jmp_k; apply (DR2_k_lt4N tn L j head H))).
  reflexivity.
Qed.

Lemma DM_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DMN tn L) = false.
Proof.
  intros. unfold DMN. rewrite lp_execN_jmp_halted. exact (DR3_haltedN tn L j head H).
Qed.

Lemma DM_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DMN tn L)) = 16.
Proof.
  intros. unfold DMN. rewrite lp_execN_reg_length. exact (DR3_lenN tn L j head H).
Qed.

Lemma DM_memN : forall tn L, lp_mem (DMN tn L) = lp_mem (A6N tn L).
Proof.
  intros. unfold DMN. rewrite literal_lp_memN_pJMP, DR3_memN. reflexivity.
Qed.

Lemma DM_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DMN tn L)).
Proof. intros. rewrite DM_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DM_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DMN tn L)) j.
Proof. intros. rewrite DM_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DM_regN2N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DMN tn L)) 2 = N.of_nat head.
Proof.
  intros. unfold DMN. rewrite lp_execN_jmp_regN.
  exact (DR3_regN2N tn L j head H).
Qed.

Lemma DM_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DMN tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DMN. rewrite lp_execN_jmp_regN.
  exact (DR3_regN7N tn L j head H).
Qed.

Lemma DR4_pcN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_pc (DR4N tn L) = 70.
Proof.
  intros. unfold DR4N. rewrite lp_execN_add_pc.
  rewrite (DR3_pc_move2N tn L j head H H0). reflexivity.
Qed.

Lemma DR4_haltedN :
  forall tn L j head, ActionInvN tn L j head -> lp_halted (DR4N tn L) = false.
Proof.
  intros. unfold DR4N. rewrite lp_execN_add_halted. exact (DR3_haltedN tn L j head H).
Qed.

Lemma DR4_lenN :
  forall tn L j head, ActionInvN tn L j head -> List.length (lp_reg (DR4N tn L)) = 16.
Proof.
  intros. unfold DR4N. rewrite lp_execN_reg_length. exact (DR3_lenN tn L j head H).
Qed.

Lemma DR4_memN : forall tn L, lp_mem (DR4N tn L) = lp_mem (A6N tn L).
Proof.
  intros. unfold DR4N. rewrite lp_execN_add_mem, DR3_memN. reflexivity.
Qed.

Lemma DR4_codeN :
  forall tn L j head, ActionInvN tn L j head -> CodeOKmN tn (lp_mem (DR4N tn L)).
Proof. intros. rewrite DR4_memN. exact (A6_codeN tn L j head H). Qed.

Lemma DR4_tableN :
  forall tn L j head, ActionInvN tn L j head -> TableRowInvN tn (lp_mem (DR4N tn L)) j.
Proof. intros. rewrite DR4_memN. exact (A6_tableN tn L j head H). Qed.

Lemma DR4_regN2N :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 ->
    lget_regN (lp_reg (DR4N tn L)) 2 = N.of_nat (head + 1).
Proof.
  intros tn L j head H Htn. unfold DR4N.
  rewrite (lp_execN_add_regN_eq tn (DR3N tn L) 2 2 13)
    by (rewrite (DR3_lenN tn L j head H); lia).
  rewrite (DR3_regN2N tn L j head H).
  rewrite (DR3_regN13N tn L j head H).
  replace (N.of_nat 1) with 1%N by reflexivity.
  assert (Hs : head + 1 < 2 ^ 32)
    by (pose proof (AIN_head tn L j head H); lia).
  rewrite (mod32N_succ_one head Hs).
  reflexivity.
Qed.

Lemma DR4_regN7N :
  forall tn L j head, ActionInvN tn L j head ->
    lget_regN (lp_reg (DR4N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold DR4N.
  rewrite (lp_execN_add_regN_neq tn _ 2 2 13 7) by lia.
  exact (DR3_regN7N tn L j head H).
Qed.

Lemma DM_regN15_genN :
  forall tn L, lget_regN (lp_reg (DMN tn L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DMN, DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 15) by lia.
  apply A6_regN15_genN.
Qed.

Lemma DM_regN0_genN :
  forall tn L, lget_regN (lp_reg (DMN tn L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DMN, DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 0) by lia.
  apply A6_regN0_genN.
Qed.

Lemma DR4_regN15_genN :
  forall tn L, lget_regN (lp_reg (DR4N tn L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold DR4N.
  rewrite (lp_execN_add_regN_neq tn _ 2 2 13 15) by lia.
  unfold DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 15) by lia.
  apply A6_regN15_genN.
Qed.

Lemma DR4_regN0_genN :
  forall tn L, lget_regN (lp_reg (DR4N tn L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold DR4N.
  rewrite (lp_execN_add_regN_neq tn _ 2 2 13 0) by lia.
  unfold DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 0) by lia.
  apply A6_regN0_genN.
Qed.

Lemma DR1_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_stepN tn (A6N tn L) = DR1N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DR1N.
  rewrite (A6_pc_move_ne0N tn L j head H Hmove).
  rewrite (A6_codeN tn L j head H 63 ltac:(lia)). reflexivity.
Qed.

Lemma DR2_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_stepN tn (DR1N tn L) = DR2N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DR2N.
  rewrite (DR1_pcN tn L j head H Hmove).
  rewrite (DR1_codeN tn L j head H 64 ltac:(lia)). reflexivity.
Qed.

Lemma DR3_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 <> 0 ->
    lp_stepN tn (DR2N tn L) = DR3N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DR3N.
  rewrite (DR2_pcN tn L j head H Hmove).
  rewrite (DR2_codeN tn L j head H 65 ltac:(lia)). reflexivity.
Qed.

Lemma DM_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_stepN tn (DR3N tn L) = DMN tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DMN.
  rewrite (DR3_pc_move1N tn L j head H Hmove).
  rewrite (DR3_codeN tn L j head H 66 ltac:(lia)). reflexivity.
Qed.

Lemma DR4_stepN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_stepN tn (DR3N tn L) = DR4N tn L.
Proof.
  intros tn L j head H Hmove. unfold lp_stepN, DR4N.
  rewrite (DR3_pc_move2N tn L j head H Hmove).
  rewrite (DR3_codeN tn L j head H 69 ltac:(lia)). reflexivity.
Qed.

Lemma action_move1_runN :
  forall tn L j head, ActionInvN tn L j head ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_runN tn 4 (A6N tn L) = DMN tn L /\
    lp_pc (DMN tn L) = 70 /\
    lp_halted (DMN tn L) = false /\
    lget_regN (lp_reg (DMN tn L)) 2 = N.of_nat head /\
    lget_regN (lp_reg (DMN tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  assert (Hrun : lp_runN tn 4 (A6N tn L) = DMN tn L).
  { rewrite (lp_run_succN tn 3 (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DR1_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 2 (DR1N tn L) (DR1_haltedN tn L j head H)).
    rewrite (DR2_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 1 (DR2N tn L) (DR2_haltedN tn L j head H)).
    rewrite (DR3_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 0 (DR3N tn L) (DR3_haltedN tn L j head H)).
    apply (DM_stepN tn L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DM_pcN tn L j head H Hmove)|].
  split; [apply (DM_haltedN tn L j head H)|].
  split; [apply (DM_regN2N tn L j head H)|].
  apply (DM_regN7N tn L j head H).
Qed.

Lemma action_move2_runN :
  forall tn L j head, ActionInvN tn L j head -> tn < 2 ^ 32 ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_runN tn 4 (A6N tn L) = DR4N tn L /\
    lp_pc (DR4N tn L) = 70 /\
    lp_halted (DR4N tn L) = false /\
    lget_regN (lp_reg (DR4N tn L)) 2 = N.of_nat (head + 1) /\
    lget_regN (lp_reg (DR4N tn L)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros tn L j head H Htn Hmove.
  assert (Hne : nth 3 (nth j fixture_table []) 0 <> 0) by lia.
  assert (Hrun : lp_runN tn 4 (A6N tn L) = DR4N tn L).
  { rewrite (lp_run_succN tn 3 (A6N tn L) (A6_haltedN tn L j head H)).
    rewrite (DR1_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 2 (DR1N tn L) (DR1_haltedN tn L j head H)).
    rewrite (DR2_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 1 (DR2N tn L) (DR2_haltedN tn L j head H)).
    rewrite (DR3_stepN tn L j head H Hne).
    rewrite (lp_run_succN tn 0 (DR3N tn L) (DR3_haltedN tn L j head H)).
    apply (DR4_stepN tn L j head H Hmove). }
  split; [exact Hrun|].
  split; [apply (DR4_pcN tn L j head H Hmove)|].
  split; [apply (DR4_haltedN tn L j head H)|].
  split; [apply (DR4_regN2N tn L j head H Htn)|].
  apply (DR4_regN7N tn L j head H).
Qed.

Print Assumptions action_move1_runN.
Print Assumptions action_move2_runN.

(** ** Writeback invariant and stages W1-W3 *)

Record WriteInvN (tn : nat) (X : LPState) (j nh : nat) : Prop := {
  win_pc : lp_pc X = 70;
  win_halted : lp_halted X = false;
  win_len : List.length (lp_reg X) = 16;
  win_wf : MemP_wfN tn (lp_mem X);
  win_code : CodeOKmN tn (lp_mem X);
  win_table : TableRowInvN tn (lp_mem X) j;
  win_reg2 : lget_regN (lp_reg X) 2 = N.of_nat nh;
  win_reg7 : lget_regN (lp_reg X) 7 = N.of_nat (j * 8 + 104);
  win_reg15 : lget_regN (lp_reg X) 15 = N.of_nat 32;
  win_reg0 : lget_regN (lp_reg X) 0 = 0%N;
  win_j : j < 184
}.

Definition W1N (tn : nat) (X : LPState) : LPState := lp_execN tn X (pST 2 0 101).
Definition W2N (tn : nat) (X : LPState) : LPState := lp_execN tn (W1N tn X) (pLD 9 7 4).
Definition W3N (tn : nat) (X : LPState) : LPState := lp_execN tn (W2N tn X) (pST 9 0 100).
Definition W4N (tn : nat) (X : LPState) : LPState := lp_execN tn (W3N tn X) (pLD 9 7 5).
Definition W5N (tn : nat) (X : LPState) : LPState := lp_execN tn (W4N tn X) (pCMP 9 0).
Definition W6N (tn : nat) (X : LPState) : LPState := lp_execN tn (W5N tn X) (pJMP pEQ 78).

Lemma W1_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W1N tn X) = 71.
Proof. intros. unfold W1N. rewrite lp_execN_st_pc, (win_pc tn X j nh H). reflexivity. Qed.

Lemma W1_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W1N tn X) = false.
Proof. intros. unfold W1N. rewrite lp_execN_st_halted. exact (win_halted tn X j nh H). Qed.

Lemma W1_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W1N tn X)) = 16.
Proof. intros. unfold W1N. rewrite lp_execN_reg_length. exact (win_len tn X j nh H). Qed.

Lemma W1_wfN : forall tn X j nh, WriteInvN tn X j nh -> MemP_wfN tn (lp_mem (W1N tn X)).
Proof. intros. unfold W1N. apply lp_execN_mem_wf. exact (win_wf tn X j nh H). Qed.

Lemma W1_memN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_mem (W1N tn X) =
    mem_setN tn (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10).
Proof.
  intros. unfold W1N. rewrite lp_execN_st_mem.
  assert (Hzero : lget_reg (lp_reg X) 0 = 0)
    by (unfold lget_reg; rewrite (win_reg0 tn X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 101) with 101 by lia.
  rewrite (win_reg2 tn X j nh H). reflexivity.
Qed.

Lemma W1_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W1N tn X)).
Proof.
  intros. rewrite (W1_memN tn X j nh H).
  apply CodeOKmN_mem_setN_data;
    [lia|ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    |exact (win_wf tn X j nh H)|exact (win_code tn X j nh H)].
Qed.

Lemma W1_tableN : forall tn X j nh, WriteInvN tn X j nh -> TableRowInvN tn (lp_mem (W1N tn X)) j.
Proof.
  intros. rewrite (W1_memN tn X j nh H).
  apply TableRowInvN_mem_setN_low;
    [ltac:(unfold fixture_table_base; lia)|exact (win_j tn X j nh H)
    |exact (win_wf tn X j nh H)|exact (win_table tn X j nh H)].
Qed.

Lemma W1_reg2N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W1N tn X)) 2 = N.of_nat nh.
Proof. intros. unfold W1N. rewrite lp_execN_st_regN. exact (win_reg2 tn X j nh H). Qed.

Lemma W1_reg7N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W1N tn X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W1N. rewrite lp_execN_st_regN. exact (win_reg7 tn X j nh H). Qed.

Lemma W1_reg0N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W1N tn X)) 0 = 0%N.
Proof. intros. unfold W1N. rewrite lp_execN_st_regN. exact (win_reg0 tn X j nh H). Qed.

Lemma W1_reg15N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W1N tn X)) 15 = N.of_nat 32.
Proof. intros. unfold W1N. rewrite lp_execN_st_regN. exact (win_reg15 tn X j nh H). Qed.

Lemma W2_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W2N tn X) = 72.
Proof. intros. unfold W2N. rewrite lp_execN_ld_pc, (W1_pcN tn X j nh H). reflexivity. Qed.

Lemma W2_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W2N tn X) = false.
Proof. intros. unfold W2N. rewrite lp_execN_ld_halted. exact (W1_haltedN tn X j nh H). Qed.

Lemma W2_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W2N tn X)) = 16.
Proof. intros. unfold W2N. rewrite lp_execN_reg_length. exact (W1_lenN tn X j nh H). Qed.

Lemma W2_memN : forall tn X, lp_mem (W2N tn X) = lp_mem (W1N tn X).
Proof. intros. unfold W2N. apply literal_lp_memN_pLD. Qed.

Lemma W2_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W2N tn X)).
Proof. intros. rewrite W2_memN. exact (W1_codeN tn X j nh H). Qed.

Lemma W2_tableN : forall tn X j nh, WriteInvN tn X j nh -> TableRowInvN tn (lp_mem (W2N tn X)) j.
Proof. intros. rewrite W2_memN. exact (W1_tableN tn X j nh H). Qed.

Lemma W2_reg0N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W2N tn X)) 0 = 0%N.
Proof.
  intros. unfold W2N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 0) by lia.
  exact (W1_reg0N tn X j nh H).
Qed.

Lemma W2_reg7N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W2N tn X)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold W2N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 7) by lia.
  exact (W1_reg7N tn X j nh H).
Qed.

Lemma W2_regN9N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (W2N tn X)) 9 =
    N.of_nat (nth 4 (nth j fixture_table []) 0).
Proof.
  intros tn X j nh H. unfold W2N.
  rewrite (lp_execN_ld_regN_eq tn (W1N tn X) 9 7 4)
    by (rewrite (W1_lenN tn X j nh H); lia).
  change (word_payload
    (mem_getN tn (lp_mem (W1N tn X)) (lget_reg (lp_reg (W1N tn X)) 7 + 4)) =
    N.of_nat (nth 4 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (W1N tn X) j (W1_reg7N tn X j nh H)).
  replace (j * 8 + 104 + 4)
    with (fixture_table_base + 8 * j + 4) by (unfold fixture_table_base; lia).
  exact (W1_tableN tn X j nh H 4 ltac:(lia)).
Qed.

Lemma W3_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W3N tn X) = 73.
Proof. intros. unfold W3N. rewrite lp_execN_st_pc, (W2_pcN tn X j nh H). reflexivity. Qed.

Lemma W3_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W3N tn X) = false.
Proof. intros. unfold W3N. rewrite lp_execN_st_halted. exact (W2_haltedN tn X j nh H). Qed.

Lemma W3_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W3N tn X)) = 16.
Proof. intros. unfold W3N. rewrite lp_execN_reg_length. exact (W2_lenN tn X j nh H). Qed.

Lemma W3_wfN : forall tn X j nh, WriteInvN tn X j nh -> MemP_wfN tn (lp_mem (W3N tn X)).
Proof.
  intros. unfold W3N. apply lp_execN_mem_wf. rewrite W2_memN.
  exact (W1_wfN tn X j nh H).
Qed.

Lemma W3_memN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_mem (W3N tn X) =
    mem_setN tn (lp_mem (W1N tn X)) 100
      (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
Proof.
  intros. unfold W3N. rewrite lp_execN_st_mem, W2_memN.
  change (mem_setN tn (lp_mem (W1N tn X))
    (lget_reg (lp_reg (W2N tn X)) 0 + 100)
    (nan_mkwordN (lget_regN (lp_reg (W2N tn X)) 9) 10) =
    mem_setN tn (lp_mem (W1N tn X)) 100
      (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10)).
  rewrite (W2_regN9N tn X j nh H).
  assert (Hzero : lget_reg (lp_reg (W2N tn X)) 0 = 0)
    by (unfold lget_reg; rewrite (W2_reg0N tn X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 100) with 100 by lia. reflexivity.
Qed.

Lemma W3_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W3N tn X)).
Proof.
  intros. rewrite (W3_memN tn X j nh H).
  apply CodeOKmN_mem_setN_data;
    [lia|ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    |exact (W1_wfN tn X j nh H)|exact (W1_codeN tn X j nh H)].
Qed.

Lemma W3_tableN : forall tn X j nh, WriteInvN tn X j nh -> TableRowInvN tn (lp_mem (W3N tn X)) j.
Proof.
  intros. rewrite (W3_memN tn X j nh H).
  apply TableRowInvN_mem_setN_low;
    [ltac:(unfold fixture_table_base; lia)|exact (win_j tn X j nh H)
    |exact (W1_wfN tn X j nh H)|exact (W1_tableN tn X j nh H)].
Qed.

Lemma W3_reg0N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W3N tn X)) 0 = 0%N.
Proof. intros. unfold W3N. rewrite lp_execN_st_regN. exact (W2_reg0N tn X j nh H). Qed.

Lemma W3_reg7N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W3N tn X)) 7 = N.of_nat (j * 8 + 104).
Proof. intros. unfold W3N. rewrite lp_execN_st_regN. exact (W2_reg7N tn X j nh H). Qed.

Lemma W3_len'N : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W3N tn X)) = 16.
Proof. intros. exact (W3_lenN tn X j nh H). Qed.

Print Assumptions W3_tableN.

(** ** Writeback stages W4-W6 *)

Lemma W4_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W4N tn X) = 74.
Proof. intros. unfold W4N. rewrite lp_execN_ld_pc, (W3_pcN tn X j nh H). reflexivity. Qed.

Lemma W4_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W4N tn X) = false.
Proof. intros. unfold W4N. rewrite lp_execN_ld_halted. exact (W3_haltedN tn X j nh H). Qed.

Lemma W4_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W4N tn X)) = 16.
Proof. intros. unfold W4N. rewrite lp_execN_reg_length. exact (W3_lenN tn X j nh H). Qed.

Lemma W4_memN : forall tn X, lp_mem (W4N tn X) = lp_mem (W3N tn X).
Proof. intros. unfold W4N. apply literal_lp_memN_pLD. Qed.

Lemma W4_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W4N tn X)).
Proof. intros. rewrite W4_memN. exact (W3_codeN tn X j nh H). Qed.

Lemma W4_reg0N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W4N tn X)) 0 = 0%N.
Proof.
  intros. unfold W4N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 0) by lia.
  exact (W3_reg0N tn X j nh H).
Qed.

Lemma W4_reg7N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W4N tn X)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. unfold W4N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 7) by lia.
  exact (W3_reg7N tn X j nh H).
Qed.

Lemma W4_regN9N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (W4N tn X)) 9 =
    N.of_nat (nth 5 (nth j fixture_table []) 0).
Proof.
  intros tn X j nh H. unfold W4N.
  rewrite (lp_execN_ld_regN_eq tn (W3N tn X) 9 7 5)
    by (rewrite (W3_lenN tn X j nh H); lia).
  change (word_payload
    (mem_getN tn (lp_mem (W3N tn X)) (lget_reg (lp_reg (W3N tn X)) 7 + 5)) =
    N.of_nat (nth 5 (nth j fixture_table []) 0)).
  rewrite (reg7_of_N (W3N tn X) j (W3_reg7N tn X j nh H)).
  replace (j * 8 + 104 + 5)
    with (fixture_table_base + 8 * j + 5) by (unfold fixture_table_base; lia).
  exact (W3_tableN tn X j nh H 5 ltac:(lia)).
Qed.

Lemma W5_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W5N tn X) = 75.
Proof. intros. unfold W5N. rewrite lp_execN_cmp_pc, (W4_pcN tn X j nh H). reflexivity. Qed.

Lemma W5_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W5N tn X) = false.
Proof. intros. unfold W5N. rewrite lp_execN_cmp_halted. exact (W4_haltedN tn X j nh H). Qed.

Lemma W5_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W5N tn X)) = 16.
Proof. intros. unfold W5N. rewrite lp_execN_reg_length. exact (W4_lenN tn X j nh H). Qed.

Lemma W5_memN : forall tn X, lp_mem (W5N tn X) = lp_mem (W3N tn X).
Proof. intros. unfold W5N. rewrite literal_lp_memN_pCMP, W4_memN. reflexivity. Qed.

Lemma W5_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W5N tn X)).
Proof. intros. rewrite W5_memN. exact (W3_codeN tn X j nh H). Qed.

Lemma W5_kN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_k (W5N tn X) =
    pack_k
      (N.eqb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N)
      (N.ltb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N).
Proof.
  intros. unfold W5N. rewrite lp_execN_cmp_k.
  rewrite (W4_regN9N tn X j nh H).
  rewrite (W4_reg0N tn X j nh H).
  reflexivity.
Qed.

Lemma W6_pc_halt0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 -> lp_pc (W6N tn X) = 78.
Proof.
  intros. unfold W6N.
  rewrite lp_execN_jmp_pc, (W5_pcN tn X j nh H), (W5_kN tn X j nh H).
  rewrite H0. rewrite N_eqb_self. cbn. reflexivity.
Qed.

Lemma W6_pc_halt1N :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (W6N tn X) = 76.
Proof.
  intros. unfold W6N.
  rewrite lp_execN_jmp_pc, (W5_pcN tn X j nh H), (W5_kN tn X j nh H).
  assert (Heqb : N.eqb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E. repeat rewrite Nat2N.id in E. cbn in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (nth 5 (nth j fixture_table []) 0)) 0%N);
    reflexivity.
Qed.

Lemma W6_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W6N tn X) = false.
Proof. intros. unfold W6N. rewrite lp_execN_jmp_halted. exact (W5_haltedN tn X j nh H). Qed.

Lemma W6_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W6N tn X)) = 16.
Proof. intros. unfold W6N. rewrite lp_execN_reg_length. exact (W5_lenN tn X j nh H). Qed.

Lemma W6_memN : forall tn X, lp_mem (W6N tn X) = lp_mem (W3N tn X).
Proof. intros. unfold W6N. rewrite literal_lp_memN_pJMP, W5_memN. reflexivity. Qed.

Lemma W6_codeN : forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W6N tn X)).
Proof. intros. rewrite W6_memN. exact (W3_codeN tn X j nh H). Qed.

Lemma W6_reg0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (W6N tn X)) 0 = 0%N.
Proof.
  intros. unfold W6N, W5N, W4N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN,
    (lp_execN_ld_regN_neq tn _ 9 7 5 0) by lia.
  exact (W3_reg0N tn X j nh H).
Qed.

Lemma W6_reg15N : forall tn X j nh, WriteInvN tn X j nh ->
  lget_regN (lp_reg (W6N tn X)) 15 = N.of_nat 32.
Proof.
  intros. unfold W6N, W5N, W4N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN,
    (lp_execN_ld_regN_neq tn _ 9 7 5 15) by lia.
  unfold W3N. rewrite lp_execN_st_regN.
  unfold W2N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 15) by lia.
  unfold W1N. rewrite lp_execN_st_regN.
  exact (win_reg15 tn X j nh H).
Qed.

Lemma W4_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn (W3N tn X) = W4N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W4N.
  rewrite (W3_pcN tn X j nh H), (W3_codeN tn X j nh H 73 ltac:(lia)).
  reflexivity.
Qed.

Lemma W5_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn (W4N tn X) = W5N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W5N.
  rewrite (W4_pcN tn X j nh H), (W4_codeN tn X j nh H 74 ltac:(lia)).
  reflexivity.
Qed.

Lemma W6_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn (W5N tn X) = W6N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W6N.
  rewrite (W5_pcN tn X j nh H), (W5_codeN tn X j nh H 75 ltac:(lia)).
  reflexivity.
Qed.

Lemma W1_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn X = W1N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W1N.
  rewrite (win_pc tn X j nh H), (win_code tn X j nh H 70 ltac:(lia)).
  reflexivity.
Qed.

Lemma W2_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn (W1N tn X) = W2N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W2N.
  rewrite (W1_pcN tn X j nh H), (W1_codeN tn X j nh H 71 ltac:(lia)).
  reflexivity.
Qed.

Lemma W3_stepN : forall tn X j nh, WriteInvN tn X j nh -> lp_stepN tn (W2N tn X) = W3N tn X.
Proof.
  intros tn X j nh H. unfold lp_stepN, W3N.
  rewrite (W2_pcN tn X j nh H), (W2_codeN tn X j nh H 72 ltac:(lia)).
  reflexivity.
Qed.

Lemma writeback_common_runN :
  forall tn X j nh, WriteInvN tn X j nh -> lp_runN tn 6 X = W6N tn X.
Proof.
  intros tn X j nh H.
  rewrite (lp_run_succN tn 5 X (win_halted tn X j nh H)).
  rewrite (W1_stepN tn X j nh H).
  rewrite (lp_run_succN tn 4 (W1N tn X) (W1_haltedN tn X j nh H)).
  rewrite (W2_stepN tn X j nh H).
  rewrite (lp_run_succN tn 3 (W2N tn X) (W2_haltedN tn X j nh H)).
  rewrite (W3_stepN tn X j nh H).
  rewrite (lp_run_succN tn 2 (W3N tn X) (W3_haltedN tn X j nh H)).
  rewrite (W4_stepN tn X j nh H).
  rewrite (lp_run_succN tn 1 (W4N tn X) (W4_haltedN tn X j nh H)).
  rewrite (W5_stepN tn X j nh H).
  rewrite (lp_run_succN tn 0 (W5N tn X) (W5_haltedN tn X j nh H)).
  rewrite (W6_stepN tn X j nh H).
  reflexivity.
Qed.

(** ** Writeback halt stages W7 and WH1-WH3 *)

Definition W7N (tn : nat) (X : LPState) : LPState := lp_execN tn (W6N tn X) pRET.

Lemma W7_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (W7N tn X) = 32.
Proof.
  intros. unfold W7N. rewrite lp_execN_ret_pc.
  apply (reg15_of_N (W6N tn X) 32 (W6_reg15N tn X j nh H)).
Qed.

Lemma W7_haltedN : forall tn X j nh, WriteInvN tn X j nh -> lp_halted (W7N tn X) = false.
Proof. intros. unfold W7N. rewrite lp_execN_ret_halted. exact (W6_haltedN tn X j nh H). Qed.

Lemma W7_lenN : forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (W7N tn X)) = 16.
Proof. intros. unfold W7N. rewrite lp_execN_reg_length. exact (W6_lenN tn X j nh H). Qed.

Lemma W7_memN : forall tn X, lp_mem (W7N tn X) = lp_mem (W3N tn X).
Proof. intros. unfold W7N. rewrite lp_execN_ret_mem, W6_memN. reflexivity. Qed.

Lemma W7_stepN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 -> lp_stepN tn (W6N tn X) = W7N tn X.
Proof.
  intros tn X j nh H Hhalt. unfold lp_stepN, W7N.
  rewrite (W6_pc_halt0N tn X j nh H Hhalt).
  rewrite (W6_codeN tn X j nh H 78 ltac:(lia)). reflexivity.
Qed.

Lemma writeback_halt0_runN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 7 X = W7N tn X.
Proof.
  intros tn X j nh H Hhalt.
  change (lp_runN tn (6 + 1) X = W7N tn X).
  rewrite (lp_run_addN tn 6 1 X).
  2: { rewrite (writeback_common_runN tn X j nh H). exact (W6_haltedN tn X j nh H). }
  rewrite (writeback_common_runN tn X j nh H).
  rewrite (lp_run_succN tn 0 (W6N tn X) (W6_haltedN tn X j nh H)).
  apply (W7_stepN tn X j nh H Hhalt).
Qed.

Definition WH1N (tn : nat) (X : LPState) : LPState := lp_execN tn (W6N tn X) (pMOVI 9 1).
Definition WH2N (tn : nat) (X : LPState) : LPState := lp_execN tn (WH1N tn X) (pST 9 0 102).
Definition WH3N (tn : nat) (X : LPState) : LPState := lp_execN tn (WH2N tn X) pRET.

Lemma WH1_pcN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (WH1N tn X) = 77.
Proof.
  intros. unfold WH1N. rewrite lp_execN_movi_pc.
  rewrite (W6_pc_halt1N tn X j nh H H0). reflexivity.
Qed.

Lemma WH1_haltedN :
  forall tn X j nh, WriteInvN tn X j nh -> lp_halted (WH1N tn X) = false.
Proof.
  intros. unfold WH1N. rewrite lp_execN_movi_halted. exact (W6_haltedN tn X j nh H).
Qed.

Lemma WH1_lenN :
  forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (WH1N tn X)) = 16.
Proof. intros. unfold WH1N. rewrite lp_execN_reg_length. exact (W6_lenN tn X j nh H). Qed.

Lemma WH1_memN : forall tn X, lp_mem (WH1N tn X) = lp_mem (W3N tn X).
Proof. intros. unfold WH1N. rewrite literal_lp_memN_pMOVI, W6_memN. reflexivity. Qed.

Lemma WH1_codeN :
  forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (WH1N tn X)).
Proof. intros. rewrite WH1_memN. exact (W3_codeN tn X j nh H). Qed.

Lemma WH1_reg0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH1N tn X)) 0 = 0%N.
Proof.
  intros. unfold WH1N. rewrite (lp_execN_movi_regN_neq tn _ 9 1 0) by lia.
  exact (W6_reg0N tn X j nh H).
Qed.

Lemma WH1_reg15N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH1N tn X)) 15 = N.of_nat 32.
Proof.
  intros. unfold WH1N. rewrite (lp_execN_movi_regN_neq tn _ 9 1 15) by lia.
  exact (W6_reg15N tn X j nh H).
Qed.

Lemma WH1_regN9N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH1N tn X)) 9 = 1%N.
Proof.
  intros. unfold WH1N.
  rewrite (lp_execN_movi_regN_eq tn _ 9 1)
    by (rewrite (W6_lenN tn X j nh H); lia).
  reflexivity.
Qed.

Lemma WH2_pcN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_pc (WH2N tn X) = 78.
Proof.
  intros. unfold WH2N. rewrite lp_execN_st_pc.
  rewrite (WH1_pcN tn X j nh H H0). reflexivity.
Qed.

Lemma WH2_haltedN :
  forall tn X j nh, WriteInvN tn X j nh -> lp_halted (WH2N tn X) = false.
Proof.
  intros. unfold WH2N. rewrite lp_execN_st_halted. exact (WH1_haltedN tn X j nh H).
Qed.

Lemma WH2_lenN :
  forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (WH2N tn X)) = 16.
Proof. intros. unfold WH2N. rewrite lp_execN_reg_length. exact (WH1_lenN tn X j nh H). Qed.

Lemma WH2_wfN :
  forall tn X j nh, WriteInvN tn X j nh -> MemP_wfN tn (lp_mem (WH2N tn X)).
Proof.
  intros. unfold WH2N. apply lp_execN_mem_wf.
  rewrite WH1_memN. exact (W3_wfN tn X j nh H).
Qed.

Lemma WH2_memN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_mem (WH2N tn X) =
    mem_setN tn (lp_mem (W3N tn X)) 102 (nan_mkwordN 1%N 10).
Proof.
  intros. unfold WH2N. rewrite lp_execN_st_mem, WH1_memN.
  change (mem_setN tn (lp_mem (W3N tn X))
    (lget_reg (lp_reg (WH1N tn X)) 0 + 102)
    (nan_mkwordN (lget_regN (lp_reg (WH1N tn X)) 9) 10) =
    mem_setN tn (lp_mem (W3N tn X)) 102 (nan_mkwordN 1%N 10)).
  rewrite (WH1_regN9N tn X j nh H).
  assert (Hzero : lget_reg (lp_reg (WH1N tn X)) 0 = 0)
    by (unfold lget_reg; rewrite (WH1_reg0N tn X j nh H); reflexivity).
  rewrite Hzero. replace (0 + 102) with 102 by lia. reflexivity.
Qed.

Lemma WH2_codeN :
  forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (WH2N tn X)).
Proof.
  intros. rewrite (WH2_memN tn X j nh H).
  apply CodeOKmN_mem_setN_data;
    [lia|ltac:(unfold image_len_of, str_lo_of, tape_hi_of, tape_lo; lia)
    |exact (W3_wfN tn X j nh H)|exact (W3_codeN tn X j nh H)].
Qed.

Lemma WH2_reg15N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH2N tn X)) 15 = N.of_nat 32.
Proof. intros. unfold WH2N. rewrite lp_execN_st_regN. exact (WH1_reg15N tn X j nh H). Qed.

Lemma WH3_pcN : forall tn X j nh, WriteInvN tn X j nh -> lp_pc (WH3N tn X) = 32.
Proof.
  intros. unfold WH3N. rewrite lp_execN_ret_pc.
  apply (reg15_of_N (WH2N tn X) 32 (WH2_reg15N tn X j nh H)).
Qed.

Lemma WH3_haltedN :
  forall tn X j nh, WriteInvN tn X j nh -> lp_halted (WH3N tn X) = false.
Proof.
  intros. unfold WH3N. rewrite lp_execN_ret_halted. exact (WH2_haltedN tn X j nh H).
Qed.

Lemma WH3_lenN :
  forall tn X j nh, WriteInvN tn X j nh -> List.length (lp_reg (WH3N tn X)) = 16.
Proof. intros. unfold WH3N. rewrite lp_execN_reg_length. exact (WH2_lenN tn X j nh H). Qed.

Lemma WH3_memN : forall tn X, lp_mem (WH3N tn X) = lp_mem (WH2N tn X).
Proof. intros. unfold WH3N. apply lp_execN_ret_mem. Qed.

Lemma WH1_stepN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_stepN tn (W6N tn X) = WH1N tn X.
Proof.
  intros tn X j nh H Hhalt. unfold lp_stepN, WH1N.
  rewrite (W6_pc_halt1N tn X j nh H Hhalt).
  rewrite (W6_codeN tn X j nh H 76 ltac:(lia)). reflexivity.
Qed.

Lemma WH2_stepN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_stepN tn (WH1N tn X) = WH2N tn X.
Proof.
  intros tn X j nh H Hhalt. unfold lp_stepN, WH2N.
  rewrite (WH1_pcN tn X j nh H Hhalt).
  rewrite (WH1_codeN tn X j nh H 77 ltac:(lia)). reflexivity.
Qed.

Lemma WH3_stepN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 -> lp_stepN tn (WH2N tn X) = WH3N tn X.
Proof.
  intros tn X j nh H Hhalt. unfold lp_stepN, WH3N.
  rewrite (WH2_pcN tn X j nh H Hhalt).
  rewrite (WH2_codeN tn X j nh H 78 ltac:(lia)). reflexivity.
Qed.

Lemma writeback_halt1_threeN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_runN tn 3 (W6N tn X) = WH3N tn X.
Proof.
  intros tn X j nh H Hhalt.
  rewrite (lp_run_succN tn 2 (W6N tn X) (W6_haltedN tn X j nh H)).
  rewrite (WH1_stepN tn X j nh H Hhalt).
  rewrite (lp_run_succN tn 1 (WH1N tn X) (WH1_haltedN tn X j nh H)).
  rewrite (WH2_stepN tn X j nh H Hhalt).
  rewrite (lp_run_succN tn 0 (WH2N tn X) (WH2_haltedN tn X j nh H)).
  apply (WH3_stepN tn X j nh H Hhalt).
Qed.

Lemma writeback_halt1_runN :
  forall tn X j nh, WriteInvN tn X j nh ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_runN tn 9 X = WH3N tn X.
Proof.
  intros tn X j nh H Hhalt.
  change (lp_runN tn (6 + 3) X = WH3N tn X).
  rewrite (lp_run_addN tn 6 3 X).
  2: { rewrite (writeback_common_runN tn X j nh H). exact (W6_haltedN tn X j nh H). }
  rewrite (writeback_common_runN tn X j nh H).
  apply (writeback_halt1_threeN tn X j nh H Hhalt).
Qed.

Print Assumptions writeback_halt0_runN.
Print Assumptions writeback_halt1_runN.

(** ** Generic register projections for the scan-step post-state *)

Lemma A6_regN11_genN :
  forall tn L, lget_regN (lp_reg (A6N tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros tn L. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 11) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 11) by lia.
  unfold A2N. rewrite lp_execN_st_regN.
  unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 11) by lia.
  reflexivity.
Qed.

Lemma A6_regN13_genN :
  forall tn L, lget_regN (lp_reg (A6N tn L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros tn L. unfold A6N, A5N, A4N, A3N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 0 13) by lia.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 3 13) by lia.
  unfold A2N. rewrite lp_execN_st_regN.
  unfold A1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 2 13) by lia.
  reflexivity.
Qed.

Lemma DL2_regN11_genN :
  forall tn L, lget_regN (lp_reg (DL2N tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DL2N, DL1N.
  rewrite lp_execN_jmp_regN.
  rewrite (lp_execN_sub_regN_neq tn _ 2 2 13 11) by lia.
  apply A6_regN11_genN.
Qed.

Lemma DL2_regN13_genN :
  forall tn L, lget_regN (lp_reg (DL2N tn L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DL2N, DL1N.
  rewrite lp_execN_jmp_regN.
  rewrite (lp_execN_sub_regN_neq tn _ 2 2 13 13) by lia.
  apply A6_regN13_genN.
Qed.

Lemma DM_regN11_genN :
  forall tn L, lget_regN (lp_reg (DMN tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DMN, DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 11) by lia.
  apply A6_regN11_genN.
Qed.

Lemma DM_regN13_genN :
  forall tn L, lget_regN (lp_reg (DMN tn L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DMN, DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 13) by lia.
  apply A6_regN13_genN.
Qed.

Lemma DR4_regN11_genN :
  forall tn L, lget_regN (lp_reg (DR4N tn L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold DR4N.
  rewrite (lp_execN_add_regN_neq tn _ 2 2 13 11) by lia.
  unfold DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 11) by lia.
  apply A6_regN11_genN.
Qed.

Lemma DR4_regN13_genN :
  forall tn L, lget_regN (lp_reg (DR4N tn L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold DR4N.
  rewrite (lp_execN_add_regN_neq tn _ 2 2 13 13) by lia.
  unfold DR3N, DR2N, DR1N.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 10 2 13) by lia.
  apply A6_regN13_genN.
Qed.

Lemma W7_regN11N :
  forall tn X, lget_regN (lp_reg (W7N tn X)) 11 = lget_regN (lp_reg X) 11.
Proof.
  intros. unfold W7N, W6N, W5N, W4N, W3N, W2N, W1N.
  rewrite lp_execN_ret_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 11) by lia.
  rewrite lp_execN_st_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 11) by lia.
  rewrite lp_execN_st_regN.
  reflexivity.
Qed.

Lemma W7_regN13N :
  forall tn X, lget_regN (lp_reg (W7N tn X)) 13 = lget_regN (lp_reg X) 13.
Proof.
  intros. unfold W7N, W6N, W5N, W4N, W3N, W2N, W1N.
  rewrite lp_execN_ret_regN, lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 13) by lia.
  rewrite lp_execN_st_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 13) by lia.
  rewrite lp_execN_st_regN.
  reflexivity.
Qed.

Lemma WH3_regN11N :
  forall tn X, lget_regN (lp_reg (WH3N tn X)) 11 = lget_regN (lp_reg X) 11.
Proof.
  intros. unfold WH3N, WH2N, WH1N, W6N, W5N, W4N, W3N, W2N, W1N.
  rewrite lp_execN_ret_regN, lp_execN_st_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 9 1 11) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 11) by lia.
  rewrite lp_execN_st_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 11) by lia.
  rewrite lp_execN_st_regN.
  reflexivity.
Qed.

Lemma WH3_regN13N :
  forall tn X, lget_regN (lp_reg (WH3N tn X)) 13 = lget_regN (lp_reg X) 13.
Proof.
  intros. unfold WH3N, WH2N, WH1N, W6N, W5N, W4N, W3N, W2N, W1N.
  rewrite lp_execN_ret_regN, lp_execN_st_regN.
  rewrite (lp_execN_movi_regN_neq tn _ 9 1 13) by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 5 13) by lia.
  rewrite lp_execN_st_regN.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 4 13) by lia.
  rewrite lp_execN_st_regN.
  reflexivity.
Qed.

Lemma W7_codeN :
  forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (W7N tn X)).
Proof.
  intros. rewrite (W7_memN tn X), <- (W6_memN tn X).
  exact (W6_codeN tn X j nh H).
Qed.

Lemma WH3_codeN :
  forall tn X j nh, WriteInvN tn X j nh -> CodeOKmN tn (lp_mem (WH3N tn X)).
Proof.
  intros. rewrite (WH3_memN tn X). exact (WH2_codeN tn X j nh H).
Qed.

Lemma W7_reg0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (W7N tn X)) 0 = 0%N.
Proof.
  intros. unfold W7N.
  change (lget_regN (lp_reg (W6N tn X)) 0 = 0%N).
  apply (W6_reg0N tn X j nh H).
Qed.

Lemma W7_reg15N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (W7N tn X)) 15 = N.of_nat 32.
Proof.
  intros. unfold W7N.
  change (lget_regN (lp_reg (W6N tn X)) 15 = N.of_nat 32).
  apply (W6_reg15N tn X j nh H).
Qed.

Lemma WH3_reg0N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH3N tn X)) 0 = 0%N.
Proof.
  intros. unfold WH3N.
  change (lget_regN (lp_reg (WH2N tn X)) 0 = 0%N).
  unfold WH2N.
  change (lget_regN (lp_reg (WH1N tn X)) 0 = 0%N).
  apply (WH1_reg0N tn X j nh H).
Qed.

Lemma WH3_reg15N :
  forall tn X j nh, WriteInvN tn X j nh ->
    lget_regN (lp_reg (WH3N tn X)) 15 = N.of_nat 32.
Proof.
  intros. unfold WH3N.
  change (lget_regN (lp_reg (WH2N tn X)) 15 = N.of_nat 32).
  apply (WH2_reg15N tn X j nh H).
Qed.

(** ** Full memory projections *)

Lemma DL2_mem_fullN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_mem (DL2N tn L) =
    mem_setN tn (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DL2_memN, A6_memN, A5_memN, A4_memN, A3_memN,
    (A2_memN tn L j head H).
  rewrite (A1_regN9N tn L j head H). reflexivity.
Qed.

Lemma DM_mem_fullN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_mem (DMN tn L) =
    mem_setN tn (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DM_memN, A6_memN, A5_memN, A4_memN, A3_memN,
    (A2_memN tn L j head H).
  rewrite (A1_regN9N tn L j head H). reflexivity.
Qed.

Lemma DR4_mem_fullN :
  forall tn L j head, ActionInvN tn L j head ->
    lp_mem (DR4N tn L) =
    mem_setN tn (lp_mem L) (tape_lo + head)
      (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite DR4_memN, A6_memN, A5_memN, A4_memN, A3_memN,
    (A2_memN tn L j head H).
  rewrite (A1_regN9N tn L j head H). reflexivity.
Qed.

Lemma W7_mem_fullN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_mem (W7N tn X) =
    mem_setN tn
      (mem_setN tn (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10))
      100 (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
Proof.
  intros. rewrite (W7_memN tn X), (W3_memN tn X j nh H), (W1_memN tn X j nh H).
  reflexivity.
Qed.

Lemma WH3_mem_fullN :
  forall tn X j nh, WriteInvN tn X j nh ->
    lp_mem (WH3N tn X) =
    mem_setN tn
      (mem_setN tn
        (mem_setN tn (lp_mem X) 101 (nan_mkwordN (N.of_nat nh) 10))
        100 (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10))
      102 (nan_mkwordN 1%N 10).
Proof.
  intros. rewrite (WH3_memN tn X), (WH2_memN tn X j nh H),
    (W3_memN tn X j nh H), (W1_memN tn X j nh H).
  reflexivity.
Qed.
