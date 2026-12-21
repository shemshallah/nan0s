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
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralExecN
  MinskyNaN16LiteralActionPreludeN MinskyNaN16LiteralScanGeneric.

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
    lp_pc (ScanG2 L st s j r7 r9) = 49.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_pc.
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

(** ** Stages ScanG5-ScanG9

    [ScanG5N] is the first stage that reads memory ([pLD 9 7 0] at the
    table row); the later stages inherit its memory through the state. *)

Definition ScanG5N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG4 L st s j r7 r9) (pLD 9 7 0).
Definition ScanG6N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG5N tn L st s j r7 r9) (pCMP 9 1).
Definition ScanG7N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG6N tn L st s j r7 r9) (pJMP pNE 79).
Definition ScanG8N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG7N tn L st s j r7 r9) (pADD 8 8 13).
Definition ScanG9N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG8N tn L st s j r7 r9) (pJMP pALWAYS 47).

Lemma ScanG5_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_pc (ScanG5N tn L st s j r7 r9) = 52.
Proof.
  intros. unfold ScanG5N.
  rewrite lp_execN_ld_pc, (ScanG4_pcN tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG5_haltedN :
  forall tn L st s j r7 r9, lp_halted (ScanG5N tn L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG5N. rewrite lp_execN_ld_halted.
  apply ScanG4_halted.
Qed.

Lemma ScanG5_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG5N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG5N. rewrite lp_execN_reg_length.
  apply ScanG4_length. exact H.
Qed.

Lemma ScanG5_memN :
  forall tn L st s j r7 r9, lp_mem (ScanG5N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG5N. rewrite literal_lp_memN_pLD, ScanG4_mem.
  reflexivity.
Qed.

Lemma ScanG5_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG5N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG5N.
  rewrite (lp_execN_ld_regN_neq tn (ScanG4 L st s j r7 r9) 9 7 0 1) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq (ScanG3 L st s j r7 r9) 7 7 5 1) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq (ScanG2 L st s j r7 r9) 7 8 3 1) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN1N tn L st s j r7 r9 H).
Qed.

Lemma ScanG5_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG5N tn L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros tn L st s j r7 r9 H. unfold ScanG5N.
  rewrite (lp_execN_ld_regN_eq tn (ScanG4 L st s j r7 r9) 9 7 0)
    by (rewrite (ScanG4_length L st s j r7 r9 (SGIN_len tn L j H)); lia).
  change (word_payload
    (mem_getN tn (lp_mem (ScanG4 L st s j r7 r9))
      (lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 + 0)) =
    N.of_nat (j / 8)).
  replace (lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 + 0)
    with (j * 8 + 104) by (rewrite (ScanG4_reg7N tn L st s j r7 r9 H); lia).
  replace (j * 8 + 104)
    with (fixture_table_base + 8 * j + 0) by (unfold fixture_table_base; lia).
  rewrite (ScanG4_mem L st s j r7 r9).
  rewrite (SGIN_table tn L j H 0 ltac:(lia)).
  rewrite (fixture_table_state_field j (SGIN_j tn L j H)).
  reflexivity.
Qed.

Lemma ScanG6_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_pc (ScanG6N tn L st s j r7 r9) = 53.
Proof.
  intros. unfold ScanG6N. rewrite lp_execN_cmp_pc, (ScanG5_pcN tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG6_haltedN :
  forall tn L st s j r7 r9, lp_halted (ScanG6N tn L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG6N. rewrite lp_execN_cmp_halted. apply ScanG5_haltedN.
Qed.

Lemma ScanG6_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG6N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG6N. rewrite lp_execN_reg_length.
  apply ScanG5_lengthN. exact H.
Qed.

Lemma ScanG6_memN :
  forall tn L st s j r7 r9, lp_mem (ScanG6N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG6N. rewrite literal_lp_memN_pCMP, ScanG5_memN.
  reflexivity.
Qed.

Lemma ScanG6_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (ScanG6N tn L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j / 8)) (N.of_nat st))
      (N.ltb (N.of_nat (j / 8)) (N.of_nat st)).
Proof.
  intros. unfold ScanG6N. rewrite lp_execN_cmp_k.
  rewrite (ScanG5_regN9N tn L st s j r7 r9 H).
  rewrite (ScanG5_regN1N tn L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG6_k_eqN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_k (ScanG6N tn L st s j r7 r9) = 2.
Proof.
  intros. rewrite (ScanG6_kN tn L st s j r7 r9 H).
  rewrite H0. rewrite N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma ScanG7_pc_eqN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_pc (ScanG7N tn L st s j r7 r9) = 54.
Proof.
  intros. unfold ScanG7N.
  rewrite lp_execN_jmp_pc, (ScanG6_pcN tn L st s j r7 r9 H).
  rewrite (ScanG6_k_eqN tn L st s j r7 r9 H H0). reflexivity.
Qed.

Lemma ScanG7_pc_neqN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_pc (ScanG7N tn L st s j r7 r9) = 79.
Proof.
  intros. unfold ScanG7N.
  rewrite lp_execN_jmp_pc, (ScanG6_pcN tn L st s j r7 r9 H).
  rewrite (ScanG6_kN tn L st s j r7 r9 H).
  assert (Heqb : N.eqb (N.of_nat (j / 8)) (N.of_nat st) = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E. rewrite Nat2N.id, Nat2N.id in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)); reflexivity.
Qed.

Lemma ScanG7_haltedN :
  forall tn L st s j r7 r9, lp_halted (ScanG7N tn L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_halted. apply ScanG6_haltedN.
Qed.

Lemma ScanG7_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG7N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_reg_length.
  apply ScanG6_lengthN. exact H.
Qed.

Lemma ScanG7_memN :
  forall tn L st s j r7 r9, lp_mem (ScanG7N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG7N. rewrite literal_lp_memN_pJMP, ScanG6_memN.
  reflexivity.
Qed.

Lemma ScanG7_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  unfold ScanG5N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 0 8) by lia.
  apply (ScanG4_regN8N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  unfold ScanG5N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 0 7) by lia.
  apply (ScanG4_regN7N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  apply (ScanG5_regN9N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN13N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 13 = N.of_nat 1.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  unfold ScanG5N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 0 13) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq _ 7 7 5 13) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq _ 7 8 3 13) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  rewrite (ScanG_regN_of_L L st s j r7 r9 13
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  apply (SGIN_reg13 tn L j H).
Qed.

Lemma ScanG8_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_pc (ScanG8N tn L st s j r7 r9) = 80.
Proof.
  intros. unfold ScanG8N. rewrite lp_execN_add_pc.
  rewrite (ScanG7_pc_neqN tn L st s j r7 r9 H H0). reflexivity.
Qed.

Lemma ScanG8_haltedN :
  forall tn L st s j r7 r9, lp_halted (ScanG8N tn L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG8N. rewrite lp_execN_add_halted. apply ScanG7_haltedN.
Qed.

Lemma ScanG8_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG8N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG8N. rewrite lp_execN_reg_length.
  apply ScanG7_lengthN. exact H.
Qed.

Lemma ScanG8_memN :
  forall tn L st s j r7 r9, lp_mem (ScanG8N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG8N. rewrite literal_lp_memN_pADD, ScanG7_memN.
  reflexivity.
Qed.

Lemma ScanG8_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG8N tn L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanG8N.
  rewrite (lp_execN_add_regN_eq tn (ScanG7N tn L st s j r7 r9) 8 8 13)
    by (rewrite (ScanG7_lengthN tn L st s j r7 r9 (SGIN_len tn L j H)); lia).
  rewrite (ScanG7_regN8N tn L st s j r7 r9 H).
  rewrite (ScanG7_regN13N tn L st s j r7 r9 H).
  apply (scan_mod32N_succ_184 j (SGIN_j tn L j H)).
Qed.

Lemma ScanG9_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_pc (ScanG9N tn L st s j r7 r9) = 47.
Proof.
  intros. unfold ScanG9N.
  rewrite lp_execN_jmp_pc, (ScanG8_pcN tn L st s j r7 r9 H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (ScanG8N tn L st s j r7 r9))).
  - reflexivity.
  - unfold ScanG8N. rewrite lp_execN_add_k. apply pack_k_lt4.
Qed.

Lemma ScanG9_haltedN :
  forall tn L st s j r7 r9, lp_halted (ScanG9N tn L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_halted. apply ScanG8_haltedN.
Qed.

Lemma ScanG9_memN :
  forall tn L st s j r7 r9, lp_mem (ScanG9N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG9N. rewrite literal_lp_memN_pJMP, ScanG8_memN.
  reflexivity.
Qed.

Lemma ScanG8_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG8N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG8N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 7) by lia.
  apply (ScanG7_regN7N tn L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG8N tn L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG8N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 9) by lia.
  apply (ScanG7_regN9N tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG9N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_reg_length.
  apply ScanG8_lengthN. exact H.
Qed.

Lemma ScanG9_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_regN.
  apply (ScanG8_regN8N tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_regN.
  apply (ScanG8_regN7N tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN7_eq_G7N :
  forall tn L st s j r7 r9,
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 7 =
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7.
Proof.
  intros. unfold ScanG9N, ScanG8N.
  rewrite lp_execN_jmp_regN, (lp_execN_add_regN_neq tn _ 8 8 13 7) by lia.
  reflexivity.
Qed.

Lemma ScanG9_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_regN.
  apply (ScanG8_regN9N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  apply (ScanG5_regN1N tn L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG8N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG8N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 1) by lia.
  apply (ScanG7_regN1N tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_regN.
  apply (ScanG8_regN1N tn L st s j r7 r9 H).
Qed.

Lemma ScanG5_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG5N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG5N.
  rewrite (lp_execN_ld_regN_neq tn (ScanG4 L st s j r7 r9) 9 7 0 4) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq (ScanG3 L st s j r7 r9) 7 7 5 4) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq (ScanG2 L st s j r7 r9) 7 8 3 4) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN4N tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG7N. rewrite lp_execN_jmp_regN.
  unfold ScanG6N. rewrite lp_execN_cmp_regN.
  apply (ScanG5_regN4N tn L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG8N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG8N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 4) by lia.
  apply (ScanG7_regN4N tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_regN.
  apply (ScanG8_regN4N tn L st s j r7 r9 H).
Qed.

Lemma ScanG8_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (ScanG8N tn L st s j r7 r9) = 0.
Proof.
  intros. unfold ScanG8N. rewrite lp_execN_add_k.
  rewrite (ScanG7_regN8N tn L st s j r7 r9 H).
  rewrite (ScanG7_regN13N tn L st s j r7 r9 H).
  apply (scan_add_k_zero_184 j (SGIN_j tn L j H)).
Qed.

Lemma ScanG9_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (ScanG9N tn L st s j r7 r9) = 0.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_k.
  apply (ScanG8_kN tn L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN_of_LN :
  forall tn L st s j r7 r9 i,
    ScanGInvN tn L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (ScanG9N tn L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold ScanG9N, ScanG8N, ScanG7N, ScanG6N, ScanG5N,
    ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_execN_jmp_regN, lp_execN_add_regN_neq by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite lp_execN_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

Lemma ScanG8_outN :
  forall tn L st s j r7 r9, lp_out (ScanG8N tn L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold ScanG8N, ScanG7N, ScanG6N, ScanG5N,
    ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_execN_add_out, lp_execN_jmp_out, lp_execN_cmp_out,
    lp_execN_ld_out, lp_exec_add_out, lp_exec_shl_out,
    lp_exec_jmp_out, lp_exec_cmp_out.
  apply ScanG_out.
Qed.

Lemma ScanG9_outN :
  forall tn L st s j r7 r9, lp_out (ScanG9N tn L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold ScanG9N. rewrite lp_execN_jmp_out. apply ScanG8_outN.
Qed.

Lemma ScanG9_eq_ScanG_succN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st -> j + 1 < 184 ->
    ScanG9N tn L st s j r7 r9 =
    ScanG L st s (j + 1)
      (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7)
      (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 9).
Proof.
  intros tn L st s j r7 r9 H Hne Hj1.
  apply lp_state_eq.
  - rewrite (ScanG9_pcN tn L st s j r7 r9 H Hne). rewrite ScanG_pc. reflexivity.
  - apply reg_ext.
    + rewrite (ScanG9_lengthN tn L st s j r7 r9 (SGIN_len tn L j H)).
      rewrite (ScanG_length L st s (j+1)
        (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7)
        (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 9)
        (SGIN_len tn L j H)).
      reflexivity.
    + intro i.
      destruct (Nat.eq_dec i 1) as [-> | Hi1].
      * rewrite (ScanG9_regN1N tn L st s j r7 r9 H).
        rewrite (ScanG_regN1_len L st s (j+1) _ _ (SGIN_len tn L j H)).
        reflexivity.
      * destruct (Nat.eq_dec i 4) as [-> | Hi4].
        -- rewrite (ScanG9_regN4N tn L st s j r7 r9 H).
           rewrite (ScanG_regN4_len L st s (j+1) _ _ (SGIN_len tn L j H)).
           reflexivity.
        -- destruct (Nat.eq_dec i 8) as [-> | Hi8].
           ++ rewrite (ScanG9_regN8N tn L st s j r7 r9 H).
              rewrite (ScanG_regN8_len L st s (j+1) _ _ (SGIN_len tn L j H)).
              reflexivity.
           ++ destruct (Nat.eq_dec i 7) as [-> | Hi7].
              ** rewrite (ScanG9_regN7_eq_G7N tn L st s j r7 r9).
                 rewrite (ScanG_regN7_len L st s (j+1) _ _ (SGIN_len tn L j H)).
                 reflexivity.
              ** destruct (Nat.eq_dec i 9) as [-> | Hi9].
                 --- rewrite (ScanG9_regN9N tn L st s j r7 r9 H).
                     rewrite (ScanG_regN9_len L st s (j+1) _ _ (SGIN_len tn L j H)).
                     rewrite (ScanG7_regN9N tn L st s j r7 r9 H).
                     reflexivity.
                 --- rewrite (ScanG9_regN_of_LN tn L st s j r7 r9 i H
                       Hi1 Hi4 Hi8 Hi7 Hi9).
                     symmetry.
                     apply (ScanG_regN_of_L L st s (j+1)
                       (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7)
                       (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 9)
                       i Hi1 Hi4 Hi8 Hi7 Hi9).
  - rewrite (ScanG9_memN tn L st s j r7 r9). rewrite ScanG_mem. reflexivity.
  - rewrite (ScanG9_kN tn L st s j r7 r9 H). symmetry. apply ScanG_k.
  - rewrite (ScanG9_haltedN tn L st s j r7 r9). symmetry. apply ScanG_halted.
  - rewrite (ScanG9_outN tn L st s j r7 r9). symmetry. apply ScanG_out.
Qed.

(** ** Step identities *)

Lemma ScanG1_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG L st s j r7 r9) = ScanG1 L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG1.
  rewrite ScanG_pc, ScanG_mem, (SGIN_code tn L j H 47 ltac:(lia)).
  reflexivity.
Qed.

Lemma ScanG2_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG1 L st s j r7 r9) = ScanG2 L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG2.
  rewrite (ScanG1_pc L st s j r7 r9), (ScanG1_mem L st s j r7 r9).
  rewrite (SGIN_code tn L j H 48 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG3_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG2 L st s j r7 r9) = ScanG3 L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG3.
  rewrite (ScanG2_pcN tn L st s j r7 r9 H), (ScanG2_mem L st s j r7 r9).
  rewrite (SGIN_code tn L j H 49 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG4_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG3 L st s j r7 r9) = ScanG4 L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG4.
  rewrite (ScanG3_pcN tn L st s j r7 r9 H), (ScanG3_mem L st s j r7 r9).
  rewrite (SGIN_code tn L j H 50 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG5_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG4 L st s j r7 r9) = ScanG5N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG5N.
  rewrite (ScanG4_pcN tn L st s j r7 r9 H), (ScanG4_mem L st s j r7 r9).
  rewrite (SGIN_code tn L j H 51 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG6_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG5N tn L st s j r7 r9) = ScanG6N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG6N.
  rewrite (ScanG5_pcN tn L st s j r7 r9 H), (ScanG5_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 52 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG7_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_stepN tn (ScanG6N tn L st s j r7 r9) = ScanG7N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG7N.
  rewrite (ScanG6_pcN tn L st s j r7 r9 H), (ScanG6_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 53 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG8_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_stepN tn (ScanG7N tn L st s j r7 r9) = ScanG8N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG8N.
  rewrite (ScanG7_pc_neqN tn L st s j r7 r9 H H0), (ScanG7_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 79 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG9_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_stepN tn (ScanG8N tn L st s j r7 r9) = ScanG9N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG9N.
  rewrite (ScanG8_pcN tn L st s j r7 r9 H H0), (ScanG8_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 80 ltac:(lia)). reflexivity.
Qed.

Print Assumptions ScanG9_eq_ScanG_succN.
Print Assumptions ScanG9_stepN.

(** ** Run identities *)

Lemma ScanG_run_nine_mismatchN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_runN tn 9 (ScanG L st s j r7 r9) = ScanG9N tn L st s j r7 r9.
Proof.
  intros tn L st s j r7 r9 H Hne.
  rewrite (lp_run_succN tn 8 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  rewrite (ScanG1_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 7 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  rewrite (ScanG2_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 6 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  rewrite (ScanG3_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 5 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  rewrite (ScanG4_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 4 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  rewrite (ScanG5_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 3 (ScanG5N tn L st s j r7 r9) (ScanG5_haltedN tn L st s j r7 r9)).
  rewrite (ScanG6_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 2 (ScanG6N tn L st s j r7 r9) (ScanG6_haltedN tn L st s j r7 r9)).
  rewrite (ScanG7_stepN tn L st s j r7 r9 H Hne).
  rewrite (lp_run_succN tn 1 (ScanG7N tn L st s j r7 r9) (ScanG7_haltedN tn L st s j r7 r9)).
  rewrite (ScanG8_stepN tn L st s j r7 r9 H Hne).
  rewrite (lp_run_succN tn 0 (ScanG8N tn L st s j r7 r9) (ScanG8_haltedN tn L st s j r7 r9)).
  rewrite (ScanG9_stepN tn L st s j r7 r9 H Hne).
  reflexivity.
Qed.

Lemma ScanG1_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG L st s j r7 r9) = ScanG1 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  apply (ScanG1_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG2_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG1 L st s j r7 r9) = ScanG2 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  apply (ScanG2_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG3_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG2 L st s j r7 r9) = ScanG3 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  apply (ScanG3_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG4_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG3 L st s j r7 r9) = ScanG4 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  apply (ScanG4_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG5_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG4 L st s j r7 r9) = ScanG5N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  apply (ScanG5_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG6_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG5N tn L st s j r7 r9) = ScanG6N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG5N tn L st s j r7 r9) (ScanG5_haltedN tn L st s j r7 r9)).
  apply (ScanG6_stepN tn L st s j r7 r9 H).
Qed.

Lemma ScanG7_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_runN tn 1 (ScanG6N tn L st s j r7 r9) = ScanG7N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG6N tn L st s j r7 r9) (ScanG6_haltedN tn L st s j r7 r9)).
  apply (ScanG7_stepN tn L st s j r7 r9 H H0).
Qed.

Lemma ScanG8_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_runN tn 1 (ScanG7N tn L st s j r7 r9) = ScanG8N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG7N tn L st s j r7 r9) (ScanG7_haltedN tn L st s j r7 r9)).
  apply (ScanG8_stepN tn L st s j r7 r9 H H0).
Qed.

Lemma ScanG9_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 <> st ->
    lp_runN tn 1 (ScanG8N tn L st s j r7 r9) = ScanG9N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG8N tn L st s j r7 r9) (ScanG8_haltedN tn L st s j r7 r9)).
  apply (ScanG9_stepN tn L st s j r7 r9 H H0).
Qed.

Print Assumptions ScanG_run_nine_mismatchN.

(** ** Hit branch SG1-SG5

    When the scanned state matches, the executor reads the symbol field
    and compares it with the source symbol.  [SG1N] is again the first
    memory read of the branch. *)

Lemma ScanG7_reg7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_reg (lp_reg (ScanG7N tn L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (ScanG7_regN7N tn L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGIN_j tn L j H).
Qed.

Definition SG1N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (ScanG7N tn L st s j r7 r9) (pLD 9 7 1).
Definition SG2N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (SG1N tn L st s j r7 r9) (pCMP 9 4).
Definition SG3N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (SG2N tn L st s j r7 r9) (pJMP pNE 79).
Definition SG4N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (SG3N tn L st s j r7 r9) (pADD 8 8 13).
Definition SG5N (tn : nat) (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_execN tn (SG4N tn L st s j r7 r9) (pJMP pALWAYS 47).

Lemma SG1_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_pc (SG1N tn L st s j r7 r9) = 55.
Proof.
  intros. unfold SG1N.
  rewrite lp_execN_ld_pc, (ScanG7_pc_eqN tn L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG1_haltedN :
  forall tn L st s j r7 r9, lp_halted (SG1N tn L st s j r7 r9) = false.
Proof.
  intros. unfold SG1N. rewrite lp_execN_ld_halted. apply ScanG7_haltedN.
Qed.

Lemma SG1_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG1N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG1N. rewrite lp_execN_reg_length.
  apply ScanG7_lengthN. exact H.
Qed.

Lemma SG1_memN :
  forall tn L st s j r7 r9, lp_mem (SG1N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold SG1N. rewrite literal_lp_memN_pLD, ScanG7_memN.
  reflexivity.
Qed.

Lemma SG1_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lget_regN (lp_reg (SG1N tn L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros tn L st s j r7 r9 H Hmatch. unfold SG1N.
  rewrite (lp_execN_ld_regN_eq tn (ScanG7N tn L st s j r7 r9) 9 7 1)
    by (rewrite (ScanG7_lengthN tn L st s j r7 r9 (SGIN_len tn L j H)); lia).
  change (word_payload
    (mem_getN tn (lp_mem (ScanG7N tn L st s j r7 r9))
      (lget_reg (lp_reg (ScanG7N tn L st s j r7 r9)) 7 + 1)) =
    N.of_nat (j mod 8)).
  rewrite (ScanG7_reg7N tn L st s j r7 r9 H).
  replace (j * 8 + 104 + 1)
    with (fixture_table_base + 8 * j + 1) by (unfold fixture_table_base; lia).
  rewrite (ScanG7_memN tn L st s j r7 r9).
  rewrite (SGIN_table tn L j H 1 ltac:(lia)).
  rewrite (fixture_table_symbol_field j (SGIN_j tn L j H)).
  reflexivity.
Qed.

Lemma SG1_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lget_regN (lp_reg (SG1N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG1N.
  rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 4) by lia.
  exact (ScanG7_regN4N tn L st s j r7 r9 H).
Qed.

Lemma SG2_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_pc (SG2N tn L st s j r7 r9) = 56.
Proof.
  intros. unfold SG2N.
  rewrite lp_execN_cmp_pc, (SG1_pcN tn L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG2_haltedN :
  forall tn L st s j r7 r9, lp_halted (SG2N tn L st s j r7 r9) = false.
Proof.
  intros. unfold SG2N. rewrite lp_execN_cmp_halted. apply SG1_haltedN.
Qed.

Lemma SG2_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG2N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG2N. rewrite lp_execN_reg_length.
  apply SG1_lengthN. exact H.
Qed.

Lemma SG2_memN :
  forall tn L st s j r7 r9, lp_mem (SG2N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold SG2N. rewrite literal_lp_memN_pCMP, SG1_memN.
  reflexivity.
Qed.

Lemma SG2_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_k (SG2N tn L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j mod 8)) (N.of_nat s))
      (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)).
Proof.
  intros. unfold SG2N. rewrite lp_execN_cmp_k.
  rewrite (SG1_regN9N tn L st s j r7 r9 H H0).
  rewrite (SG1_regN4N tn L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG3_pc_eqN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 = s ->
    lp_pc (SG3N tn L st s j r7 r9) = 57.
Proof.
  intros. unfold SG3N.
  rewrite lp_execN_jmp_pc, (SG2_pcN tn L st s j r7 r9 H H0).
  rewrite (SG2_kN tn L st s j r7 r9 H H0).
  rewrite H1, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma SG3_pc_neqN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG3N tn L st s j r7 r9) = 79.
Proof.
  intros. unfold SG3N.
  rewrite lp_execN_jmp_pc, (SG2_pcN tn L st s j r7 r9 H H0).
  rewrite (SG2_kN tn L st s j r7 r9 H H0).
  assert (Heqb : N.eqb (N.of_nat (j mod 8)) (N.of_nat s) = false).
  { apply N.eqb_neq. intro E. apply H1.
    apply (f_equal N.to_nat) in E. rewrite Nat2N.id, Nat2N.id in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)); reflexivity.
Qed.

Lemma SG3_haltedN :
  forall tn L st s j r7 r9, lp_halted (SG3N tn L st s j r7 r9) = false.
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_halted. apply SG2_haltedN.
Qed.

Lemma SG3_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG3N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG3N. rewrite lp_execN_reg_length.
  apply SG2_lengthN. exact H.
Qed.

Lemma SG3_memN :
  forall tn L st s j r7 r9, lp_mem (SG3N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold SG3N. rewrite literal_lp_memN_pJMP, SG2_memN.
  reflexivity.
Qed.

Lemma SG3_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  unfold SG1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 8) by lia.
  apply (ScanG7_regN8N tn L st s j r7 r9 H).
Qed.

Lemma SG3_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  unfold SG1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 7) by lia.
  apply (ScanG7_regN7N tn L st s j r7 r9 H).
Qed.

Lemma SG3_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  apply (SG1_regN9N tn L st s j r7 r9 H H0).
Qed.

Lemma SG3_regN13N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 13 = N.of_nat 1.
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  unfold SG1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 13) by lia.
  apply (ScanG7_regN13N tn L st s j r7 r9 H).
Qed.

Lemma SG4_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG4N tn L st s j r7 r9) = 80.
Proof.
  intros. unfold SG4N. rewrite lp_execN_add_pc.
  rewrite (SG3_pc_neqN tn L st s j r7 r9 H H0 H1). reflexivity.
Qed.

Lemma SG4_haltedN :
  forall tn L st s j r7 r9, lp_halted (SG4N tn L st s j r7 r9) = false.
Proof.
  intros. unfold SG4N. rewrite lp_execN_add_halted. apply SG3_haltedN.
Qed.

Lemma SG4_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG4N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG4N. rewrite lp_execN_reg_length.
  apply SG3_lengthN. exact H.
Qed.

Lemma SG4_memN :
  forall tn L st s j r7 r9, lp_mem (SG4N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold SG4N. rewrite literal_lp_memN_pADD, SG3_memN.
  reflexivity.
Qed.

Lemma SG4_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG4N tn L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold SG4N.
  rewrite (lp_execN_add_regN_eq tn (SG3N tn L st s j r7 r9) 8 8 13)
    by (rewrite (SG3_lengthN tn L st s j r7 r9 (SGIN_len tn L j H)); lia).
  rewrite (SG3_regN8N tn L st s j r7 r9 H).
  rewrite (SG3_regN13N tn L st s j r7 r9 H).
  apply (scan_mod32N_succ_184 j (SGIN_j tn L j H)).
Qed.

Lemma SG5_pcN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG5N tn L st s j r7 r9) = 47.
Proof.
  intros. unfold SG5N.
  rewrite lp_execN_jmp_pc, (SG4_pcN tn L st s j r7 r9 H H0 H1).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (SG4N tn L st s j r7 r9))).
  - reflexivity.
  - unfold SG4N. rewrite lp_execN_add_k. apply pack_k_lt4.
Qed.

Lemma SG3_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  unfold SG1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 1) by lia.
  apply (ScanG7_regN1N tn L st s j r7 r9 H).
Qed.

Lemma SG3_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG3N. rewrite lp_execN_jmp_regN.
  unfold SG2N. rewrite lp_execN_cmp_regN.
  unfold SG1N. rewrite (lp_execN_ld_regN_neq tn _ 9 7 1 4) by lia.
  apply (ScanG7_regN4N tn L st s j r7 r9 H).
Qed.

Lemma SG4_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG4N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG4N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 7) by lia.
  apply (SG3_regN7N tn L st s j r7 r9 H).
Qed.

Lemma SG4_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lget_regN (lp_reg (SG4N tn L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG4N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 9) by lia.
  apply (SG3_regN9N tn L st s j r7 r9 H H0).
Qed.

Lemma SG4_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG4N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG4N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 1) by lia.
  apply (SG3_regN1N tn L st s j r7 r9 H).
Qed.

Lemma SG4_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG4N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG4N.
  rewrite (lp_execN_add_regN_neq tn _ 8 8 13 4) by lia.
  apply (SG3_regN4N tn L st s j r7 r9 H).
Qed.

Lemma SG4_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (SG4N tn L st s j r7 r9) = 0.
Proof.
  intros. unfold SG4N. rewrite lp_execN_add_k.
  rewrite (SG3_regN8N tn L st s j r7 r9 H).
  rewrite (SG3_regN13N tn L st s j r7 r9 H).
  apply (scan_add_k_zero_184 j (SGIN_j tn L j H)).
Qed.

Lemma SG4_length'N :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG4N tn L st s j r7 r9)) = 16.
Proof. intros. exact (SG4_lengthN tn L st s j r7 r9 H). Qed.

Lemma SG5_haltedN :
  forall tn L st s j r7 r9, lp_halted (SG5N tn L st s j r7 r9) = false.
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_halted. apply SG4_haltedN.
Qed.

Lemma SG5_lengthN :
  forall tn L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG5N tn L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG5N. rewrite lp_execN_reg_length.
  apply SG4_lengthN. exact H.
Qed.

Lemma SG5_memN :
  forall tn L st s j r7 r9, lp_mem (SG5N tn L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold SG5N. rewrite literal_lp_memN_pJMP, SG4_memN.
  reflexivity.
Qed.

Lemma SG5_regN8N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_regN.
  apply (SG4_regN8N tn L st s j r7 r9 H).
Qed.

Lemma SG5_regN7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_regN.
  apply (SG4_regN7N tn L st s j r7 r9 H).
Qed.

Lemma SG5_regN9N :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_regN.
  apply (SG4_regN9N tn L st s j r7 r9 H H0).
Qed.

Lemma SG5_regN1N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_regN.
  apply (SG4_regN1N tn L st s j r7 r9 H).
Qed.

Lemma SG5_regN4N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_regN.
  apply (SG4_regN4N tn L st s j r7 r9 H).
Qed.

Lemma SG5_kN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_k (SG5N tn L st s j r7 r9) = 0.
Proof.
  intros. unfold SG5N. rewrite lp_execN_jmp_k.
  apply (SG4_kN tn L st s j r7 r9 H).
Qed.

Lemma SG5_outN :
  forall tn L st s j r7 r9, lp_out (SG5N tn L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold SG5N, SG4N, SG3N, SG2N, SG1N,
    ScanG7N, ScanG6N, ScanG5N, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_execN_jmp_out, lp_execN_add_out, lp_execN_jmp_out,
    lp_execN_cmp_out, lp_execN_ld_out,
    lp_execN_jmp_out, lp_execN_cmp_out, lp_execN_ld_out,
    lp_exec_add_out, lp_exec_shl_out, lp_exec_jmp_out,
    lp_exec_cmp_out.
  apply ScanG_out.
Qed.

Lemma SG5_regN7_eq_SG3N :
  forall tn L st s j r7 r9,
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) 7 =
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7.
Proof.
  intros. unfold SG5N, SG4N.
  rewrite lp_execN_jmp_regN, (lp_execN_add_regN_neq tn _ 8 8 13 7) by lia.
  reflexivity.
Qed.

Lemma SG5_regN_of_LN :
  forall tn L st s j r7 r9 i,
    ScanGInvN tn L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (SG5N tn L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold SG5N, SG4N, SG3N, SG2N, SG1N,
    ScanG7N, ScanG6N, ScanG5N, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_execN_jmp_regN, lp_execN_add_regN_neq by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite lp_execN_ld_regN_neq by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite lp_execN_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

Lemma SG5_eq_ScanG_succN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    j + 1 < 184 ->
    SG5N tn L st s j r7 r9 =
    ScanG L st s (j + 1)
      (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7)
      (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 9).
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne Hj1.
  apply lp_state_eq.
  - rewrite (SG5_pcN tn L st s j r7 r9 H Hmatch Hne). rewrite ScanG_pc. reflexivity.
  - apply reg_ext.
    + rewrite (SG5_lengthN tn L st s j r7 r9 (SGIN_len tn L j H)).
      rewrite (ScanG_length L st s (j+1)
        (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7)
        (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 9)
        (SGIN_len tn L j H)).
      reflexivity.
    + intro i.
      destruct (Nat.eq_dec i 1) as [-> | Hi1].
      * rewrite (SG5_regN1N tn L st s j r7 r9 H).
        rewrite (ScanG_regN1_len L st s (j+1) _ _ (SGIN_len tn L j H)).
        reflexivity.
      * destruct (Nat.eq_dec i 4) as [-> | Hi4].
        -- rewrite (SG5_regN4N tn L st s j r7 r9 H).
           rewrite (ScanG_regN4_len L st s (j+1) _ _ (SGIN_len tn L j H)).
           reflexivity.
        -- destruct (Nat.eq_dec i 8) as [-> | Hi8].
           ++ rewrite (SG5_regN8N tn L st s j r7 r9 H).
              rewrite (ScanG_regN8_len L st s (j+1) _ _ (SGIN_len tn L j H)).
              reflexivity.
           ++ destruct (Nat.eq_dec i 7) as [-> | Hi7].
              ** rewrite (SG5_regN7_eq_SG3N tn L st s j r7 r9).
                 rewrite (ScanG_regN7_len L st s (j+1) _ _ (SGIN_len tn L j H)).
                 reflexivity.
              ** destruct (Nat.eq_dec i 9) as [-> | Hi9].
                 --- rewrite (SG5_regN9N tn L st s j r7 r9 H Hmatch).
                     rewrite (ScanG_regN9_len L st s (j+1) _ _ (SGIN_len tn L j H)).
                     rewrite (SG3_regN9N tn L st s j r7 r9 H Hmatch).
                     reflexivity.
                 --- rewrite (SG5_regN_of_LN tn L st s j r7 r9 i H
                       Hi1 Hi4 Hi8 Hi7 Hi9).
                     symmetry.
                     apply (ScanG_regN_of_L L st s (j+1)
                       (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7)
                       (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 9)
                       i Hi1 Hi4 Hi8 Hi7 Hi9).
  - rewrite (SG5_memN tn L st s j r7 r9). rewrite ScanG_mem. reflexivity.
  - rewrite (SG5_kN tn L st s j r7 r9 H). symmetry. apply ScanG_k.
  - rewrite (SG5_haltedN tn L st s j r7 r9). symmetry. apply ScanG_halted.
  - rewrite (SG5_outN tn L st s j r7 r9). symmetry. apply ScanG_out.
Qed.

Print Assumptions SG5_eq_ScanG_succN.

(** ** Scan loop *)

Lemma ScanGInv_of_allN :
  forall tn L j0 j, ScanGInvN tn L j0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    j < 184 -> ScanGInvN tn L j.
Proof.
  intros tn L j0 j H Hall Hj.
  destruct H as [Hh [Hlen [Hwf [Hcode [_ [H5 [H6 [H13 _]]]]]]]].
  unfold ScanGInvN.
  split; [exact Hh|].
  split; [exact Hlen|].
  split; [exact Hwf|].
  split; [exact Hcode|].
  split; [exact (Hall j Hj)|].
  split; [exact H5|].
  split; [exact H6|].
  split; [exact H13|].
  exact Hj.
Qed.

Lemma ScanG_cycle_run_mismatchN :
  forall tn L st s j r7 r9,
    ScanGInvN tn L j -> j / 8 <> st -> j + 1 < 184 ->
    exists r7' r9',
      lp_runN tn 9 (ScanG L st s j r7 r9) = ScanG L st s (j + 1) r7' r9'.
Proof.
  intros tn L st s j r7 r9 H Hne Hj.
  exists (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 7),
         (lget_regN (lp_reg (ScanG7N tn L st s j r7 r9)) 9).
  rewrite (ScanG_run_nine_mismatchN tn L st s j r7 r9 H Hne).
  apply (ScanG9_eq_ScanG_succN tn L st s j r7 r9 H Hne Hj).
Qed.

Lemma ScanG_skip_mismatch_runN :
  forall tn n L st s j r7 r9,
    j + n < 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    ScanGInvN tn L j ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    exists r7' r9',
      lp_runN tn (9 * n) (ScanG L st s j r7 r9) =
      ScanG L st s (j + n) r7' r9'.
Proof.
  induction n as [|n IH]; intros L st s j r7 r9 Hbound Hmis Hinv Hall.
  - exists r7, r9. cbn. rewrite Nat.add_0_r. reflexivity.
  - assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    assert (Hj1 : j + 1 < 184) by lia.
    destruct (ScanG_cycle_run_mismatchN tn L st s j r7 r9 Hinv Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hle : j + 1 + n < 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    assert (Hinv1 : ScanGInvN tn L (j + 1))
      by (apply (ScanGInv_of_allN tn L j (j + 1)); [exact Hinv|exact Hall|lia]).
    destruct (IH L st s (j + 1) r7' r9' Hle Hmis' Hinv1 Hall)
      as [r7'' [r9'' Hrun']].
    exists r7'', r9''.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    rewrite (lp_run_addN tn 9 (9 * n) (ScanG L st s j r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st s (j + 1) r7' r9'). }
    rewrite Hrun, Hrun'.
    replace (j + S n) with (j + 1 + n) by lia. reflexivity.
Qed.

Print Assumptions ScanG_skip_mismatch_runN.

(** ** SG run identities and the search composition *)

Lemma ScanG7_step_anyN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_stepN tn (ScanG6N tn L st s j r7 r9) = ScanG7N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, ScanG7N.
  rewrite (ScanG6_pcN tn L st s j r7 r9 H), (ScanG6_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 53 ltac:(lia)). reflexivity.
Qed.

Lemma SG1_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_stepN tn (ScanG7N tn L st s j r7 r9) = SG1N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, SG1N.
  rewrite (ScanG7_pc_eqN tn L st s j r7 r9 H H0), (ScanG7_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 54 ltac:(lia)). reflexivity.
Qed.

Lemma SG2_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_stepN tn (SG1N tn L st s j r7 r9) = SG2N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, SG2N.
  rewrite (SG1_pcN tn L st s j r7 r9 H H0), (SG1_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 55 ltac:(lia)). reflexivity.
Qed.

Lemma SG3_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_stepN tn (SG2N tn L st s j r7 r9) = SG3N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, SG3N.
  rewrite (SG2_pcN tn L st s j r7 r9 H H0), (SG2_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 56 ltac:(lia)). reflexivity.
Qed.

Lemma SG1_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_runN tn 1 (ScanG7N tn L st s j r7 r9) = SG1N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG7N tn L st s j r7 r9) (ScanG7_haltedN tn L st s j r7 r9)).
  apply (SG1_stepN tn L st s j r7 r9 H H0).
Qed.

Lemma SG2_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_runN tn 1 (SG1N tn L st s j r7 r9) = SG2N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (SG1N tn L st s j r7 r9) (SG1_haltedN tn L st s j r7 r9)).
  apply (SG2_stepN tn L st s j r7 r9 H H0).
Qed.

Lemma SG3_runN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_runN tn 1 (SG2N tn L st s j r7 r9) = SG3N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (SG2N tn L st s j r7 r9) (SG2_haltedN tn L st s j r7 r9)).
  apply (SG3_stepN tn L st s j r7 r9 H H0).
Qed.

Lemma SG_run_tenN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st ->
    lp_runN tn 10 (ScanG L st s j r7 r9) = SG3N tn L st s j r7 r9.
Proof.
  intros tn L st s j r7 r9 H Hmatch.
  rewrite (lp_run_succN tn 9 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  rewrite (ScanG1_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 8 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  rewrite (ScanG2_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 7 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  rewrite (ScanG3_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 6 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  rewrite (ScanG4_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 5 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  rewrite (ScanG5_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 4 (ScanG5N tn L st s j r7 r9) (ScanG5_haltedN tn L st s j r7 r9)).
  rewrite (ScanG6_stepN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 3 (ScanG6N tn L st s j r7 r9) (ScanG6_haltedN tn L st s j r7 r9)).
  rewrite (ScanG7_step_anyN tn L st s j r7 r9 H).
  rewrite (lp_run_succN tn 2 (ScanG7N tn L st s j r7 r9) (ScanG7_haltedN tn L st s j r7 r9)).
  rewrite (SG1_stepN tn L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succN tn 1 (SG1N tn L st s j r7 r9) (SG1_haltedN tn L st s j r7 r9)).
  rewrite (SG2_stepN tn L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succN tn 0 (SG2N tn L st s j r7 r9) (SG2_haltedN tn L st s j r7 r9)).
  rewrite (SG3_stepN tn L st s j r7 r9 H Hmatch).
  reflexivity.
Qed.

Lemma SG4_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_stepN tn (SG3N tn L st s j r7 r9) = SG4N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, SG4N.
  rewrite (SG3_pc_neqN tn L st s j r7 r9 H H0 H1), (SG3_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 79 ltac:(lia)). reflexivity.
Qed.

Lemma SG5_stepN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_stepN tn (SG4N tn L st s j r7 r9) = SG5N tn L st s j r7 r9.
Proof.
  intros. unfold lp_stepN, SG5N.
  rewrite (SG4_pcN tn L st s j r7 r9 H H0 H1), (SG4_memN tn L st s j r7 r9).
  rewrite (SGIN_code tn L j H 80 ltac:(lia)). reflexivity.
Qed.

Lemma SG_run_twelve_mismatchN :
  forall tn L st s j r7 r9, ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s ->
    lp_runN tn 12 (ScanG L st s j r7 r9) = SG5N tn L st s j r7 r9.
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne.
  change (lp_runN tn (10 + 2) (ScanG L st s j r7 r9) = SG5N tn L st s j r7 r9).
  rewrite (lp_run_addN tn 10 2 (ScanG L st s j r7 r9)).
  2: { rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
       exact (SG3_haltedN tn L st s j r7 r9). }
  rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succN tn 1 (SG3N tn L st s j r7 r9) (SG3_haltedN tn L st s j r7 r9)).
  rewrite (SG4_stepN tn L st s j r7 r9 H Hmatch Hne).
  rewrite (lp_run_succN tn 0 (SG4N tn L st s j r7 r9) (SG4_haltedN tn L st s j r7 r9)).
  apply (SG5_stepN tn L st s j r7 r9 H Hmatch Hne).
Qed.

Lemma ScanG7_run_anyN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lp_runN tn 1 (ScanG6N tn L st s j r7 r9) = ScanG7N tn L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succN tn 0 (ScanG6N tn L st s j r7 r9)
    (ScanG6_haltedN tn L st s j r7 r9)).
  apply (ScanG7_step_anyN tn L st s j r7 r9 H).
Qed.

Lemma ScanG_cycle_run_symbol_mismatchN :
  forall tn L st s j r7 r9,
    ScanGInvN tn L j -> j / 8 = st -> j mod 8 <> s -> j + 1 < 184 ->
    exists r7' r9',
      lp_runN tn 12 (ScanG L st s j r7 r9) = ScanG L st s (j + 1) r7' r9'.
Proof.
  intros tn L st s j r7 r9 H Hmatch Hne Hj.
  exists (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7),
         (lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 9).
  rewrite (SG_run_twelve_mismatchN tn L st s j r7 r9 H Hmatch Hne).
  apply (SG5_eq_ScanG_succN tn L st s j r7 r9 H Hmatch Hne Hj).
Qed.

Lemma ScanG_search_from_runN :
  forall tn d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInvN tn L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    exists r7' r9',
      lp_runN tn (12 * d + 10)
        (ScanG L st (k + d) (8 * st + k) r7 r9) =
      SG3N tn L st (k + d) (8 * st + k + d) r7' r9'.
Proof.
  induction d as [|d IH]; intros k L st r7 r9 Hst Hkd Hinv Hall.
  - exists r7, r9.
    replace (k + 0) with k by lia.
    replace (8 * st + k + 0) with (8 * st + k) by lia.
    replace (12 * 0 + 10) with 10 by lia.
    apply (SG_run_tenN tn L st k (8 * st + k) r7 r9 Hinv).
    apply (div8_add st k); lia.
  - assert (Hk : k < 8) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). lia. }
    assert (Hj1 : 8 * st + k + 1 < 184) by lia.
    destruct (ScanG_cycle_run_symbol_mismatchN tn L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInvN tn L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_allN tn L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    destruct (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall)
      as [r7'' [r9'' Hsearch]].
    exists r7'', r9''.
    assert (Hfuel : 12 * S d + 10 = 12 + (12 * d + 10)) by lia.
    rewrite Hfuel.
    rewrite (lp_run_addN tn 12 (12 * d + 10) (ScanG L st (k + S d) (8 * st + k) r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st (k + S d) (8 * st + k + 1) r7' r9'). }
    rewrite Hrun.
    replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
    replace (k + S d) with (k + 1 + d) by lia.
    replace (8 * st + k + S d) with (8 * st + (k + 1) + d) by lia.
    exact Hsearch.
Qed.

Print Assumptions ScanG_search_from_runN.

(** ** SG3 register facts *)

Lemma SG3_reg7N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_reg (lp_reg (SG3N tn L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (SG3_regN7N tn L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGIN_j tn L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGIN_j tn L j H).
Qed.

Lemma SG3_regN7_NN :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. apply N2Nat.inj. rewrite Nat2N.id.
  apply (SG3_reg7N tn L st s j r7 r9 H).
Qed.

Lemma SG3_regN_of_LN :
  forall tn L st s j r7 r9 i,
    ScanGInvN tn L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold SG3N, SG2N, SG1N, ScanG7N, ScanG6N, ScanG5N, ScanG4,
    ScanG3, ScanG2, ScanG1.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite lp_execN_ld_regN_neq by lia.
  rewrite lp_execN_jmp_regN, lp_execN_cmp_regN.
  rewrite lp_execN_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

(** ** Bridge from the scan head to the action invariant *)

Definition PreludeFrameInvN (tn : nat) (L : LPState) (head : nat) : Prop :=
  lget_regN (lp_reg L) 2 = N.of_nat head /\
  lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) /\
  lget_regN (lp_reg L) 0 = 0%N /\
  lget_regN (lp_reg L) 15 = N.of_nat 32 /\
  head < tn.

Lemma SG3_ActionInvN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    ActionInvN tn (SG3N tn L st s j r7 r9) j head.
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym.
  assert (Hpc : lp_pc (SG3N tn L st s j r7 r9) = 57)
    by (apply (SG3_pc_eqN tn L st s j r7 r9 H Hmatch Hsym)).
  assert (Hhalt : lp_halted (SG3N tn L st s j r7 r9) = false)
    by (apply (SG3_haltedN tn L st s j r7 r9)).
  assert (Hlen : List.length (lp_reg (SG3N tn L st s j r7 r9)) = 16)
    by (apply (SG3_lengthN tn L st s j r7 r9 (SGIN_len tn L j H))).
  assert (Hwf : MemP_wfN tn (lp_mem (SG3N tn L st s j r7 r9)))
    by (rewrite (SG3_memN tn L st s j r7 r9); apply (SGIN_wf tn L j H)).
  assert (Hcode : CodeOKmN tn (lp_mem (SG3N tn L st s j r7 r9)))
    by (rewrite (SG3_memN tn L st s j r7 r9); apply (SGIN_code tn L j H)).
  assert (Htable : TableRowInvN tn (lp_mem (SG3N tn L st s j r7 r9)) j)
    by (rewrite (SG3_memN tn L st s j r7 r9); apply (SGIN_table tn L j H)).
  assert (Hreg7 : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 7 =
    N.of_nat (j * 8 + 104))
    by (apply (SG3_regN7_NN tn L st s j r7 r9 H)).
  assert (Hreg2 : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 2 = N.of_nat head).
  { rewrite (SG3_regN_of_LN tn L st s j r7 r9 2 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 HF). }
  assert (Hreg3 : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 3 =
    N.of_nat (tape_lo + head)).
  { rewrite (SG3_regN_of_LN tn L st s j r7 r9 3 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 (proj2 HF)). }
  assert (Hreg0 : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 0 = 0%N).
  { rewrite (SG3_regN_of_LN tn L st s j r7 r9 0 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 (proj2 (proj2 HF))). }
  assert (Hreg13 : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 13 = 1%N)
    by (apply (SG3_regN13N tn L st s j r7 r9 H)).
  assert (Hj : j < 184) by (apply (SGIN_j tn L j H)).
  assert (Hhead : head < tn)
    by (apply (proj2 (proj2 (proj2 (proj2 HF))))).
  unfold ActionInvN. tauto.
Qed.

Print Assumptions SG3_ActionInvN.

(** ** Action prelude and move composition at N *)

Lemma ScanG_action_prelude_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    lp_runN tn 16 (ScanG L st s j r7 r9) = A6N tn (SG3N tn L st s j r7 r9).
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym.
  change (lp_runN tn (10 + 6) (ScanG L st s j r7 r9) =
    A6N tn (SG3N tn L st s j r7 r9)).
  rewrite (lp_run_addN tn 10 6 (ScanG L st s j r7 r9)).
  2: { rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
       exact (SG3_haltedN tn L st s j r7 r9). }
  rewrite (SG_run_tenN tn L st s j r7 r9 H Hmatch).
  apply (action_prelude_runN tn (SG3N tn L st s j r7 r9) j head
    (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
Qed.

Lemma SG3_linkN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 15 = N.of_nat 32.
Proof.
  intros tn L st s j r7 r9 head H HF.
  rewrite (SG3_regN_of_LN tn L st s j r7 r9 15 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  apply (proj1 (proj2 (proj2 (proj2 HF)))).
Qed.

Lemma SG_WriteInv_move0N :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    WriteInvN tn (DL2N tn (SG3N tn L st s j r7 r9)) j (head - 1).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_linkN tn L st s j r7 r9 head H HF)).
  destruct (action_move0_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hpos Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| win_pc := Hpc; win_halted := Hhalt;
    win_len := DL2_lenN tn (SG3N tn L st s j r7 r9) j head HA;
    win_wf := _; win_code := DL2_codeN tn (SG3N tn L st s j r7 r9) j head HA;
    win_table := DL2_tableN tn (SG3N tn L st s j r7 r9) j head HA;
    win_reg2 := Hr2; win_reg7 := Hr7; win_reg15 := _; win_reg0 := _;
    win_j := SGIN_j tn L j H |}.
  - rewrite (DL2_memN tn (SG3N tn L st s j r7 r9)).
    apply (A6_wfN tn (SG3N tn L st s j r7 r9) j head HA).
  - rewrite (DL2_regN15_genN tn (SG3N tn L st s j r7 r9)). exact Hlink.
  - rewrite (DL2_regN0_genN tn (SG3N tn L st s j r7 r9)).
    apply (AIN_reg0 tn (SG3N tn L st s j r7 r9) j head HA).
Qed.

Lemma SG_WriteInv_move1N :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    WriteInvN tn (DMN tn (SG3N tn L st s j r7 r9)) j head.
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_linkN tn L st s j r7 r9 head H HF)).
  destruct (action_move1_runN tn (SG3N tn L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| win_pc := Hpc; win_halted := Hhalt;
    win_len := DM_lenN tn (SG3N tn L st s j r7 r9) j head HA;
    win_wf := _; win_code := DM_codeN tn (SG3N tn L st s j r7 r9) j head HA;
    win_table := DM_tableN tn (SG3N tn L st s j r7 r9) j head HA;
    win_reg2 := Hr2; win_reg7 := Hr7; win_reg15 := _; win_reg0 := _;
    win_j := SGIN_j tn L j H |}.
  - rewrite (DM_memN tn (SG3N tn L st s j r7 r9)).
    apply (A6_wfN tn (SG3N tn L st s j r7 r9) j head HA).
  - rewrite (DM_regN15_genN tn (SG3N tn L st s j r7 r9)). exact Hlink.
  - rewrite (DM_regN0_genN tn (SG3N tn L st s j r7 r9)).
    apply (AIN_reg0 tn (SG3N tn L st s j r7 r9) j head HA).
Qed.

Lemma SG_WriteInv_move2N :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    WriteInvN tn (DR4N tn (SG3N tn L st s j r7 r9)) j (head + 1).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3N tn L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_linkN tn L st s j r7 r9 head H HF)).
  destruct (action_move2_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| win_pc := Hpc; win_halted := Hhalt;
    win_len := DR4_lenN tn (SG3N tn L st s j r7 r9) j head HA;
    win_wf := _; win_code := DR4_codeN tn (SG3N tn L st s j r7 r9) j head HA;
    win_table := DR4_tableN tn (SG3N tn L st s j r7 r9) j head HA;
    win_reg2 := Hr2; win_reg7 := Hr7; win_reg15 := _; win_reg0 := _;
    win_j := SGIN_j tn L j H |}.
  - rewrite (DR4_memN tn (SG3N tn L st s j r7 r9)).
    apply (A6_wfN tn (SG3N tn L st s j r7 r9) j head HA).
  - rewrite (DR4_regN15_genN tn (SG3N tn L st s j r7 r9)). exact Hlink.
  - rewrite (DR4_regN0_genN tn (SG3N tn L st s j r7 r9)).
    apply (AIN_reg0 tn (SG3N tn L st s j r7 r9) j head HA).
Qed.

Lemma ScanG_move0_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 18 (ScanG L st s j r7 r9) = DL2N tn (SG3N tn L st s j r7 r9).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move0_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hpos Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_runN tn (16 + 2) (ScanG L st s j r7 r9) =
    DL2N tn (SG3N tn L st s j r7 r9)).
  rewrite (lp_run_addN tn 16 2 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_haltedN tn L st s j r7 r9). }
  rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Lemma ScanG_move1_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_runN tn 20 (ScanG L st s j r7 r9) = DMN tn (SG3N tn L st s j r7 r9).
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move1_runN tn (SG3N tn L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_runN tn (16 + 4) (ScanG L st s j r7 r9) =
    DMN tn (SG3N tn L st s j r7 r9)).
  rewrite (lp_run_addN tn 16 4 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_haltedN tn L st s j r7 r9). }
  rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Lemma ScanG_move2_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_runN tn 20 (ScanG L st s j r7 r9) = DR4N tn (SG3N tn L st s j r7 r9).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove.
  assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
    by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move2_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_runN tn (16 + 4) (ScanG L st s j r7 r9) =
    DR4N tn (SG3N tn L st s j r7 r9)).
  rewrite (lp_run_addN tn 16 4 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_haltedN tn L st s j r7 r9). }
  rewrite (ScanG_action_prelude_runN tn L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Print Assumptions ScanG_move0_runN.
Print Assumptions ScanG_move2_runN.

Lemma ScanG_move0_halt0_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 25 (ScanG L st s j r7 r9) =
    W7N tn (DL2N tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DL2N tn (SG3N tn L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0N tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove)).
  change (lp_runN tn (18 + 7) (ScanG L st s j r7 r9) =
    W7N tn (DL2N tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 18 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move0_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hpos Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove).
  apply (writeback_halt0_runN tn (DL2N tn (SG3N tn L st s j r7 r9)) j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move0_halt1_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_runN tn 27 (ScanG L st s j r7 r9) =
    WH3N tn (DL2N tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DL2N tn (SG3N tn L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0N tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove)).
  change (lp_runN tn (18 + 9) (ScanG L st s j r7 r9) =
    WH3N tn (DL2N tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 18 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move0_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hpos Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move0_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hpos Hmove).
  apply (writeback_halt1_runN tn (DL2N tn (SG3N tn L st s j r7 r9)) j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt0_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 27 (ScanG L st s j r7 r9) =
    W7N tn (DMN tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DMN tn (SG3N tn L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1N tn L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_runN tn (20 + 7) (ScanG L st s j r7 r9) =
    W7N tn (DMN tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 20 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move1_runN tn (SG3N tn L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt0_runN tn (DMN tn (SG3N tn L st s j r7 r9)) j head Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt1_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_runN tn 29 (ScanG L st s j r7 r9) =
    WH3N tn (DMN tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DMN tn (SG3N tn L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1N tn L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_runN tn (20 + 9) (ScanG L st s j r7 r9) =
    WH3N tn (DMN tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 20 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move1_runN tn (SG3N tn L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move1_runN tn L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt1_runN tn (DMN tn (SG3N tn L st s j r7 r9)) j head Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt0_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_runN tn 27 (ScanG L st s j r7 r9) =
    W7N tn (DR4N tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DR4N tn (SG3N tn L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2N tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove)).
  change (lp_runN tn (20 + 7) (ScanG L st s j r7 r9) =
    W7N tn (DR4N tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 20 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move2_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove).
  apply (writeback_halt0_runN tn (DR4N tn (SG3N tn L st s j r7 r9)) j (head + 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt1_runN :
  forall tn L st s j r7 r9 head,
    ScanGInvN tn L j -> PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_runN tn 29 (ScanG L st s j r7 r9) =
    WH3N tn (DR4N tn (SG3N tn L st s j r7 r9)).
Proof.
  intros tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInvN tn (DR4N tn (SG3N tn L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2N tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove)).
  change (lp_runN tn (20 + 9) (ScanG L st s j r7 r9) =
    WH3N tn (DR4N tn (SG3N tn L st s j r7 r9))).
  rewrite (lp_run_addN tn 20 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove).
       assert (HA : ActionInvN tn (SG3N tn L st s j r7 r9) j head)
         by (apply (SG3_ActionInvN tn L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move2_runN tn (SG3N tn L st s j r7 r9) j head HA Htn Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move2_runN tn L st s j r7 r9 head H HF Htn Hmatch Hsym Hmove).
  apply (writeback_halt1_runN tn (DR4N tn (SG3N tn L st s j r7 r9)) j (head + 1) Hwrite Hhalt).
Qed.

Print Assumptions ScanG_move2_halt1_runN.

Lemma ScanG_search_row_from_runN :
  forall tn d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInvN tn L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    exists r7' r9',
      lp_runN tn (12 * d)
        (ScanG L st (k + d) (8 * st + k) r7 r9) =
      ScanG L st (k + d) (8 * st + k + d) r7' r9'.
Proof.
  induction d as [|d IH]; intros k L st r7 r9 Hst Hkd Hinv Hall.
  - exists r7, r9.
    replace (k + 0) with k by lia.
    replace (8 * st + k + 0) with (8 * st + k) by lia.
    replace (12 * 0) with 0 by lia.
    cbn. reflexivity.
  - assert (Hk : k < 8) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). lia. }
    assert (Hj1 : 8 * st + k + 1 < 184) by lia.
    destruct (ScanG_cycle_run_symbol_mismatchN tn L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInvN tn L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_allN tn L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    destruct (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall)
      as [r7'' [r9'' Hsearch]].
    exists r7'', r9''.
    assert (Hfuel : 12 * S d = 12 + 12 * d) by lia.
    rewrite Hfuel.
    rewrite (lp_run_addN tn 12 (12 * d)
      (ScanG L st (k + S d) (8 * st + k) r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st (k + S d) (8 * st + k + 1) r7' r9'). }
    rewrite Hrun.
    replace (k + S d) with (k + 1 + d) by lia.
    replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
    replace (8 * st + k + S d) with (8 * st + (k + 1) + d) by lia.
    exact Hsearch.
Qed.

Lemma ScanG_search_runN :
  forall tn L st s r7 r9,
    st < 23 -> s < 8 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    exists r7' r9',
      lp_runN tn (9 * (8 * st) + (12 * s + 10))
        (ScanG L st s 0 r7 r9) = SG3N tn L st s (8 * st + s) r7' r9'.
Proof.
  intros tn L st s r7 r9 Hst Hs Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_runN tn (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInvN tn L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_allN tn L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  destruct (ScanG_search_from_runN tn s 0 L st r7' r9'
    Hst ltac:(lia) Hinv0 Hall) as [r7'' [r9'' Hsearch]].
  exists r7'', r9''.
  rewrite (lp_run_addN tn (9 * (8 * st)) (12 * s + 10)
    (ScanG L st s 0 r7 r9)).
  2: { rewrite Hskiprun.
       apply (ScanG_halted L st s (0 + 8 * st) r7' r9'). }
  rewrite Hskiprun.
  replace (0 + 8 * st) with (8 * st + 0) by lia.
  replace (0 + s) with s in Hsearch by lia.
  replace (8 * st + 0 + s) with (8 * st + s) in Hsearch by lia.
  exact Hsearch.
Qed.

Lemma ScanG_search_row_runN :
  forall tn L st s r7 r9,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    exists r7' r9',
      lp_runN tn (9 * (8 * st) + 12 * s)
        (ScanG L st s 0 r7 r9) =
      ScanG L st s (8 * st + s) r7' r9'.
Proof.
  intros tn L st s r7 r9 Hst Hs Hj Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_runN tn (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInvN tn L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_allN tn L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  destruct (ScanG_search_row_from_runN tn s 0 L st r7' r9'
    Hst ltac:(lia) Hinv0 Hall) as [r7'' [r9'' Hsearch]].
  exists r7'', r9''.
  rewrite (lp_run_addN tn (9 * (8 * st)) (12 * s)
    (ScanG L st s 0 r7 r9)).
  2: { rewrite Hskiprun.
       apply (ScanG_halted L st s (0 + 8 * st) r7' r9'). }
  rewrite Hskiprun.
  replace (0 + 8 * st) with (8 * st + 0) by lia.
  replace (0 + s) with s in Hsearch by lia.
  replace (8 * st + 0 + s) with (8 * st + s) in Hsearch by lia.
  exact Hsearch.
Qed.

Print Assumptions ScanG_search_row_runN.

(** ** Scan-step post-state *)

Definition BodyPostN (tn : nat) (L X : LPState) : Prop :=
  lp_pc X = 32 /\
  lp_halted X = false /\
  List.length (lp_reg X) = 16 /\
  CodeOKmN tn (lp_mem X) /\
  lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 /\
  lget_regN (lp_reg X) 13 = N.of_nat 1 /\
  lget_regN (lp_reg X) 0 = 0%N /\
  lget_regN (lp_reg X) 15 = N.of_nat 32.

Lemma W7_body_postN :
  forall tn L X j nh,
    WriteInvN tn X j nh ->
    lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 ->
    lget_regN (lp_reg X) 13 = N.of_nat 1 ->
    BodyPostN tn L (W7N tn X).
Proof.
  intros tn L X j nh HW H11 H13. unfold BodyPostN.
  split; [apply (W7_pcN tn X j nh HW)|].
  split; [apply (W7_haltedN tn X j nh HW)|].
  split; [apply (W7_lenN tn X j nh HW)|].
  split; [apply (W7_codeN tn X j nh HW)|].
  split.
  - rewrite (W7_regN11N tn X). exact H11.
  - split.
    + rewrite (W7_regN13N tn X). exact H13.
    + split.
      * apply (W7_reg0N tn X j nh HW).
      * apply (W7_reg15N tn X j nh HW).
Qed.

Lemma WH3_body_postN :
  forall tn L X j nh,
    WriteInvN tn X j nh ->
    lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 ->
    lget_regN (lp_reg X) 13 = N.of_nat 1 ->
    BodyPostN tn L (WH3N tn X).
Proof.
  intros tn L X j nh HW H11 H13. unfold BodyPostN.
  split; [apply (WH3_pcN tn X j nh HW)|].
  split; [apply (WH3_haltedN tn X j nh HW)|].
  split; [apply (WH3_lenN tn X j nh HW)|].
  split; [apply (WH3_codeN tn X j nh HW)|].
  split.
  - rewrite (WH3_regN11N tn X). exact H11.
  - split.
    + rewrite (WH3_regN13N tn X). exact H13.
    + split.
      * apply (WH3_reg0N tn X j nh HW).
      * apply (WH3_reg15N tn X j nh HW).
Qed.

Lemma DL2_SG3_regN11N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DL2N tn (SG3N tn L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DL2_regN11_genN tn (SG3N tn L st s j r7 r9)).
  rewrite (SG3_regN_of_LN tn L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DM_SG3_regN11N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DMN tn (SG3N tn L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DM_regN11_genN tn (SG3N tn L st s j r7 r9)).
  rewrite (SG3_regN_of_LN tn L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DR4_SG3_regN11N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DR4N tn (SG3N tn L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DR4_regN11_genN tn (SG3N tn L st s j r7 r9)).
  rewrite (SG3_regN_of_LN tn L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DL2_SG3_regN13N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DL2N tn (SG3N tn L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DL2_regN13_genN tn (SG3N tn L st s j r7 r9)).
  apply (SG3_regN13N tn L st s j r7 r9 H).
Qed.

Lemma DM_SG3_regN13N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DMN tn (SG3N tn L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DM_regN13_genN tn (SG3N tn L st s j r7 r9)).
  apply (SG3_regN13N tn L st s j r7 r9 H).
Qed.

Lemma DR4_SG3_regN13N :
  forall tn L st s j r7 r9, ScanGInvN tn L j ->
    lget_regN (lp_reg (DR4N tn (SG3N tn L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros tn L st s j r7 r9 H.
  rewrite (DR4_regN13_genN tn (SG3N tn L st s j r7 r9)).
  apply (SG3_regN13N tn L st s j r7 r9 H).
Qed.

(** ** Search and move compositions *)

Lemma ScanG_search_move0_halt0_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    0 < head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 25) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Htn Hpos Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7N tn (DL2N tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 25
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move0_halt0_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Htn Hmatchj Hsymj Hpos Hmove Hhalt).
  - apply (W7_body_postN tn L (DL2N tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head - 1)).
    + apply (SG_WriteInv_move0N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Htn Hmatchj Hsymj Hpos Hmove).
    + apply DL2_SG3_regN11N. exact Hinvj.
    + apply (DL2_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move0_halt1_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    0 < head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 27) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Htn Hpos Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3N tn (DL2N tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move0_halt1_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Htn Hmatchj Hsymj Hpos Hmove Hhalt).
  - apply (WH3_body_postN tn L (DL2N tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head - 1)).
    + apply (SG_WriteInv_move0N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Htn Hmatchj Hsymj Hpos Hmove).
    + apply DL2_SG3_regN11N. exact Hinvj.
    + apply (DL2_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move1_halt0_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 27) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7N tn (DMN tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move1_halt0_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (W7_body_postN tn L (DMN tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) head).
    + apply (SG_WriteInv_move1N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DM_SG3_regN11N. exact Hinvj.
    + apply (DM_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move1_halt1_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 29) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3N tn (DMN tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 29
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move1_halt1_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (WH3_body_postN tn L (DMN tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) head).
    + apply (SG_WriteInv_move1N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DM_SG3_regN11N. exact Hinvj.
    + apply (DM_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move2_halt0_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 27) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Htn Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7N tn (DR4N tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move2_halt0_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Htn Hmatchj Hsymj Hmove Hhalt).
  - apply (W7_body_postN tn L (DR4N tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head + 1)).
    + apply (SG_WriteInv_move2N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Htn Hmatchj Hsymj Hmove).
    + apply DR4_SG3_regN11N. exact Hinvj.
    + apply (DR4_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move2_halt1_runN :
  forall tn L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInvN tn L 0 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    PreludeFrameInvN tn L head -> tn < 2 ^ 32 ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_runN tn (9 * (8 * st) + 12 * s + 29) (ScanG L st s 0 r7 r9) = X /\
      BodyPostN tn L X.
Proof.
  intros tn L st s r7 r9 head Hst Hs Hj Hinv Hall HF Htn Hmove Hhalt.
  destruct (ScanG_search_row_runN tn L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInvN tn L (8 * st + s)).
  { apply (ScanGInv_of_allN tn L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3N tn (DR4N tn (SG3N tn L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_addN tn (9 * (8 * st) + 12 * s) 29
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move2_halt1_runN tn L st s (8 * st + s) r7' r9' head
      Hinvj HF Htn Hmatchj Hsymj Hmove Hhalt).
  - apply (WH3_body_postN tn L (DR4N tn (SG3N tn L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head + 1)).
    + apply (SG_WriteInv_move2N tn L st s (8 * st + s) r7' r9' head
        Hinvj HF Htn Hmatchj Hsymj Hmove).
    + apply DR4_SG3_regN11N. exact Hinvj.
    + apply (DR4_SG3_regN13N tn L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.
