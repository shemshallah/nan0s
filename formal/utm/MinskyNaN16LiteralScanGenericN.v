(** * Tape-size-parameterized scan-generic invariant

    [ScanGInvN tn] is the [N] analogue of [ScanGInv]: the memory facts
    are the [N] ones ([MemP_wfN], [CodeOKmN], [TableRowInvN]) and the
    register facts are unchanged.  The [ScanG] register file is
    memory-independent, so its projections only need the length
    component of the invariant replayed at [N]. *)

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
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralScanGeneric.

Definition ScanGInvN (tn : nat) (L : LPState) (j : nat) : Prop :=
  lp_halted L = false /\
  List.length (lp_reg L) = 16 /\
  MemP_wfN tn (lp_mem L) /\
  CodeOKmN tn (lp_mem L) /\
  TableRowInvN tn (lp_mem L) j /\
  lget_regN (lp_reg L) 5 = N.of_nat 104 /\
  lget_regN (lp_reg L) 6 = N.of_nat 184 /\
  lget_regN (lp_reg L) 13 = N.of_nat 1 /\
  j < 184.

Lemma SGIN_halted : forall tn L j, ScanGInvN tn L j -> lp_halted L = false.
Proof. intros tn L j H. exact (proj1 H). Qed.

Lemma SGIN_len : forall tn L j, ScanGInvN tn L j -> List.length (lp_reg L) = 16.
Proof. intros tn L j H. exact (proj1 (proj2 H)). Qed.

Lemma SGIN_wf : forall tn L j, ScanGInvN tn L j -> MemP_wfN tn (lp_mem L).
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 H))). Qed.

Lemma SGIN_code : forall tn L j, ScanGInvN tn L j -> CodeOKmN tn (lp_mem L).
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 H)))). Qed.

Lemma SGIN_table : forall tn L j, ScanGInvN tn L j -> TableRowInvN tn (lp_mem L) j.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 H))))). Qed.

Lemma SGIN_reg5 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 5 = N.of_nat 104.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SGIN_reg6 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 6 = N.of_nat 184.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SGIN_reg13 : forall tn L j, ScanGInvN tn L j -> lget_regN (lp_reg L) 13 = N.of_nat 1.
Proof. intros tn L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma SGIN_j : forall tn L j, ScanGInvN tn L j -> j < 184.
Proof. intros tn L j H. exact (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))))). Qed.

Lemma ScanGInvN_256 :
  forall L j, ScanGInvN 256 L j <-> ScanGInv L j.
Proof.
  intros L j. split.
  - intros (Hh & Hl & Hw & Hc & Ht & H5 & H6 & H13 & Hj).
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj1 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj1 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj1 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H5|].
    split; [exact H6|].
    split; [exact H13|].
    exact Hj.
  - intros (Hh & Hl & Hw & Hc & Ht & H5 & H6 & H13 & Hj).
    split; [exact Hh|].
    split; [exact Hl|].
    split; [exact (proj2 (MemP_wfN_256 (lp_mem L)) Hw)|].
    split; [exact (proj2 (CodeOKmN_iff 256 (lp_mem L)) Hc)|].
    split; [exact (proj2 (TableRowInvN_iff 256 (lp_mem L) j Hj) Ht)|].
    split; [exact H5|].
    split; [exact H6|].
    split; [exact H13|].
    exact Hj.
Qed.

Lemma ScanG_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 4 _ 1) by lia.
  rewrite (lget_regN_lset_word_eq _ 1 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 4) by lia.
  rewrite (lget_regN_lset_word_eq _ 4 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 7 = r7.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 7) by lia.
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Lemma ScanG_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 9 = r9.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (try (repeat rewrite lset_word_length); rewrite (SGIN_len tn L j H); lia).
  reflexivity.
Qed.

Print Assumptions ScanGInvN_256.
Print Assumptions ScanG_regN1N.

(** ** Stages ScanG1-ScanG4

    These stages only shuffle registers, so the underlying [ScanG*]
    functions are reused as they are; only the lemmas that consume
    [ScanGInv] need an [N] copy. *)

Lemma ScanG1_decodeN :
  forall tn L st s j r7 r9 pc, pc < 99 -> CodeOKmN tn (lp_mem L) ->
    decode_word_p (mem_getN tn (lp_mem (ScanG1 L st s j r7 r9)) pc) =
    nth_error fixture_prog_full pc.
Proof. intros. rewrite ScanG1_mem. apply H0. exact H. Qed.

Lemma ScanG1_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (ScanG1 L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat j) (lget_regN (lp_reg L) 6))
      (N.ltb (N.of_nat j) (lget_regN (lp_reg L) 6)).
Proof.
  intros. unfold ScanG1. rewrite lp_exec_cmp_k.
  rewrite (ScanG_regN8N tn L st s j r7 r9 H).
  rewrite (ScanG_regN_of_L L st s j r7 r9 6 ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma ScanG1_k_lt184N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> lp_k (ScanG1 L st s j r7 r9) = 1.
Proof.
  intros. rewrite (ScanG1_kN tn L st s j r7 r9 H).
  rewrite (SGIN_reg6 tn L j H).
  assert (Hlt : N.ltb (N.of_nat j) (N.of_nat 184) = true).
  { apply N.ltb_lt. apply N_lt_of_to_nat_lt.
    rewrite Nat2N.id, Nat2N.id. exact (SGIN_j tn L j H). }
  rewrite Hlt.
  assert (Heq : N.eqb (N.of_nat j) (N.of_nat 184) = false).
  { apply N.eqb_neq. intro E.
    apply (f_equal N.to_nat) in E.
    rewrite Nat2N.id, Nat2N.id in E.
    pose proof (SGIN_j tn L j H). lia. }
  rewrite Heq. reflexivity.
Qed.

Lemma ScanG2_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_pc (lp_exec (ScanG1 L st s j r7 r9) (pJMP pGE 81)) = 49.
Proof.
  intros. rewrite lp_exec_jmp_pc.
  rewrite (ScanG1_pc L st s j r7 r9).
  rewrite (ScanG1_k_lt184N tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG2_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG2 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN8N tn L st s j r7 r9 H).
Qed.

Lemma ScanG2_regN5N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG2 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 5 ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
Qed.

Lemma ScanG3_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_pc (ScanG3 L st s j r7 r9) = 50.
Proof.
  intros. unfold ScanG3. rewrite lp_exec_shl_pc, (ScanG2_pcN tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG3_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 8) by lia.
  apply (ScanG2_regN8N tn L st s j r7 r9 H).
Qed.

Lemma ScanG3_regN5N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 5) by lia.
  apply (ScanG2_regN5N tn L st s j r7 r9 H).
Qed.

Lemma ScanG3_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 7 =
    shl32N (N.of_nat j) 3.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_eq (ScanG2 L st s j r7 r9) 7 8 3)
    by (rewrite (ScanG2_length L st s j r7 r9 (SGIN_len tn L j H)); lia).
  rewrite (ScanG2_regN8N tn L st s j r7 r9 H). reflexivity.
Qed.

Lemma ScanG4_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_pc (ScanG4 L st s j r7 r9) = 51.
Proof.
  intros. unfold ScanG4. rewrite lp_exec_add_pc, (ScanG3_pcN tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG4_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 8) by lia.
  apply (ScanG3_regN8N tn L st s j r7 r9 H).
Qed.

Lemma ScanG4_regN5N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 5) by lia.
  apply (ScanG3_regN5N tn L st s j r7 r9 H).
Qed.

Lemma ScanG4_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_eq (ScanG3 L st s j r7 r9) 7 7 5)
    by (rewrite (ScanG3_length L st s j r7 r9 (SGIN_len tn L j H)); lia).
  rewrite (ScanG3_regN7N tn L st s j r7 r9 H).
  rewrite (ScanG3_regN5N tn L st s j r7 r9 H).
  rewrite (SGIN_reg5 tn L j H). reflexivity.
Qed.

Lemma ScanG4_reg7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (ScanG4_regN7N tn L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGIN_j tn L j H).
Qed.

Print Assumptions ScanG4_reg7N.
