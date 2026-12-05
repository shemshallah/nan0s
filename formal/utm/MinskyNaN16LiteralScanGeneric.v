(** * Memory/head-parameterized scan head

    [ScanG L st s j r7 r9] is the scan entry at pc 47 after the step
    prelude.  It keeps the base state [L]'s r2/r3/r5/r6/r13 and memory,
    and only overrides the scan-local registers r1/r4/r8/r7/r9.
    Unlike [ScanSt], it is not tied to the initial [S30] tape. *)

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
  MinskyNaN16LiteralStepPrelude.

Definition ScanG (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  {| lp_pc := 47;
     lp_reg :=
       lset_word
         (lset_word
           (lset_word
             (lset_word
               (lset_word (lp_reg L) 1 (N.of_nat st))
               4 (N.of_nat s))
             8 (N.of_nat j))
           7 r7)
         9 r9;
     lp_mem := lp_mem L;
     lp_k := 0;
     lp_halted := false;
     lp_out := lp_out L |}.

Definition ScanGInv (L : LPState) (j : nat) : Prop :=
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wf (lp_mem L) /\
  CodeOKm (lp_mem L) /\
  TableRowInv (lp_mem L) j /\
  lget_regN (lp_reg L) 5 = 104%N /\
  lget_regN (lp_reg L) 6 = 184%N /\
  lget_regN (lp_reg L) 13 = 1%N /\
  j < 184.

Lemma SGI_halted : forall L j, ScanGInv L j -> lp_halted L = false.
Proof. intros L j H. exact (proj1 H). Qed.

Lemma SGI_len : forall L j, ScanGInv L j -> List.length (lp_reg L) = 16.
Proof. intros L j H. exact (proj1 (proj2 H)). Qed.

Lemma SGI_wf : forall L j, ScanGInv L j -> MemP_wf (lp_mem L).
Proof. intros L j H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma SGI_code : forall L j, ScanGInv L j -> CodeOKm (lp_mem L).
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma SGI_table : forall L j, ScanGInv L j -> TableRowInv (lp_mem L) j.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma SGI_reg5 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 5 = 104%N.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SGI_reg6 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 6 = 184%N.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SGI_reg13 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 13 = 1%N.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma SGI_j : forall L j, ScanGInv L j -> j < 184.
Proof. intros L j H. exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma ScanG_pc : forall L st s j r7 r9, lp_pc (ScanG L st s j r7 r9) = 47.
Proof. intros. reflexivity. Qed.

Lemma ScanG_halted : forall L st s j r7 r9, lp_halted (ScanG L st s j r7 r9) = false.
Proof. intros. reflexivity. Qed.

Lemma ScanG_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  repeat rewrite lset_word_length. exact H.
Qed.

Lemma ScanG_mem : forall L st s j r7 r9, lp_mem (ScanG L st s j r7 r9) = lp_mem L.
Proof. intros. reflexivity. Qed.

Lemma ScanG_out : forall L st s j r7 r9, lp_out (ScanG L st s j r7 r9) = lp_out L.
Proof. intros. reflexivity. Qed.

Lemma ScanG_k : forall L st s j r7 r9, lp_k (ScanG L st s j r7 r9) = 0.
Proof. intros. reflexivity. Qed.

Lemma ScanG_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 4 _ 1) by lia.
  rewrite (lget_regN_lset_word_eq _ 1 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGI_len L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 4) by lia.
  rewrite (lget_regN_lset_word_eq _ 4 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGI_len L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGI_len L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 7 = r7.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 7) by lia.
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGI_len L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN9 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 9 = r9.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGI_len L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN_of_L :
  forall L st s j r7 r9 i,
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  repeat rewrite (lget_regN_lset_word_neq _ _ _ i) by lia.
  reflexivity.
Qed.

Definition ScanG1 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG L st s j r7 r9) (pCMP 8 6).

Lemma ScanG1_pc :
  forall L st s j r7 r9, lp_pc (ScanG1 L st s j r7 r9) = 48.
Proof. intros. unfold ScanG1. rewrite lp_exec_cmp_pc, ScanG_pc. reflexivity. Qed.

Lemma ScanG1_halted :
  forall L st s j r7 r9, lp_halted (ScanG1 L st s j r7 r9) = false.
Proof. intros. unfold ScanG1. rewrite lp_exec_cmp_halted. apply ScanG_halted. Qed.

Lemma ScanG1_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG1 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG1. rewrite lp_exec_reg_length.
  apply ScanG_length. exact H.
Qed.

Lemma ScanG1_mem :
  forall L st s j r7 r9, lp_mem (ScanG1 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG1. rewrite literal_lp_mem_pCMP, ScanG_mem. reflexivity. Qed.

Lemma ScanG1_decode :
  forall L st s j r7 r9 pc, pc < 99 -> CodeOKm (lp_mem L) ->
    decode_word_p (mem_get (lp_mem (ScanG1 L st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof. intros. rewrite ScanG1_mem. apply H0. exact H. Qed.

Lemma ScanG1_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG1 L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat j) (lget_regN (lp_reg L) 6))
      (N.ltb (N.of_nat j) (lget_regN (lp_reg L) 6)).
Proof.
  intros. unfold ScanG1. rewrite lp_exec_cmp_k.
  rewrite (ScanG_regN8 L st s j r7 r9 H).
  rewrite (ScanG_regN_of_L L st s j r7 r9 6 ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma ScanG1_k_lt184 :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG1 L st s j r7 r9) = 1.
Proof.
  intros. rewrite (ScanG1_k L st s j r7 r9 H).
  rewrite (SGI_reg6 L j H).
  assert (Hlt : N.ltb (N.of_nat j) 184%N = true).
  { apply N.ltb_lt. apply N_lt_of_to_nat_lt.
    rewrite Nat2N.id. vm_compute. exact (SGI_j L j H). }
  rewrite Hlt.
  assert (Heq : N.eqb (N.of_nat j) 184%N = false).
  { apply N.eqb_neq. intro E.
    assert (H184 : 184%N = N.of_nat 184) by (vm_compute; reflexivity).
    rewrite H184 in E.
    apply (f_equal N.to_nat) in E.
    rewrite Nat2N.id, Nat2N.id in E.
    subst j. exact (Nat.lt_irrefl 184 (SGI_j L 184 H)). }
  rewrite Heq. reflexivity.
Qed.

Lemma ScanG2_pc :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (lp_exec (ScanG1 L st s j r7 r9) (pJMP pGE 81)) = 49.
Proof.
  intros. rewrite lp_exec_jmp_pc.
  rewrite (ScanG1_pc L st s j r7 r9).
  rewrite (ScanG1_k_lt184 L st s j r7 r9 H).
  reflexivity.
Qed.

Print Assumptions ScanG2_pc.
