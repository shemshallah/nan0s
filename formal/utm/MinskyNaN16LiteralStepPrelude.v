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

(** ** Tape-size-parameterized step invariant

    The [N] analogue of [StepInv]: the memory is well formed for a tape
    of size [tn], the code invariant is the [N] one, the state/head/base
    reads go through [mem_getN], and the head is bounded by [tn].  At
    [tn = 256] it is the same predicate as [StepInv]. *)

Definition StepInvN (tn : nat) (L : LPState) (state head : nat) : Prop :=
  lp_pc L = 36 /\
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wfN tn (lp_mem L) /\
  CodeOKmN tn (lp_mem L) /\
  lget_regN (lp_reg L) 15 = N.of_nat 32 /\
  lget_regN (lp_reg L) 0 = 0%N /\
  word_payload (mem_getN tn (lp_mem L) 100) = N.of_nat state /\
  word_payload (mem_getN tn (lp_mem L) 101) = N.of_nat head /\
  word_payload (mem_getN tn (lp_mem L) 99) = N.of_nat tape_lo /\
  head < tn.

Lemma SIN_pc : forall tn L state head, StepInvN tn L state head -> lp_pc L = 36.
Proof. intros tn L state head H. exact (proj1 H). Qed.

Lemma SIN_halted : forall tn L state head, StepInvN tn L state head -> lp_halted L = false.
Proof. intros tn L state head H. exact (proj1 (proj2 H)). Qed.

Lemma SIN_len : forall tn L state head, StepInvN tn L state head -> List.length (lp_reg L) = 16.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma SIN_wf : forall tn L state head, StepInvN tn L state head -> MemP_wfN tn (lp_mem L).
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma SIN_code : forall tn L state head, StepInvN tn L state head -> CodeOKmN tn (lp_mem L).
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma SIN_reg15 : forall tn L state head, StepInvN tn L state head ->
  lget_regN (lp_reg L) 15 = N.of_nat 32.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SIN_reg0 : forall tn L state head, StepInvN tn L state head ->
  lget_regN (lp_reg L) 0 = 0%N.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SIN_state : forall tn L state head, StepInvN tn L state head ->
  word_payload (mem_getN tn (lp_mem L) 100) = N.of_nat state.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma SIN_head : forall tn L state head, StepInvN tn L state head ->
  word_payload (mem_getN tn (lp_mem L) 101) = N.of_nat head.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))))). Qed.

Lemma SIN_base : forall tn L state head, StepInvN tn L state head ->
  word_payload (mem_getN tn (lp_mem L) 99) = N.of_nat tape_lo.
Proof. intros tn L state head H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))). Qed.

Lemma SIN_head_bound : forall tn L state head, StepInvN tn L state head -> head < tn.
Proof. intros tn L state head H. exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))))). Qed.

Lemma StepInvN_256 :
  forall L state head, StepInvN 256 L state head <-> StepInv L state head.
Proof.
  intros L state head. unfold StepInvN, StepInv.
  rewrite MemP_wfN_256, CodeOKmN_iff.
  assert (H100 : mem_getN 256 (lp_mem L) 100 = mem_get (lp_mem L) 100)
    by (apply mem_getN_below; unfold tape_lo; lia).
  assert (H101 : mem_getN 256 (lp_mem L) 101 = mem_get (lp_mem L) 101)
    by (apply mem_getN_below; unfold tape_lo; lia).
  assert (H99 : mem_getN 256 (lp_mem L) 99 = mem_get (lp_mem L) 99)
    by (apply mem_getN_below; unfold tape_lo; lia).
  rewrite H100, H101, H99. tauto.
Qed.

Definition SP1 (L : LPState) : LPState := lp_exec L (pLD 1 0 102).
Definition SP2 (L : LPState) : LPState := lp_exec (SP1 L) (pCMP 1 0).
Definition SP3 (L : LPState) : LPState := lp_exec (SP2 L) (pJMP pNE 78).
Definition SP4 (L : LPState) : LPState := lp_exec (SP3 L) (pLD 1 0 100).
Definition SP5 (L : LPState) : LPState := lp_exec (SP4 L) (pLD 2 0 101).
Definition SP6 (L : LPState) : LPState := lp_exec (SP5 L) (pLD 3 0 99).
Definition SP7 (L : LPState) : LPState := lp_exec (SP6 L) (pADD 3 3 2).
Definition SP8 (L : LPState) : LPState := lp_exec (SP7 L) (pLD 4 3 0).
Definition SP9 (L : LPState) : LPState := lp_exec (SP8 L) (pMOVI 5 104).
Definition SP10 (L : LPState) : LPState := lp_exec (SP9 L) (pMOVI 6 184).
Definition SP11 (L : LPState) : LPState := lp_exec (SP10 L) (pMOVI 8 0).

Lemma SP1_pc : forall L state head, StepInv L state head -> lp_pc (SP1 L) = 37.
Proof. intros. unfold SP1. rewrite lp_exec_ld_pc, (SI_pc L state head H). reflexivity. Qed.

Lemma SP1_halted : forall L state head, StepInv L state head -> lp_halted (SP1 L) = false.
Proof. intros. unfold SP1. rewrite lp_exec_ld_halted. exact (SI_halted L state head H). Qed.

Lemma SP1_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP1 L)) = 16.
Proof. intros. unfold SP1. rewrite lp_exec_reg_length. exact (SI_len L state head H). Qed.

Lemma SP1_mem : forall L, lp_mem (SP1 L) = lp_mem L.
Proof. intros. unfold SP1. apply literal_lp_mem_pLD. Qed.

Lemma SP1_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP1 L)).
Proof. intros. rewrite SP1_mem. exact (SI_code L state head H). Qed.

Lemma SP1_regN1 :
  forall L state head, StepInv L state head ->
    lget_regN (lp_reg (SP1 L)) 1 =
    word_payload (mem_get (lp_mem L) 102).
Proof.
  intros. unfold SP1.
  rewrite (lp_exec_ld_regN_eq L 1 0 102)
    by (rewrite (SI_len L state head H); lia).
  assert (Hzero : lget_reg (lp_reg L) 0 = 0)
    by (unfold lget_reg; rewrite (SI_reg0 L state head H); reflexivity).
  rewrite Hzero. replace (0 + 102) with 102 by lia. reflexivity.
Qed.

Lemma SP1_regN0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP1 L)) 0 = 0%N.
Proof. intros. unfold SP1. rewrite (lp_exec_ld_regN_neq _ 1 0 102 0) by lia. exact (SI_reg0 L state head H). Qed.

Lemma SP1_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP1 L)) 15 = N.of_nat 32.
Proof. intros. unfold SP1. rewrite (lp_exec_ld_regN_neq _ 1 0 102 15) by lia. exact (SI_reg15 L state head H). Qed.

Lemma SP2_pc : forall L state head, StepInv L state head -> lp_pc (SP2 L) = 38.
Proof. intros. unfold SP2. rewrite lp_exec_cmp_pc, (SP1_pc L state head H). reflexivity. Qed.

Lemma SP2_halted : forall L state head, StepInv L state head -> lp_halted (SP2 L) = false.
Proof. intros. unfold SP2. rewrite lp_exec_cmp_halted. exact (SP1_halted L state head H). Qed.

Lemma SP2_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP2 L)) = 16.
Proof. intros. unfold SP2. rewrite lp_exec_reg_length. exact (SP1_len L state head H). Qed.

Lemma SP2_mem : forall L, lp_mem (SP2 L) = lp_mem L.
Proof. intros. unfold SP2. rewrite literal_lp_mem_pCMP, SP1_mem. reflexivity. Qed.

Lemma SP2_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP2 L)).
Proof. intros. rewrite SP2_mem. exact (SI_code L state head H). Qed.

Lemma SP2_k :
  forall L state head, StepInv L state head ->
    lp_k (SP2 L) =
    pack_k
      (N.eqb (word_payload (mem_get (lp_mem L) 102)) 0%N)
      (N.ltb (word_payload (mem_get (lp_mem L) 102)) 0%N).
Proof.
  intros. unfold SP2. rewrite lp_exec_cmp_k.
  rewrite (SP1_regN1 L state head H).
  rewrite (SP1_regN0 L state head H).
  reflexivity.
Qed.

Lemma SP3_pc_halt :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) <> 0%N ->
    lp_pc (SP3 L) = 78.
Proof.
  intros. unfold SP3. rewrite lp_exec_jmp_pc, (SP2_pc L state head H), (SP2_k L state head H).
  assert (Heqb : N.eqb (word_payload (mem_get (lp_mem L) 102)) 0%N = false).
  { apply N.eqb_neq. exact H0. }
  rewrite Heqb.
  destruct (N.ltb (word_payload (mem_get (lp_mem L) 102)) 0%N); reflexivity.
Qed.

Lemma SP3_pc_run :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_pc (SP3 L) = 39.
Proof.
  intros. unfold SP3. rewrite lp_exec_jmp_pc, (SP2_pc L state head H), (SP2_k L state head H).
  rewrite H0. rewrite N_eqb_self. destruct (N.ltb 0%N 0%N); reflexivity.
Qed.

Lemma SP3_halted : forall L state head, StepInv L state head -> lp_halted (SP3 L) = false.
Proof. intros. unfold SP3. rewrite lp_exec_jmp_halted. exact (SP2_halted L state head H). Qed.

Lemma SP3_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP3 L)) = 16.
Proof. intros. unfold SP3. rewrite lp_exec_reg_length. exact (SP2_len L state head H). Qed.

Lemma SP3_mem : forall L, lp_mem (SP3 L) = lp_mem L.
Proof. intros. unfold SP3. rewrite literal_lp_mem_pJMP, SP2_mem. reflexivity. Qed.

Lemma SP3_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP3 L)).
Proof. intros. rewrite SP3_mem. exact (SI_code L state head H). Qed.

Lemma SP3_reg0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP3 L)) 0 = 0%N.
Proof.
  intros. unfold SP3. rewrite lp_exec_jmp_regN.
  unfold SP2. rewrite lp_exec_cmp_regN.
  exact (SP1_regN0 L state head H).
Qed.

Lemma SP3_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP3 L)) 15 = N.of_nat 32.
Proof.
  intros. unfold SP3. rewrite lp_exec_jmp_regN.
  unfold SP2. rewrite lp_exec_cmp_regN.
  exact (SP1_reg15 L state head H).
Qed.

Lemma SP4_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP4 L) = 40.
Proof. intros. unfold SP4. rewrite lp_exec_ld_pc, (SP3_pc_run L state head H H0). reflexivity. Qed.

Lemma SP4_halted : forall L state head, StepInv L state head -> lp_halted (SP4 L) = false.
Proof. intros. unfold SP4. rewrite lp_exec_ld_halted. exact (SP3_halted L state head H). Qed.

Lemma SP4_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP4 L)) = 16.
Proof. intros. unfold SP4. rewrite lp_exec_reg_length. exact (SP3_len L state head H). Qed.

Lemma SP4_mem : forall L, lp_mem (SP4 L) = lp_mem L.
Proof. intros. unfold SP4. rewrite literal_lp_mem_pLD, SP3_mem. reflexivity. Qed.

Lemma SP4_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP4 L)).
Proof. intros. rewrite SP4_mem. exact (SI_code L state head H). Qed.

Lemma SP4_regN1 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP4 L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP4.
  rewrite (lp_exec_ld_regN_eq (SP3 L) 1 0 100)
    by (rewrite (SP3_len L state head H); lia).
  change (word_payload (mem_get (lp_mem (SP3 L)) (lget_reg (lp_reg (SP3 L)) 0 + 100)) = N.of_nat state).
  assert (Hzero : lget_reg (lp_reg (SP3 L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP3_reg0 L state head H); reflexivity).
  rewrite Hzero. replace (0 + 100) with 100 by lia.
  rewrite SP3_mem. exact (SI_state L state head H).
Qed.

Lemma SP4_reg0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP4 L)) 0 = 0%N.
Proof. intros. unfold SP4. rewrite (lp_exec_ld_regN_neq _ 1 0 100 0) by lia. exact (SP3_reg0 L state head H). Qed.

Lemma SP4_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP4 L)) 15 = N.of_nat 32.
Proof. intros. unfold SP4. rewrite (lp_exec_ld_regN_neq _ 1 0 100 15) by lia. exact (SP3_reg15 L state head H). Qed.

Lemma SP5_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP5 L) = 41.
Proof. intros. unfold SP5. rewrite lp_exec_ld_pc, (SP4_pc L state head H H0). reflexivity. Qed.

Lemma SP5_halted : forall L state head, StepInv L state head -> lp_halted (SP5 L) = false.
Proof. intros. unfold SP5. rewrite lp_exec_ld_halted. exact (SP4_halted L state head H). Qed.

Lemma SP5_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP5 L)) = 16.
Proof. intros. unfold SP5. rewrite lp_exec_reg_length. exact (SP4_len L state head H). Qed.

Lemma SP5_mem : forall L, lp_mem (SP5 L) = lp_mem L.
Proof. intros. unfold SP5. rewrite literal_lp_mem_pLD, SP4_mem. reflexivity. Qed.

Lemma SP5_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP5 L)).
Proof. intros. rewrite SP5_mem. exact (SI_code L state head H). Qed.

Lemma SP5_regN1 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP5 L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP5. rewrite (lp_exec_ld_regN_neq _ 2 0 101 1) by lia.
  exact (SP4_regN1 L state head H H0).
Qed.

Lemma SP5_regN2 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP5 L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP5.
  rewrite (lp_exec_ld_regN_eq (SP4 L) 2 0 101)
    by (rewrite (SP4_len L state head H); lia).
  change (word_payload (mem_get (lp_mem (SP4 L)) (lget_reg (lp_reg (SP4 L)) 0 + 101)) = N.of_nat head).
  assert (Hzero : lget_reg (lp_reg (SP4 L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP4_reg0 L state head H); reflexivity).
  rewrite Hzero. replace (0 + 101) with 101 by lia.
  rewrite SP4_mem. exact (SI_head L state head H).
Qed.

Lemma SP5_reg0 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP5 L)) 0 = 0%N.
Proof. intros. unfold SP5. rewrite (lp_exec_ld_regN_neq _ 2 0 101 0) by lia. exact (SP4_reg0 L state head H). Qed.

Lemma SP5_reg15 : forall L state head, StepInv L state head ->
  lget_regN (lp_reg (SP5 L)) 15 = N.of_nat 32.
Proof. intros. unfold SP5. rewrite (lp_exec_ld_regN_neq _ 2 0 101 15) by lia. exact (SP4_reg15 L state head H). Qed.

Lemma SP6_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP6 L) = 42.
Proof. intros. unfold SP6. rewrite lp_exec_ld_pc, (SP5_pc L state head H H0). reflexivity. Qed.

Lemma SP6_halted : forall L state head, StepInv L state head -> lp_halted (SP6 L) = false.
Proof. intros. unfold SP6. rewrite lp_exec_ld_halted. exact (SP5_halted L state head H). Qed.

Lemma SP6_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP6 L)) = 16.
Proof. intros. unfold SP6. rewrite lp_exec_reg_length. exact (SP5_len L state head H). Qed.

Lemma SP6_mem : forall L, lp_mem (SP6 L) = lp_mem L.
Proof. intros. unfold SP6. rewrite literal_lp_mem_pLD, SP5_mem. reflexivity. Qed.

Lemma SP6_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP6 L)).
Proof. intros. rewrite SP6_mem. exact (SI_code L state head H). Qed.

Lemma SP6_regN3 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP6 L)) 3 = N.of_nat tape_lo.
Proof.
  intros. unfold SP6.
  rewrite (lp_exec_ld_regN_eq (SP5 L) 3 0 99)
    by (rewrite (SP5_len L state head H); lia).
  change (word_payload (mem_get (lp_mem (SP5 L)) (lget_reg (lp_reg (SP5 L)) 0 + 99)) = N.of_nat tape_lo).
  assert (Hzero : lget_reg (lp_reg (SP5 L)) 0 = 0)
    by (unfold lget_reg; rewrite (SP5_reg0 L state head H); reflexivity).
  rewrite Hzero. replace (0 + 99) with 99 by lia.
  rewrite SP5_mem. exact (SI_base L state head H).
Qed.

Lemma SP6_regN2 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP6 L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP6. rewrite (lp_exec_ld_regN_neq _ 3 0 99 2) by lia.
  exact (SP5_regN2 L state head H H0).
Qed.

Lemma SP7_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP7 L) = 43.
Proof. intros. unfold SP7. rewrite lp_exec_add_pc, (SP6_pc L state head H H0). reflexivity. Qed.

Lemma SP7_halted : forall L state head, StepInv L state head -> lp_halted (SP7 L) = false.
Proof. intros. unfold SP7. rewrite lp_exec_add_halted. exact (SP6_halted L state head H). Qed.

Lemma SP7_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP7 L)) = 16.
Proof. intros. unfold SP7. rewrite lp_exec_reg_length. exact (SP6_len L state head H). Qed.

Lemma SP7_mem : forall L, lp_mem (SP7 L) = lp_mem L.
Proof. intros. unfold SP7. rewrite lp_exec_add_mem, SP6_mem. reflexivity. Qed.

Lemma SP7_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP7 L)).
Proof. intros. rewrite SP7_mem. exact (SI_code L state head H). Qed.

Lemma SP7_regN3 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP7 L)) 3 =
    mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)).
Proof.
  intros. unfold SP7.
  rewrite (lp_exec_add_regN_eq (SP6 L) 3 3 2)
    by (rewrite (SP6_len L state head H); lia).
  rewrite (SP6_regN3 L state head H H0).
  rewrite (SP6_regN2 L state head H H0).
  reflexivity.
Qed.

Lemma SP8_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP8 L) = 44.
Proof. intros. unfold SP8. rewrite lp_exec_ld_pc, (SP7_pc L state head H H0). reflexivity. Qed.

Lemma SP8_halted : forall L state head, StepInv L state head -> lp_halted (SP8 L) = false.
Proof. intros. unfold SP8. rewrite lp_exec_ld_halted. exact (SP7_halted L state head H). Qed.

Lemma SP8_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP8 L)) = 16.
Proof. intros. unfold SP8. rewrite lp_exec_reg_length. exact (SP7_len L state head H). Qed.

Lemma SP8_mem : forall L, lp_mem (SP8 L) = lp_mem L.
Proof. intros. unfold SP8. rewrite literal_lp_mem_pLD, SP7_mem. reflexivity. Qed.

Lemma SP8_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP8 L)).
Proof. intros. rewrite SP8_mem. exact (SI_code L state head H). Qed.

Lemma SP8_regN4 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP8 L)) 4 =
    word_payload (mem_get (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))))).
Proof.
  intros. unfold SP8.
  rewrite (lp_exec_ld_regN_eq (SP7 L) 4 3 0)
    by (rewrite (SP7_len L state head H); lia).
  change (word_payload
    (mem_get (lp_mem (SP7 L)) (lget_reg (lp_reg (SP7 L)) 3 + 0)) =
    word_payload (mem_get (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)))))).
  replace (lget_reg (lp_reg (SP7 L)) 3 + 0)
    with (lget_reg (lp_reg (SP7 L)) 3) by lia.
  unfold lget_reg. rewrite (SP7_regN3 L state head H H0).
  rewrite SP7_mem. reflexivity.
Qed.

Lemma SP9_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP9 L) = 45.
Proof. intros. unfold SP9. rewrite lp_exec_movi_pc, (SP8_pc L state head H H0). reflexivity. Qed.

Lemma SP9_halted : forall L state head, StepInv L state head -> lp_halted (SP9 L) = false.
Proof. intros. unfold SP9. rewrite lp_exec_movi_halted. exact (SP8_halted L state head H). Qed.

Lemma SP9_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP9 L)) = 16.
Proof. intros. unfold SP9. rewrite lp_exec_reg_length. exact (SP8_len L state head H). Qed.

Lemma SP10_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP10 L) = 46.
Proof. intros. unfold SP10. rewrite lp_exec_movi_pc, (SP9_pc L state head H H0). reflexivity. Qed.

Lemma SP10_halted : forall L state head, StepInv L state head -> lp_halted (SP10 L) = false.
Proof. intros. unfold SP10. rewrite lp_exec_movi_halted. exact (SP9_halted L state head H). Qed.

Lemma SP10_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP10 L)) = 16.
Proof. intros. unfold SP10. rewrite lp_exec_reg_length. exact (SP9_len L state head H). Qed.

Lemma SP11_pc : forall L state head, StepInv L state head ->
  word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_pc (SP11 L) = 47.
Proof. intros. unfold SP11. rewrite lp_exec_movi_pc, (SP10_pc L state head H H0). reflexivity. Qed.

Lemma SP11_halted : forall L state head, StepInv L state head -> lp_halted (SP11 L) = false.
Proof. intros. unfold SP11. rewrite lp_exec_movi_halted. exact (SP10_halted L state head H). Qed.

Lemma SP11_len : forall L state head, StepInv L state head -> List.length (lp_reg (SP11 L)) = 16.
Proof. intros. unfold SP11. rewrite lp_exec_reg_length. exact (SP10_len L state head H). Qed.

Lemma SP11_regN1 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 1 = N.of_nat state.
Proof.
  intros. unfold SP11, SP10, SP9.
  rewrite (lp_exec_movi_regN_neq _ 8 0 1) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 1) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 1) by lia.
  unfold SP8. rewrite (lp_exec_ld_regN_neq _ 4 3 0 1) by lia.
  unfold SP7, SP6. rewrite (lp_exec_add_regN_neq _ 3 3 2 1) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 1) by lia.
  unfold SP5. rewrite (lp_exec_ld_regN_neq _ 2 0 101 1) by lia.
  exact (SP4_regN1 L state head H H0).
Qed.

Lemma SP11_regN2 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 2 = N.of_nat head.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5.
  rewrite (lp_exec_movi_regN_neq _ 8 0 2) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 2) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 2) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 2) by lia.
  rewrite (lp_exec_add_regN_neq _ 3 3 2 2) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 2) by lia.
  exact (SP5_regN2 L state head H H0).
Qed.

Lemma SP11_regN3 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 3 =
    mod32N (N.add (N.of_nat tape_lo) (N.of_nat head)).
Proof.
  intros. unfold SP11, SP10, SP9, SP8.
  rewrite (lp_exec_movi_regN_neq _ 8 0 3) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 3) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 3) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 3) by lia.
  exact (SP7_regN3 L state head H H0).
Qed.

Lemma SP11_regN4 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 4 =
    word_payload (mem_get (lp_mem L)
      (N.to_nat (mod32N (N.add (N.of_nat tape_lo) (N.of_nat head))))).
Proof.
  intros. unfold SP11, SP10, SP9.
  rewrite (lp_exec_movi_regN_neq _ 8 0 4) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 4) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 4) by lia.
  exact (SP8_regN4 L state head H H0).
Qed.

Lemma SP11_regN5 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 5 = 104%N.
Proof.
  intros. unfold SP11, SP10, SP9.
  rewrite (lp_exec_movi_regN_neq _ 8 0 5) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 5) by lia.
  rewrite (lp_exec_movi_regN_eq _ 5 104)
    by (rewrite (SP8_len L state head H); lia).
  reflexivity.
Qed.

Lemma SP11_regN6 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 6 = 184%N.
Proof.
  intros. unfold SP11, SP10.
  rewrite (lp_exec_movi_regN_neq _ 8 0 6) by lia.
  rewrite (lp_exec_movi_regN_eq _ 6 184)
    by (rewrite (SP9_len L state head H); lia).
  reflexivity.
Qed.

Lemma SP11_regN8 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 8 = 0%N.
Proof.
  intros. unfold SP11.
  rewrite (lp_exec_movi_regN_eq _ 8 0)
    by (rewrite (SP10_len L state head H); lia).
  reflexivity.
Qed.

Lemma SP9_mem : forall L, lp_mem (SP9 L) = lp_mem L.
Proof. intros. unfold SP9. rewrite literal_lp_mem_pMOVI, SP8_mem. reflexivity. Qed.

Lemma SP10_mem : forall L, lp_mem (SP10 L) = lp_mem L.
Proof. intros. unfold SP10. rewrite literal_lp_mem_pMOVI, SP9_mem. reflexivity. Qed.

Lemma SP11_mem : forall L, lp_mem (SP11 L) = lp_mem L.
Proof. intros. unfold SP11. rewrite literal_lp_mem_pMOVI, SP10_mem. reflexivity. Qed.

Lemma SP9_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP9 L)).
Proof. intros. rewrite SP9_mem. exact (SI_code L state head H). Qed.

Lemma SP10_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP10 L)).
Proof. intros. rewrite SP10_mem. exact (SI_code L state head H). Qed.

Lemma SP11_code : forall L state head, StepInv L state head -> CodeOKm (lp_mem (SP11 L)).
Proof. intros. rewrite SP11_mem. exact (SI_code L state head H). Qed.

Lemma SP1_step : forall L state head, StepInv L state head -> lp_step L = SP1 L.
Proof.
  intros. unfold lp_step, SP1.
  rewrite (SI_pc L state head H), (SI_code L state head H 36 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP2_step : forall L state head, StepInv L state head -> lp_step (SP1 L) = SP2 L.
Proof.
  intros. unfold lp_step, SP2.
  rewrite (SP1_pc L state head H), (SP1_code L state head H 37 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP3_step : forall L state head, StepInv L state head -> lp_step (SP2 L) = SP3 L.
Proof.
  intros. unfold lp_step, SP3.
  rewrite (SP2_pc L state head H), (SP2_code L state head H 38 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP4_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP3 L) = SP4 L.
Proof.
  intros. unfold lp_step, SP4.
  rewrite (SP3_pc_run L state head H H0), (SP3_code L state head H 39 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP5_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP4 L) = SP5 L.
Proof.
  intros. unfold lp_step, SP5.
  rewrite (SP4_pc L state head H H0), (SP4_code L state head H 40 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP6_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP5 L) = SP6 L.
Proof.
  intros. unfold lp_step, SP6.
  rewrite (SP5_pc L state head H H0), (SP5_code L state head H 41 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP7_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP6 L) = SP7 L.
Proof.
  intros. unfold lp_step, SP7.
  rewrite (SP6_pc L state head H H0), (SP6_code L state head H 42 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP8_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP7 L) = SP8 L.
Proof.
  intros. unfold lp_step, SP8.
  rewrite (SP7_pc L state head H H0), (SP7_code L state head H 43 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP9_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP8 L) = SP9 L.
Proof.
  intros. unfold lp_step, SP9.
  rewrite (SP8_pc L state head H H0), (SP8_code L state head H 44 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP10_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP9 L) = SP10 L.
Proof.
  intros. unfold lp_step, SP10.
  rewrite (SP9_pc L state head H H0), (SP9_code L state head H 45 ltac:(lia)).
  reflexivity.
Qed.

Lemma SP11_step :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N -> lp_step (SP10 L) = SP11 L.
Proof.
  intros. unfold lp_step, SP11.
  rewrite (SP10_pc L state head H H0), (SP10_code L state head H 46 ltac:(lia)).
  reflexivity.
Qed.

Lemma step_prelude_run :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run 11 L = SP11 L /\
    lp_pc (SP11 L) = 47 /\
    lget_regN (lp_reg (SP11 L)) 1 = N.of_nat state /\
    lget_regN (lp_reg (SP11 L)) 2 = N.of_nat head /\
    lget_regN (lp_reg (SP11 L)) 5 = 104%N /\
    lget_regN (lp_reg (SP11 L)) 6 = 184%N /\
    lget_regN (lp_reg (SP11 L)) 8 = 0%N.
Proof.
  intros L state head H Hhalt.
  assert (Hrun : lp_run 11 L = SP11 L).
  { rewrite (lp_run_succ 10 L (SI_halted L state head H)).
    rewrite (SP1_step L state head H).
    rewrite (lp_run_succ 9 (SP1 L) (SP1_halted L state head H)).
    rewrite (SP2_step L state head H).
    rewrite (lp_run_succ 8 (SP2 L) (SP2_halted L state head H)).
    rewrite (SP3_step L state head H).
    rewrite (lp_run_succ 7 (SP3 L) (SP3_halted L state head H)).
    rewrite (SP4_step L state head H Hhalt).
    rewrite (lp_run_succ 6 (SP4 L) (SP4_halted L state head H)).
    rewrite (SP5_step L state head H Hhalt).
    rewrite (lp_run_succ 5 (SP5 L) (SP5_halted L state head H)).
    rewrite (SP6_step L state head H Hhalt).
    rewrite (lp_run_succ 4 (SP6 L) (SP6_halted L state head H)).
    rewrite (SP7_step L state head H Hhalt).
    rewrite (lp_run_succ 3 (SP7 L) (SP7_halted L state head H)).
    rewrite (SP8_step L state head H Hhalt).
    rewrite (lp_run_succ 2 (SP8 L) (SP8_halted L state head H)).
    rewrite (SP9_step L state head H Hhalt).
    rewrite (lp_run_succ 1 (SP9 L) (SP9_halted L state head H)).
    rewrite (SP10_step L state head H Hhalt).
    rewrite (lp_run_succ 0 (SP10 L) (SP10_halted L state head H)).
    apply (SP11_step L state head H Hhalt). }
  split; [exact Hrun|].
  split; [apply (SP11_pc L state head H Hhalt)|].
  split; [apply (SP11_regN1 L state head H Hhalt)|].
  split; [apply (SP11_regN2 L state head H Hhalt)|].
  split; [apply (SP11_regN5 L state head H Hhalt)|].
  split; [apply (SP11_regN6 L state head H Hhalt)|].
  apply (SP11_regN8 L state head H Hhalt).
Qed.

Lemma SP11_regN11_gen :
  forall L, lget_regN (lp_reg (SP11 L)) 11 = lget_regN (lp_reg L) 11.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5, SP4, SP3, SP2, SP1.
  rewrite (lp_exec_movi_regN_neq _ 8 0 11) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 11) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 11) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 11) by lia.
  rewrite (lp_exec_add_regN_neq _ 3 3 2 11) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 11) by lia.
  rewrite (lp_exec_ld_regN_neq _ 2 0 101 11) by lia.
  rewrite (lp_exec_ld_regN_neq _ 1 0 100 11) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 1 0 102 11) by lia.
  reflexivity.
Qed.

Lemma SP11_regN13_gen :
  forall L, lget_regN (lp_reg (SP11 L)) 13 = lget_regN (lp_reg L) 13.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5, SP4, SP3, SP2, SP1.
  rewrite (lp_exec_movi_regN_neq _ 8 0 13) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 13) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 13) by lia.
  rewrite (lp_exec_add_regN_neq _ 3 3 2 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 2 0 101 13) by lia.
  rewrite (lp_exec_ld_regN_neq _ 1 0 100 13) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 1 0 102 13) by lia.
  reflexivity.
Qed.

Lemma SP11_regN0_gen :
  forall L, lget_regN (lp_reg (SP11 L)) 0 = lget_regN (lp_reg L) 0.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5, SP4, SP3, SP2, SP1.
  rewrite (lp_exec_movi_regN_neq _ 8 0 0) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 0) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 0) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 0) by lia.
  rewrite (lp_exec_add_regN_neq _ 3 3 2 0) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 0) by lia.
  rewrite (lp_exec_ld_regN_neq _ 2 0 101 0) by lia.
  rewrite (lp_exec_ld_regN_neq _ 1 0 100 0) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 1 0 102 0) by lia.
  reflexivity.
Qed.

Lemma SP11_regN15_gen :
  forall L, lget_regN (lp_reg (SP11 L)) 15 = lget_regN (lp_reg L) 15.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5, SP4, SP3, SP2, SP1.
  rewrite (lp_exec_movi_regN_neq _ 8 0 15) by lia.
  rewrite (lp_exec_movi_regN_neq _ 6 184 15) by lia.
  rewrite (lp_exec_movi_regN_neq _ 5 104 15) by lia.
  rewrite (lp_exec_ld_regN_neq _ 4 3 0 15) by lia.
  rewrite (lp_exec_add_regN_neq _ 3 3 2 15) by lia.
  rewrite (lp_exec_ld_regN_neq _ 3 0 99 15) by lia.
  rewrite (lp_exec_ld_regN_neq _ 2 0 101 15) by lia.
  rewrite (lp_exec_ld_regN_neq _ 1 0 100 15) by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq _ 1 0 102 15) by lia.
  reflexivity.
Qed.

Lemma SP11_out : forall L, lp_out (SP11 L) = lp_out L.
Proof.
  intros. unfold SP11, SP10, SP9, SP8, SP7, SP6, SP5, SP4, SP3, SP2, SP1.
  cbn. reflexivity.
Qed.

Lemma mod32N_add_nat :
  forall a b, a + b < 2 ^ 32 ->
    mod32N (N.add (N.of_nat a) (N.of_nat b)) = N.of_nat (a + b).
Proof.
  intros a b H.
  assert (Hs : (N.add (N.of_nat a) (N.of_nat b) < two32)%N).
  { apply N_lt_two32_of_nat.
    rewrite N2Nat.inj_add, Nat2N.id, Nat2N.id.
    change (a + b < 2 ^ 32). exact H. }
  unfold mod32N.
  rewrite (N_land_mask_small _ Hs).
  apply N2Nat.inj.
  rewrite N2Nat.inj_add, Nat2N.id, Nat2N.id, Nat2N.id.
  reflexivity.
Qed.

Print Assumptions step_prelude_run.

(** ** Safety of the eleven-step body prelude

    The prelude loads the saved state/head, computes the tape address and
    the row base, and reaches the scan head at pc 47.  These certificates
    are the [lp_run_safe] counterparts of [step_prelude_run]. *)

Lemma tape_lo_head_lt_two32 :
  forall head, head < 256 -> tape_lo + head < 2 ^ 32.
Proof.
  intros head H.
  assert (H1 : tape_lo + head < tape_lo + 256)
    by (unfold tape_lo; lia).
  assert (H2 : tape_lo + 256 <= 2 ^ 16).
  { unfold tape_lo. apply Nat.leb_le. vm_compute. reflexivity. }
  assert (H3 : 2 ^ 16 <= 2 ^ 32) by exact le_2_16_2_32.
  lia.
Qed.

Lemma step_prelude1_safe :
  forall L state head, StepInv L state head ->
    lp_run_safe 1 L fixture_prog_full.
Proof.
  intros L state head H. eapply lp_run_safe_one_step.
  - apply (SI_halted L state head H).
  - rewrite (SI_pc L state head H).
    rewrite (SI_code L state head H 36 ltac:(lia)). reflexivity.
  - rewrite (SI_pc L state head H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SP1_safe :
  forall L state head, StepInv L state head ->
    lp_run_safe 1 (SP1 L) fixture_prog_full.
Proof.
  intros L state head H. eapply lp_run_safe_one_step.
  - apply (SP1_halted L state head H).
  - rewrite (SP1_pc L state head H).
    rewrite (SP1_code L state head H 37 ltac:(lia)). reflexivity.
  - rewrite (SP1_pc L state head H). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma SP2_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP2 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP2_halted L state head H).
  - rewrite (SP2_pc L state head H).
    rewrite (SP2_code L state head H 38 ltac:(lia)). reflexivity.
  - rewrite (SP2_pc L state head H). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (SP2_k L state head H), Hf. vm_compute. discriminate.
Qed.

Lemma SP3_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP3 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP3_halted L state head H).
  - rewrite (SP3_pc_run L state head H Hf).
    rewrite (SP3_code L state head H 39 ltac:(lia)). reflexivity.
  - rewrite (SP3_pc_run L state head H Hf). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SP4_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP4 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP4_halted L state head H).
  - rewrite (SP4_pc L state head H Hf).
    rewrite (SP4_code L state head H 40 ltac:(lia)). reflexivity.
  - rewrite (SP4_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SP5_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP5 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP5_halted L state head H).
  - rewrite (SP5_pc L state head H Hf).
    rewrite (SP5_code L state head H 41 ltac:(lia)). reflexivity.
  - rewrite (SP5_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SP6_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP6 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP6_halted L state head H).
  - rewrite (SP6_pc L state head H Hf).
    rewrite (SP6_code L state head H 42 ltac:(lia)). reflexivity.
  - rewrite (SP6_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (SP6_regN3 L state head H Hf), (SP6_regN2 L state head H Hf).
    rewrite Nat2N.id, Nat2N.id.
    apply tape_lo_head_lt_two32. apply (SI_head_bound L state head H).
Qed.

Lemma SP7_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP7 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP7_halted L state head H).
  - rewrite (SP7_pc L state head H Hf).
    rewrite (SP7_code L state head H 43 ltac:(lia)). reflexivity.
  - rewrite (SP7_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SP8_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP8 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP8_halted L state head H).
  - rewrite (SP8_pc L state head H Hf).
    rewrite (SP8_code L state head H 44 ltac:(lia)). reflexivity.
  - rewrite (SP8_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma SP9_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP9 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP9_halted L state head H).
  - rewrite (SP9_pc L state head H Hf).
    rewrite (SP9_code L state head H 45 ltac:(lia)). reflexivity.
  - rewrite (SP9_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma SP10_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP10 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP10_halted L state head H).
  - rewrite (SP10_pc L state head H Hf).
    rewrite (SP10_code L state head H 46 ltac:(lia)). reflexivity.
  - rewrite (SP10_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_movi; [lia|lia|].
    apply Nat.lt_le_trans with 256; [lia|exact le_256_two32].
Qed.

Lemma step_prelude_safe :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 11 L fixture_prog_full.
Proof.
  intros L state head H Hf.
  change (lp_run_safe (1 + 10) L fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 10).
  - apply (step_prelude1_safe L state head H).
  - rewrite (lp_run_one_step_eq L (SI_halted L state head H)).
    rewrite (SP1_step L state head H).
    change (lp_run_safe (1 + 9) (SP1 L) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 9).
    + apply (SP1_safe L state head H).
    + rewrite (lp_run_one_step_eq (SP1 L) (SP1_halted L state head H)).
      rewrite (SP2_step L state head H).
      change (lp_run_safe (1 + 8) (SP2 L) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 8).
      * apply (SP2_safe L state head H Hf).
      * rewrite (lp_run_one_step_eq (SP2 L) (SP2_halted L state head H)).
        rewrite (SP3_step L state head H).
        change (lp_run_safe (1 + 7) (SP3 L) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 7).
        -- apply (SP3_safe L state head H Hf).
        -- rewrite (lp_run_one_step_eq (SP3 L) (SP3_halted L state head H)).
           rewrite (SP4_step L state head H Hf).
           change (lp_run_safe (1 + 6) (SP4 L) fixture_prog_full).
           eapply lp_run_safe_append with (a := 1) (b := 6).
           ++ apply (SP4_safe L state head H Hf).
           ++ rewrite (lp_run_one_step_eq (SP4 L) (SP4_halted L state head H)).
              rewrite (SP5_step L state head H Hf).
              change (lp_run_safe (1 + 5) (SP5 L) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 5).
              ** apply (SP5_safe L state head H Hf).
              ** rewrite (lp_run_one_step_eq (SP5 L) (SP5_halted L state head H)).
                 rewrite (SP6_step L state head H Hf).
                 change (lp_run_safe (1 + 4) (SP6 L) fixture_prog_full).
                 eapply lp_run_safe_append with (a := 1) (b := 4).
                 --- apply (SP6_safe L state head H Hf).
                 --- rewrite (lp_run_one_step_eq (SP6 L) (SP6_halted L state head H)).
                     rewrite (SP7_step L state head H Hf).
                     change (lp_run_safe (1 + 3) (SP7 L) fixture_prog_full).
                     eapply lp_run_safe_append with (a := 1) (b := 3).
                     +++ apply (SP7_safe L state head H Hf).
                     +++ rewrite (lp_run_one_step_eq (SP7 L) (SP7_halted L state head H)).
                         rewrite (SP8_step L state head H Hf).
                         change (lp_run_safe (1 + 2) (SP8 L) fixture_prog_full).
                         eapply lp_run_safe_append with (a := 1) (b := 2).
                         *** apply (SP8_safe L state head H Hf).
                         *** rewrite (lp_run_one_step_eq (SP8 L) (SP8_halted L state head H)).
                             rewrite (SP9_step L state head H Hf).
                             change (lp_run_safe (1 + 1) (SP9 L) fixture_prog_full).
                             eapply lp_run_safe_append with (a := 1) (b := 1).
                             ---- apply (SP9_safe L state head H Hf).
                             ---- rewrite (lp_run_one_step_eq (SP9 L) (SP9_halted L state head H)).
                                  rewrite (SP10_step L state head H Hf).
                                  apply (SP10_safe L state head H Hf).
Qed.

Print Assumptions step_prelude_safe.
