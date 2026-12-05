(** * Literal step prelude (pc 36..47)

    After the run100 CALL, the driver executes the step prelude:

      pc36 LD 1 0 102      halt flag
      pc37 CMP 1 0
      pc38 JMP pNE 78      halted -> RET
      pc39 LD 1 0 100      source state
      pc40 LD 2 0 101      head
      pc41 LD 3 0 99       tape base
      pc42 ADD 3 3 2       tape_lo + head
      pc43 LD 4 3 0        source symbol
      pc44 MOVI 5 104
      pc45 MOVI 6 184
      pc46 MOVI 8 0

    The module packages the halted short path and the running path to
    pc 47 with the source state, head, tape address and symbol in
    r1/r2/r3/r4.  The scan/search phase then starts from this frame. *)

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
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude.

Definition StepInv (L : LPState) (state head : nat) : Prop :=
  lp_pc L = 36 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wf (lp_mem L) /\
  CodeOKm (lp_mem L) /\
  lget_regN (lp_reg L) 15 = N.of_nat 32 /\
  lget_regN (lp_reg L) 0 = 0%N /\
  word_payload (mem_get (lp_mem L) 100) = N.of_nat state /\
  word_payload (mem_get (lp_mem L) 101) = N.of_nat head /\
  word_payload (mem_get (lp_mem L) 99) = N.of_nat tape_lo /\
  head < 256.

Lemma SI_pc : forall L state head, StepInv L state head -> lp_pc L = 36.
Proof. intros L state head H. exact (proj1 H). Qed.

Lemma SI_halted : forall L state head, StepInv L state head -> lp_halted L = false.
Proof. intros L state head H. exact (proj1 (proj2 H)). Qed.

Lemma SI_len : forall L state head, StepInv L state head -> List.length (lp_reg L) = 16.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma SI_wf : forall L state head, StepInv L state head -> MemP_wf (lp_mem L).
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma SI_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem L).
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma SI_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg L) 15 = N.of_nat 32.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SI_reg0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg L) 0 = 0%N.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SI_state : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 100) = N.of_nat state.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma SI_head : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 101) = N.of_nat head.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))). Qed.

Lemma SI_base : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 99) = N.of_nat tape_lo.
Proof. intros L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))). Qed.

Lemma SI_head_bound : forall L state head, StepInv L state head -> head < 256.
Proof. intros L state head H. exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))). Qed.

Definition P1 (L : LPState) : LPState := lp_exec L (pLD 1 0 102).
Definition P2 (L : LPState) : LPState := lp_exec (P1 L) (pCMP 1 0).
Definition P3 (L : LPState) : LPState := lp_exec (P2 L) (pJMP pNE 78).
Definition P4 (L : LPState) : LPState := lp_exec (P3 L) (pLD 1 0 100).
Definition P5 (L : LPState) : LPState := lp_exec (P4 L) (pLD 2 0 101).
Definition P6 (L : LPState) : LPState := lp_exec (P5 L) (pLD 3 0 99).
Definition P7 (L : LPState) : LPState := lp_exec (P6 L) (pADD 3 3 2).
Definition P8 (L : LPState) : LPState := lp_exec (P7 L) (pLD 4 3 0).
Definition P9 (L : LPState) : LPState := lp_exec (P8 L) (pMOVI 5 104).
Definition P10 (L : LPState) : LPState := lp_exec (P9 L) (pMOVI 6 184).
Definition P11 (L : LPState) : LPState := lp_exec (P10 L) (pMOVI 8 0).

Lemma P1_pc : forall L state head, StepInv L state head -> lp_pc (P1 L) = 37.
Proof. intros. unfold P1. rewrite lp_exec_ld_pc, (SI_pc L state head H). reflexivity. Qed.

Lemma P1_halted : forall L state head, StepInv L state head -> lp_halted (P1 L) = false.
Proof. intros. unfold P1. rewrite lp_exec_ld_halted. exact (SI_halted L state head H). Qed.

Lemma P1_len : forall L state head, StepInv L state head -> List.length (lp_reg (P1 L)) = 16.
Proof. intros. unfold P1. rewrite lp_exec_reg_length. exact (SI_len L state head H). Qed.

Lemma P1_mem : forall L, lp_mem (P1 L) = lp_mem L.
Proof. intros. unfold P1. apply literal_lp_mem_pLD. Qed.

Lemma P1_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (P1 L)).
Proof. intros. rewrite P1_mem. exact (SI_code L state head H). Qed.

Lemma P1_regN1 :
  forall L state head, StepInv L state head ->
    lget_regN (lp_reg (P1 L)) 1 =
    word_payload (mem_get (lp_mem L) 102).
Proof.
  intros. unfold P1.
  rewrite (lp_exec_ld_regN_eq L 1 0 102)
    by (rewrite (SI_len L state head H); lia).
  assert (Hzero : lget_reg (lp_reg L) 0 = 0)
    by (unfold lget_reg; rewrite (SI_reg0 L state head H); reflexivity).
  rewrite Hzero. replace (0 + 102) with 102 by lia. reflexivity.
Qed.

Lemma P1_regN0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (P1 L)) 0 = 0%N.
Proof. intros. unfold P1. rewrite (lp_exec_ld_regN_neq _ 1 0 102 0) by lia. exact (SI_reg0 L state head H). Qed.

Lemma P1_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (P1 L)) 15 = N.of_nat 32.
Proof. intros. unfold P1. rewrite (lp_exec_ld_regN_neq _ 1 0 102 15) by lia. exact (SI_reg15 L state head H). Qed.

Lemma P2_pc : forall L state head, StepInv L state head -> lp_pc (P2 L) = 38.
Proof. intros. unfold P2. rewrite lp_exec_cmp_pc, (P1_pc L state head H). reflexivity. Qed.

Lemma P2_halted : forall L state head, StepInv L state head -> lp_halted (P2 L) = false.
Proof. intros. unfold P2. rewrite lp_exec_cmp_halted. exact (P1_halted L state head H). Qed.

Lemma P2_len : forall L state head, StepInv L state head -> List.length (lp_reg (P2 L)) = 16.
Proof. intros. unfold P2. rewrite lp_exec_reg_length. exact (P1_len L state head H). Qed.

Lemma P2_mem : forall L, lp_mem (P2 L) = lp_mem L.
Proof. intros. unfold P2. rewrite literal_lp_mem_pCMP, P1_mem. reflexivity. Qed.

Lemma P2_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (P2 L)).
Proof. intros. rewrite P2_mem. exact (SI_code L state head H). Qed.

Lemma P2_k :
  forall L state head, StepInv L state head ->
    lp_k (P2 L) =
    pack_k
      (N.eqb (word_payload (mem_get (lp_mem L) 102)) 0%N)
      (N.ltb (word_payload (mem_get (lp_mem L) 102)) 0%N).
Proof.
  intros. unfold P2. rewrite lp_exec_cmp_k.
  rewrite (P1_regN1 L state head H).
  rewrite (P1_regN0 L state head H).
  reflexivity.
Qed.

Lemma P3_pc_halt :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) <> 0%N ->
    lp_pc (P3 L) = 78.
Proof.
  intros. unfold P3. rewrite lp_exec_jmp_pc, (P2_pc L state head H), (P2_k L state head H).
  assert (Heqb : N.eqb (word_payload (mem_get (lp_mem L) 102)) 0%N = false).
  { apply N.eqb_neq. exact H0. }
  rewrite Heqb.
  destruct (N.ltb (word_payload (mem_get (lp_mem L) 102)) 0%N); reflexivity.
Qed.

Lemma P3_pc_run :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_pc (P3 L) = 39.
Proof.
  intros. unfold P3. rewrite lp_exec_jmp_pc, (P2_pc L state head H), (P2_k L state head H).
  rewrite H0. rewrite N_eqb_self. destruct (N.ltb 0%N 0%N); reflexivity.
Qed.

Lemma P3_halted : forall L state head, StepInv L state head -> lp_halted (P3 L) = false.
Proof. intros. unfold P3. rewrite lp_exec_jmp_halted. exact (P2_halted L state head H). Qed.

Lemma P3_len : forall L state head, StepInv L state head -> List.length (lp_reg (P3 L)) = 16.
Proof. intros. unfold P3. rewrite lp_exec_reg_length. exact (P2_len L state head H). Qed.

Lemma P3_mem : forall L, lp_mem (P3 L) = lp_mem L.
Proof. intros. unfold P3. rewrite literal_lp_mem_pJMP, P2_mem. reflexivity. Qed.

Lemma P3_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (P3 L)).
Proof. intros. rewrite P3_mem. exact (SI_code L state head H). Qed.

Print Assumptions P3_pc_halt.
Print Assumptions P3_pc_run.
