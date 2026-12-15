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
  lget_regN (lp_reg L) 5 = N.of_nat 104 /\
  lget_regN (lp_reg L) 6 = N.of_nat 184 /\
  lget_regN (lp_reg L) 13 = N.of_nat 1 /\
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

Lemma SGI_reg5 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 5 = N.of_nat 104.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 H)))))). Qed.

Lemma SGI_reg6 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 6 = N.of_nat 184.
Proof. intros L j H. exact (proj1 (proj2 (proj2 (proj2 (proj2 (proj2 (proj2 H))))))). Qed.

Lemma SGI_reg13 : forall L j, ScanGInv L j -> lget_regN (lp_reg L) 13 = N.of_nat 1.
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
  assert (Hlt : N.ltb (N.of_nat j) (N.of_nat 184) = true).
  { apply N.ltb_lt. apply N_lt_of_to_nat_lt.
    rewrite Nat2N.id, Nat2N.id. exact (SGI_j L j H). }
  rewrite Hlt.
  assert (Heq : N.eqb (N.of_nat j) (N.of_nat 184) = false).
  { apply N.eqb_neq. intro E.
    apply (f_equal N.to_nat) in E.
    rewrite Nat2N.id, Nat2N.id in E.
    pose proof (SGI_j L j H). lia. }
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

Definition ScanG2 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG1 L st s j r7 r9) (pJMP pGE 81).
Definition ScanG3 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG2 L st s j r7 r9) (pSHL 7 8 3).
Definition ScanG4 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG3 L st s j r7 r9) (pADD 7 7 5).
Definition ScanG5 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG4 L st s j r7 r9) (pLD 9 7 0).

Lemma ScanG2_pc' :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (ScanG2 L st s j r7 r9) = 49.
Proof. intros. unfold ScanG2. apply ScanG2_pc. exact H. Qed.

Lemma ScanG2_halted :
  forall L st s j r7 r9, lp_halted (ScanG2 L st s j r7 r9) = false.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_halted. apply ScanG1_halted.
Qed.

Lemma ScanG2_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG2 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_reg_length.
  apply ScanG1_length. exact H.
Qed.

Lemma ScanG2_mem :
  forall L st s j r7 r9, lp_mem (ScanG2 L st s j r7 r9) = lp_mem L.
Proof.
  intros. unfold ScanG2. rewrite literal_lp_mem_pJMP, ScanG1_mem. reflexivity.
Qed.

Lemma ScanG2_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG2 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN8 L st s j r7 r9 H).
Qed.

Lemma ScanG2_regN5 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG2 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 5 ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
Qed.

Lemma ScanG3_pc :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (ScanG3 L st s j r7 r9) = 50.
Proof.
  intros. unfold ScanG3. rewrite lp_exec_shl_pc, (ScanG2_pc' L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG3_halted :
  forall L st s j r7 r9, lp_halted (ScanG3 L st s j r7 r9) = false.
Proof. intros. unfold ScanG3. rewrite lp_exec_shl_halted. apply ScanG2_halted. Qed.

Lemma ScanG3_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG3 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG3. rewrite lp_exec_reg_length.
  apply ScanG2_length. exact H.
Qed.

Lemma ScanG3_mem :
  forall L st s j r7 r9, lp_mem (ScanG3 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG3. rewrite lp_exec_shl_mem, ScanG2_mem. reflexivity. Qed.

Lemma ScanG3_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 8) by lia.
  apply (ScanG2_regN8 L st s j r7 r9 H).
Qed.

Lemma ScanG3_regN5 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_neq _ 7 8 3 5) by lia.
  apply (ScanG2_regN5 L st s j r7 r9 H).
Qed.

Lemma ScanG3_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG3 L st s j r7 r9)) 7 =
    shl32N (N.of_nat j) 3.
Proof.
  intros. unfold ScanG3.
  rewrite (lp_exec_shl_regN_eq (ScanG2 L st s j r7 r9) 7 8 3)
    by (rewrite (ScanG2_length L st s j r7 r9 (SGI_len L j H)); lia).
  rewrite (ScanG2_regN8 L st s j r7 r9 H). reflexivity.
Qed.

Lemma ScanG4_pc :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (ScanG4 L st s j r7 r9) = 51.
Proof.
  intros. unfold ScanG4. rewrite lp_exec_add_pc, (ScanG3_pc L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG4_halted :
  forall L st s j r7 r9, lp_halted (ScanG4 L st s j r7 r9) = false.
Proof. intros. unfold ScanG4. rewrite lp_exec_add_halted. apply ScanG3_halted. Qed.

Lemma ScanG4_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG4 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG4. rewrite lp_exec_reg_length.
  apply ScanG3_length. exact H.
Qed.

Lemma ScanG4_mem :
  forall L st s j r7 r9, lp_mem (ScanG4 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG4. rewrite lp_exec_add_mem, ScanG3_mem. reflexivity. Qed.

Lemma ScanG4_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 8) by lia.
  apply (ScanG3_regN8 L st s j r7 r9 H).
Qed.

Lemma ScanG4_regN5 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 5 = lget_regN (lp_reg L) 5.
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_neq _ 7 7 5 5) by lia.
  apply (ScanG3_regN5 L st s j r7 r9 H).
Qed.

Lemma ScanG4_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG4 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG4.
  rewrite (lp_exec_add_regN_eq (ScanG3 L st s j r7 r9) 7 7 5)
    by (rewrite (ScanG3_length L st s j r7 r9 (SGI_len L j H)); lia).
  rewrite (ScanG3_regN7 L st s j r7 r9 H).
  rewrite (ScanG3_regN5 L st s j r7 r9 H).
  rewrite (SGI_reg5 L j H). reflexivity.
Qed.

Lemma ScanG4_reg7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (ScanG4_regN7 L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGI_j L j H).
Qed.

Definition ScanG6 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG5 L st s j r7 r9) (pCMP 9 1).
Definition ScanG7 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG6 L st s j r7 r9) (pJMP pNE 79).

Lemma ScanG5_pc :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (ScanG5 L st s j r7 r9) = 52.
Proof.
  intros. unfold ScanG5. rewrite lp_exec_ld_pc, (ScanG4_pc L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG5_halted :
  forall L st s j r7 r9, lp_halted (ScanG5 L st s j r7 r9) = false.
Proof. intros. unfold ScanG5. rewrite lp_exec_ld_halted. apply ScanG4_halted. Qed.

Lemma ScanG5_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG5 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG5. rewrite lp_exec_reg_length.
  apply ScanG4_length. exact H.
Qed.

Lemma ScanG5_mem :
  forall L st s j r7 r9, lp_mem (ScanG5 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG5. rewrite literal_lp_mem_pLD, ScanG4_mem. reflexivity. Qed.

Lemma ScanG5_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG5 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG5.
  rewrite (lp_exec_ld_regN_neq (ScanG4 L st s j r7 r9) 9 7 0 1) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq (ScanG3 L st s j r7 r9) 7 7 5 1) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq (ScanG2 L st s j r7 r9) 7 8 3 1) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN1 L st s j r7 r9 H).
Qed.

Lemma ScanG5_regN9 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG5 L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros L st s j r7 r9 H. unfold ScanG5.
  rewrite (lp_exec_ld_regN_eq (ScanG4 L st s j r7 r9) 9 7 0)
    by (rewrite (ScanG4_length L st s j r7 r9 (SGI_len L j H)); lia).
  change (word_payload
    (mem_get (lp_mem (ScanG4 L st s j r7 r9))
      (lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 + 0)) =
    N.of_nat (j / 8)).
  replace (lget_reg (lp_reg (ScanG4 L st s j r7 r9)) 7 + 0)
    with (j * 8 + 104) by (rewrite (ScanG4_reg7 L st s j r7 r9 H); lia).
  replace (j * 8 + 104)
    with (fixture_table_base + 8 * j + 0) by (unfold fixture_table_base; lia).
  rewrite (ScanG4_mem L st s j r7 r9).
  rewrite (SGI_table L j H 0 ltac:(lia)).
  rewrite (fixture_table_state_field j (SGI_j L j H)).
  reflexivity.
Qed.

Lemma ScanG6_pc :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_pc (ScanG6 L st s j r7 r9) = 53.
Proof.
  intros. unfold ScanG6. rewrite lp_exec_cmp_pc, (ScanG5_pc L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG6_halted :
  forall L st s j r7 r9, lp_halted (ScanG6 L st s j r7 r9) = false.
Proof. intros. unfold ScanG6. rewrite lp_exec_cmp_halted. apply ScanG5_halted. Qed.

Lemma ScanG6_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG6 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG6. rewrite lp_exec_reg_length.
  apply ScanG5_length. exact H.
Qed.

Lemma ScanG6_mem :
  forall L st s j r7 r9, lp_mem (ScanG6 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG6. rewrite literal_lp_mem_pCMP, ScanG5_mem. reflexivity. Qed.

Lemma ScanG6_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG6 L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j / 8)) (N.of_nat st))
      (N.ltb (N.of_nat (j / 8)) (N.of_nat st)).
Proof.
  intros. unfold ScanG6. rewrite lp_exec_cmp_k.
  rewrite (ScanG5_regN9 L st s j r7 r9 H).
  rewrite (ScanG5_regN1 L st s j r7 r9 H).
  reflexivity.
Qed.

Lemma ScanG6_k_eq :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_k (ScanG6 L st s j r7 r9) = 2.
Proof.
  intros. rewrite (ScanG6_k L st s j r7 r9 H).
  rewrite H0. rewrite N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma ScanG7_pc_eq :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_pc (ScanG7 L st s j r7 r9) = 54.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_pc, (ScanG6_pc L st s j r7 r9 H).
  rewrite (ScanG6_k_eq L st s j r7 r9 H H0). reflexivity.
Qed.

Lemma ScanG7_pc_neq :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_pc (ScanG7 L st s j r7 r9) = 79.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_pc, (ScanG6_pc L st s j r7 r9 H).
  rewrite (ScanG6_k L st s j r7 r9 H).
  assert (Heqb : N.eqb (N.of_nat (j / 8)) (N.of_nat st) = false).
  { apply N.eqb_neq. intro E. apply H0.
    apply (f_equal N.to_nat) in E. rewrite Nat2N.id, Nat2N.id in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)); reflexivity.
Qed.

Lemma ScanG7_halted :
  forall L st s j r7 r9, lp_halted (ScanG7 L st s j r7 r9) = false.
Proof. intros. unfold ScanG7. rewrite lp_exec_jmp_halted. apply ScanG6_halted. Qed.

Lemma ScanG7_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG7 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_reg_length.
  apply ScanG6_length. exact H.
Qed.

Lemma ScanG7_mem :
  forall L st s j r7 r9, lp_mem (ScanG7 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG7. rewrite literal_lp_mem_pJMP, ScanG6_mem. reflexivity. Qed.

Lemma ScanG7_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  unfold ScanG5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 8) by lia.
  apply (ScanG4_regN8 L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  unfold ScanG5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 7) by lia.
  apply (ScanG4_regN7 L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN9 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  apply (ScanG5_regN9 L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN13 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 13 = N.of_nat 1.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  unfold ScanG5. rewrite (lp_exec_ld_regN_neq _ 9 7 0 13) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq _ 7 7 5 13) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq _ 7 8 3 13) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  rewrite (ScanG_regN_of_L L st s j r7 r9 13
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  apply (SGI_reg13 L j H).
Qed.

Definition ScanG8 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG7 L st s j r7 r9) (pADD 8 8 13).
Definition ScanG9 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG8 L st s j r7 r9) (pJMP pALWAYS 47).

Lemma ScanG8_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_pc (ScanG8 L st s j r7 r9) = 80.
Proof.
  intros. unfold ScanG8. rewrite lp_exec_add_pc.
  rewrite (ScanG7_pc_neq L st s j r7 r9 H H0). reflexivity.
Qed.

Lemma ScanG8_halted :
  forall L st s j r7 r9, lp_halted (ScanG8 L st s j r7 r9) = false.
Proof. intros. unfold ScanG8. rewrite lp_exec_add_halted. apply ScanG7_halted. Qed.

Lemma ScanG8_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG8 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG8. rewrite lp_exec_reg_length.
  apply ScanG7_length. exact H.
Qed.

Lemma ScanG8_mem :
  forall L st s j r7 r9, lp_mem (ScanG8 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG8. rewrite lp_exec_add_mem, ScanG7_mem. reflexivity. Qed.

Lemma ScanG8_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG8 L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanG8.
  rewrite (lp_exec_add_regN_eq (ScanG7 L st s j r7 r9) 8 8 13)
    by (rewrite (ScanG7_length L st s j r7 r9 (SGI_len L j H)); lia).
  rewrite (ScanG7_regN8 L st s j r7 r9 H).
  rewrite (ScanG7_regN13 L st s j r7 r9 H).
  apply (scan_mod32N_succ_184 j (SGI_j L j H)).
Qed.

Lemma ScanG9_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_pc (ScanG9 L st s j r7 r9) = 47.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_pc, (ScanG8_pc L st s j r7 r9 H H0).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (ScanG8 L st s j r7 r9))).
  - reflexivity.
  - unfold ScanG8. rewrite lp_exec_add_k. apply pack_k_lt4.
Qed.

Lemma ScanG9_halted :
  forall L st s j r7 r9, lp_halted (ScanG9 L st s j r7 r9) = false.
Proof. intros. unfold ScanG9. rewrite lp_exec_jmp_halted. apply ScanG8_halted. Qed.

Lemma ScanG9_mem :
  forall L st s j r7 r9, lp_mem (ScanG9 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold ScanG9. rewrite literal_lp_mem_pJMP, ScanG8_mem. reflexivity. Qed.

Lemma ScanG8_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG8 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG8.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  apply (ScanG7_regN7 L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN9 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG8 L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG8.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 9) by lia.
  apply (ScanG7_regN9 L st s j r7 r9 H).
Qed.

Lemma ScanG9_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (ScanG9 L st s j r7 r9)) = 16.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_reg_length.
  apply ScanG8_length. exact H.
Qed.

Lemma ScanG9_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_regN.
  apply (ScanG8_regN8 L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_regN.
  apply (ScanG8_regN7 L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN7_eq_G7 :
  forall L st s j r7 r9,
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 7 =
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7.
Proof.
  intros. unfold ScanG9, ScanG8.
  rewrite lp_exec_jmp_regN, (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  reflexivity.
Qed.

Lemma ScanG9_regN9 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 9 = N.of_nat (j / 8).
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_regN.
  apply (ScanG8_regN9 L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  apply (ScanG5_regN1 L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG8 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG8.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 1) by lia.
  apply (ScanG7_regN1 L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_regN.
  apply (ScanG8_regN1 L st s j r7 r9 H).
Qed.

Lemma ScanG5_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG5 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG5.
  rewrite (lp_exec_ld_regN_neq (ScanG4 L st s j r7 r9) 9 7 0 4) by lia.
  unfold ScanG4. rewrite (lp_exec_add_regN_neq (ScanG3 L st s j r7 r9) 7 7 5 4) by lia.
  unfold ScanG3. rewrite (lp_exec_shl_regN_neq (ScanG2 L st s j r7 r9) 7 8 3 4) by lia.
  unfold ScanG2. rewrite lp_exec_jmp_regN.
  unfold ScanG1. rewrite lp_exec_cmp_regN.
  apply (ScanG_regN4 L st s j r7 r9 H).
Qed.

Lemma ScanG7_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG7. rewrite lp_exec_jmp_regN.
  unfold ScanG6. rewrite lp_exec_cmp_regN.
  apply (ScanG5_regN4 L st s j r7 r9 H).
Qed.

Lemma ScanG8_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG8 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG8.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 4) by lia.
  apply (ScanG7_regN4 L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_regN.
  apply (ScanG8_regN4 L st s j r7 r9 H).
Qed.

Lemma ScanG8_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG8 L st s j r7 r9) = 0.
Proof.
  intros. unfold ScanG8. rewrite lp_exec_add_k.
  rewrite (ScanG7_regN8 L st s j r7 r9 H).
  rewrite (ScanG7_regN13 L st s j r7 r9 H).
  apply (scan_add_k_zero_184 j (SGI_j L j H)).
Qed.

Lemma ScanG9_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG9 L st s j r7 r9) = 0.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_k.
  apply (ScanG8_k L st s j r7 r9 H).
Qed.

Lemma ScanG9_regN_of_L :
  forall L st s j r7 r9 i,
    ScanGInv L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (ScanG9 L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold ScanG9, ScanG8, ScanG7, ScanG6, ScanG5, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_exec_jmp_regN, lp_exec_add_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite lp_exec_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

Lemma ScanG_regN1_len :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 1) by lia.
  rewrite (lget_regN_lset_word_neq _ 4 _ 1) by lia.
  rewrite (lget_regN_lset_word_eq _ 1 _)
    by (try (repeat rewrite lset_word_length); rewrite H; lia).
  reflexivity.
Qed.

Lemma ScanG_regN4_len :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 4) by lia.
  rewrite (lget_regN_lset_word_neq _ 8 _ 4) by lia.
  rewrite (lget_regN_lset_word_eq _ 4 _)
    by (try (repeat rewrite lset_word_length); rewrite H; lia).
  reflexivity.
Qed.

Lemma ScanG_regN8_len :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 8) by lia.
  rewrite (lget_regN_lset_word_neq _ 7 _ 8) by lia.
  rewrite (lget_regN_lset_word_eq _ 8 _)
    by (try (repeat rewrite lset_word_length); rewrite H; lia).
  reflexivity.
Qed.

Lemma ScanG_regN7_len :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 7 = r7.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_neq _ 9 _ 7) by lia.
  rewrite (lget_regN_lset_word_eq _ 7 _)
    by (try (repeat rewrite lset_word_length); rewrite H; lia).
  reflexivity.
Qed.

Lemma ScanG_regN9_len :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg (ScanG L st s j r7 r9)) 9 = r9.
Proof.
  intros. unfold ScanG. cbn [lp_reg].
  rewrite (lget_regN_lset_word_eq _ 9 _)
    by (try (repeat rewrite lset_word_length); rewrite H; lia).
  reflexivity.
Qed.

Lemma ScanG8_out :
  forall L st s j r7 r9, lp_out (ScanG8 L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold ScanG8, ScanG7, ScanG6, ScanG5, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_exec_add_out, lp_exec_jmp_out, lp_exec_cmp_out,
    lp_exec_ld_out, lp_exec_add_out, lp_exec_shl_out,
    lp_exec_jmp_out, lp_exec_cmp_out.
  apply ScanG_out.
Qed.

Lemma ScanG9_out :
  forall L st s j r7 r9, lp_out (ScanG9 L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold ScanG9. rewrite lp_exec_jmp_out. apply ScanG8_out.
Qed.

Lemma ScanG9_eq_ScanG_succ :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st -> j + 1 < 184 ->
    ScanG9 L st s j r7 r9 =
    ScanG L st s (j + 1)
      (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7)
      (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 9).
Proof.
  intros L st s j r7 r9 H Hne Hj1.
  apply lp_state_eq.
  - rewrite (ScanG9_pc L st s j r7 r9 H Hne). rewrite ScanG_pc. reflexivity.
  - apply reg_ext.
    + rewrite (ScanG9_length L st s j r7 r9 (SGI_len L j H)).
      rewrite (ScanG_length L st s (j+1)
        (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7)
        (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 9)
        (SGI_len L j H)).
      reflexivity.
    + intro i.
      destruct (Nat.eq_dec i 1) as [-> | Hi1].
      * rewrite (ScanG9_regN1 L st s j r7 r9 H).
        rewrite (ScanG_regN1_len L st s (j+1) _ _ (SGI_len L j H)).
        reflexivity.
      * destruct (Nat.eq_dec i 4) as [-> | Hi4].
        -- rewrite (ScanG9_regN4 L st s j r7 r9 H).
           rewrite (ScanG_regN4_len L st s (j+1) _ _ (SGI_len L j H)).
           reflexivity.
        -- destruct (Nat.eq_dec i 8) as [-> | Hi8].
           ++ rewrite (ScanG9_regN8 L st s j r7 r9 H).
              rewrite (ScanG_regN8_len L st s (j+1) _ _ (SGI_len L j H)).
              reflexivity.
           ++ destruct (Nat.eq_dec i 7) as [-> | Hi7].
              ** rewrite (ScanG9_regN7_eq_G7 L st s j r7 r9).
                 rewrite (ScanG_regN7_len L st s (j+1) _ _ (SGI_len L j H)).
                 reflexivity.
              ** destruct (Nat.eq_dec i 9) as [-> | Hi9].
                 --- rewrite (ScanG9_regN9 L st s j r7 r9 H).
                     rewrite (ScanG_regN9_len L st s (j+1) _ _ (SGI_len L j H)).
                     rewrite (ScanG7_regN9 L st s j r7 r9 H).
                     reflexivity.
                 --- rewrite (ScanG9_regN_of_L L st s j r7 r9 i H
                       Hi1 Hi4 Hi8 Hi7 Hi9).
                     symmetry.
                     apply (ScanG_regN_of_L L st s (j+1)
                       (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7)
                       (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 9)
                       i Hi1 Hi4 Hi8 Hi7 Hi9).
  - rewrite (ScanG9_mem L st s j r7 r9). rewrite ScanG_mem. reflexivity.
  - rewrite (ScanG9_k L st s j r7 r9 H). symmetry. apply ScanG_k.
  - rewrite (ScanG9_halted L st s j r7 r9). symmetry. apply ScanG_halted.
  - rewrite (ScanG9_out L st s j r7 r9). symmetry. apply ScanG_out.
Qed.

Lemma ScanG1_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG L st s j r7 r9) = ScanG1 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG1.
  rewrite ScanG_pc, ScanG_mem, (SGI_code L j H 47 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG2_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG1 L st s j r7 r9) = ScanG2 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG2.
  rewrite (ScanG1_pc L st s j r7 r9), (ScanG1_mem L st s j r7 r9).
  rewrite (SGI_code L j H 48 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG3_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG2 L st s j r7 r9) = ScanG3 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG3.
  rewrite (ScanG2_pc' L st s j r7 r9 H), (ScanG2_mem L st s j r7 r9).
  rewrite (SGI_code L j H 49 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG4_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG3 L st s j r7 r9) = ScanG4 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG4.
  rewrite (ScanG3_pc L st s j r7 r9 H), (ScanG3_mem L st s j r7 r9).
  rewrite (SGI_code L j H 50 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG5_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG4 L st s j r7 r9) = ScanG5 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG5.
  rewrite (ScanG4_pc L st s j r7 r9 H), (ScanG4_mem L st s j r7 r9).
  rewrite (SGI_code L j H 51 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG6_step :
  forall L st s j r7 r9, ScanGInv L j -> lp_step (ScanG5 L st s j r7 r9) = ScanG6 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG6.
  rewrite (ScanG5_pc L st s j r7 r9 H), (ScanG5_mem L st s j r7 r9).
  rewrite (SGI_code L j H 52 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG7_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_step (ScanG6 L st s j r7 r9) = ScanG7 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG7.
  rewrite (ScanG6_pc L st s j r7 r9 H), (ScanG6_mem L st s j r7 r9).
  rewrite (SGI_code L j H 53 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG8_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_step (ScanG7 L st s j r7 r9) = ScanG8 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG8.
  rewrite (ScanG7_pc_neq L st s j r7 r9 H H0), (ScanG7_mem L st s j r7 r9).
  rewrite (SGI_code L j H 79 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG9_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_step (ScanG8 L st s j r7 r9) = ScanG9 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG9.
  rewrite (ScanG8_pc L st s j r7 r9 H H0), (ScanG8_mem L st s j r7 r9).
  rewrite (SGI_code L j H 80 ltac:(lia)). reflexivity.
Qed.

Lemma ScanG_run_nine_mismatch :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run 9 (ScanG L st s j r7 r9) = ScanG9 L st s j r7 r9.
Proof.
  intros L st s j r7 r9 H Hne.
  rewrite (lp_run_succ 8 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  rewrite (ScanG1_step L st s j r7 r9 H).
  rewrite (lp_run_succ 7 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  rewrite (ScanG2_step L st s j r7 r9 H).
  rewrite (lp_run_succ 6 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  rewrite (ScanG3_step L st s j r7 r9 H).
  rewrite (lp_run_succ 5 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  rewrite (ScanG4_step L st s j r7 r9 H).
  rewrite (lp_run_succ 4 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  rewrite (ScanG5_step L st s j r7 r9 H).
  rewrite (lp_run_succ 3 (ScanG5 L st s j r7 r9) (ScanG5_halted L st s j r7 r9)).
  rewrite (ScanG6_step L st s j r7 r9 H).
  rewrite (lp_run_succ 2 (ScanG6 L st s j r7 r9) (ScanG6_halted L st s j r7 r9)).
  rewrite (ScanG7_step L st s j r7 r9 H Hne).
  rewrite (lp_run_succ 1 (ScanG7 L st s j r7 r9) (ScanG7_halted L st s j r7 r9)).
  rewrite (ScanG8_step L st s j r7 r9 H Hne).
  rewrite (lp_run_succ 0 (ScanG8 L st s j r7 r9) (ScanG8_halted L st s j r7 r9)).
  rewrite (ScanG9_step L st s j r7 r9 H Hne).
  reflexivity.
Qed.

Lemma ScanG_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG_halted.
  - rewrite ScanG_pc, ScanG_mem, (SGI_code L j H 47 ltac:(lia)). reflexivity.
  - rewrite ScanG_pc. reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanG1_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG1 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG1_halted.
  - rewrite ScanG1_pc, ScanG1_mem, (SGI_code L j H 48 ltac:(lia)). reflexivity.
  - rewrite ScanG1_pc. reflexivity.
  - apply LPInstrSide_jmp. rewrite (ScanG1_k_lt184 L st s j r7 r9 H). lia.
Qed.

Lemma ScanG2_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG2 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG2_halted.
  - rewrite (ScanG2_pc' L st s j r7 r9 H), (ScanG2_mem L st s j r7 r9).
    rewrite (SGI_code L j H 49 ltac:(lia)). reflexivity.
  - rewrite (ScanG2_pc' L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_shl_local; [lia|lia|lia|lia|].
    rewrite (ScanG2_regN8 L st s j r7 r9 H). rewrite Nat2N.id.
    change (j * 8 < 2 ^ 32). apply scan_mul8_lt_two32_184. exact (SGI_j L j H).
Qed.

Lemma ScanG3_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG3 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG3_halted.
  - rewrite (ScanG3_pc L st s j r7 r9 H), (ScanG3_mem L st s j r7 r9).
    rewrite (SGI_code L j H 50 ltac:(lia)). reflexivity.
  - rewrite (ScanG3_pc L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanG3_regN7 L st s j r7 r9 H).
    rewrite (ScanG3_regN5 L st s j r7 r9 H).
    rewrite (SGI_reg5 L j H).
    rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGI_j L j H).
Qed.

Lemma ScanG4_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG4 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG4_halted.
  - rewrite (ScanG4_pc L st s j r7 r9 H), (ScanG4_mem L st s j r7 r9).
    rewrite (SGI_code L j H 51 ltac:(lia)). reflexivity.
  - rewrite (ScanG4_pc L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma ScanG5_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG5 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG5_halted.
  - rewrite (ScanG5_pc L st s j r7 r9 H), (ScanG5_mem L st s j r7 r9).
    rewrite (SGI_code L j H 52 ltac:(lia)). reflexivity.
  - rewrite (ScanG5_pc L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma ScanG6_k_neq3 :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (ScanG6 L st s j r7 r9) <> 3.
Proof.
  intros. rewrite (ScanG6_k L st s j r7 r9 H).
  destruct (N.eqb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2.
    + cbn. intro H3. apply N.eqb_eq in E. apply N.ltb_lt in E2.
      rewrite E in E2. exact (N.lt_irrefl _ E2).
    + cbn. intro H3. discriminate H3.
  - destruct (N.ltb (N.of_nat (j / 8)) (N.of_nat st)) eqn:E2;
      cbn; intro H3; discriminate H3.
Qed.

Lemma ScanG6_safe :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run_safe 1 (ScanG6 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG6_halted.
  - rewrite (ScanG6_pc L st s j r7 r9 H), (ScanG6_mem L st s j r7 r9).
    rewrite (SGI_code L j H 53 ltac:(lia)). reflexivity.
  - rewrite (ScanG6_pc L st s j r7 r9 H). reflexivity.
  - apply LPInstrSide_jmp.
    apply (ScanG6_k_neq3 L st s j r7 r9 H).
Qed.

Lemma ScanG7_safe :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run_safe 1 (ScanG7 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG7_halted.
  - rewrite (ScanG7_pc_neq L st s j r7 r9 H H0), (ScanG7_mem L st s j r7 r9).
    rewrite (SGI_code L j H 79 ltac:(lia)). reflexivity.
  - rewrite (ScanG7_pc_neq L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (ScanG7_regN8 L st s j r7 r9 H).
    rewrite (ScanG7_regN13 L st s j r7 r9 H).
    rewrite Nat2N.id.
    change (j + 1 < 2 ^ 32).
    apply Nat.le_lt_trans with 256.
    + pose proof (SGI_j L j H). lia.
    + exact two32_gt_256.
Qed.

Lemma ScanG8_safe :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run_safe 1 (ScanG8 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG8_halted.
  - rewrite (ScanG8_pc L st s j r7 r9 H H0), (ScanG8_mem L st s j r7 r9).
    rewrite (SGI_code L j H 80 ltac:(lia)). reflexivity.
  - rewrite (ScanG8_pc L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (ScanG8_k L st s j r7 r9 H). lia.
Qed.

Lemma ScanG1_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG L st s j r7 r9) = ScanG1 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  apply (ScanG1_step L st s j r7 r9 H).
Qed.

Lemma ScanG2_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG1 L st s j r7 r9) = ScanG2 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  apply (ScanG2_step L st s j r7 r9 H).
Qed.

Lemma ScanG3_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG2 L st s j r7 r9) = ScanG3 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  apply (ScanG3_step L st s j r7 r9 H).
Qed.

Lemma ScanG4_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG3 L st s j r7 r9) = ScanG4 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  apply (ScanG4_step L st s j r7 r9 H).
Qed.

Lemma ScanG5_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG4 L st s j r7 r9) = ScanG5 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  apply (ScanG5_step L st s j r7 r9 H).
Qed.

Lemma ScanG6_run :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG5 L st s j r7 r9) = ScanG6 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG5 L st s j r7 r9) (ScanG5_halted L st s j r7 r9)).
  apply (ScanG6_step L st s j r7 r9 H).
Qed.

Lemma ScanG7_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run 1 (ScanG6 L st s j r7 r9) = ScanG7 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG6 L st s j r7 r9) (ScanG6_halted L st s j r7 r9)).
  apply (ScanG7_step L st s j r7 r9 H H0).
Qed.

Lemma ScanG8_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run 1 (ScanG7 L st s j r7 r9) = ScanG8 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG7 L st s j r7 r9) (ScanG7_halted L st s j r7 r9)).
  apply (ScanG8_step L st s j r7 r9 H H0).
Qed.

Lemma ScanG9_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run 1 (ScanG8 L st s j r7 r9) = ScanG9 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG8 L st s j r7 r9) (ScanG8_halted L st s j r7 r9)).
  apply (ScanG9_step L st s j r7 r9 H H0).
Qed.

Lemma ScanG_safe_nine_mismatch :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 <> st ->
    lp_run_safe 9 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 H Hne.
  change (lp_run_safe (1 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 8).
  - apply (ScanG_safe L st s j r7 r9 H).
  - rewrite (ScanG1_run L st s j r7 r9 H).
    change (lp_run_safe (1 + 7) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 7).
    + apply (ScanG1_safe L st s j r7 r9 H).
    + rewrite (ScanG2_run L st s j r7 r9 H).
      change (lp_run_safe (1 + 6) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 6).
      * apply (ScanG2_safe L st s j r7 r9 H).
      * rewrite (ScanG3_run L st s j r7 r9 H).
        change (lp_run_safe (1 + 5) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 5).
        -- apply (ScanG3_safe L st s j r7 r9 H).
        -- rewrite (ScanG4_run L st s j r7 r9 H).
          change (lp_run_safe (1 + 4) (ScanG4 L st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_append with (a := 1) (b := 4).
          ++ apply (ScanG4_safe L st s j r7 r9 H).
          ++ rewrite (ScanG5_run L st s j r7 r9 H).
            change (lp_run_safe (1 + 3) (ScanG5 L st s j r7 r9) fixture_prog_full).
            eapply lp_run_safe_append with (a := 1) (b := 3).
            ** apply (ScanG5_safe L st s j r7 r9 H).
            ** rewrite (ScanG6_run L st s j r7 r9 H).
              change (lp_run_safe (1 + 2) (ScanG6 L st s j r7 r9) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 2).
              --- apply (ScanG6_safe L st s j r7 r9 H).
              --- rewrite (ScanG7_run L st s j r7 r9 H Hne).
                change (lp_run_safe (1 + 1) (ScanG7 L st s j r7 r9) fixture_prog_full).
                eapply lp_run_safe_append with (a := 1) (b := 1).
                +++ apply (ScanG7_safe L st s j r7 r9 H Hne).
                +++ rewrite (ScanG8_run L st s j r7 r9 H Hne).
                  change (lp_run_safe (1 + 0) (ScanG8 L st s j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_append with (a := 1) (b := 0).
                  *** apply (ScanG8_safe L st s j r7 r9 H Hne).
                  *** cbn. exact I.
Qed.

Definition SG1 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (ScanG7 L st s j r7 r9) (pLD 9 7 1).
Definition SG2 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SG1 L st s j r7 r9) (pCMP 9 4).
Definition SG3 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SG2 L st s j r7 r9) (pJMP pNE 79).

Lemma ScanG7_reg7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_reg (lp_reg (ScanG7 L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (ScanG7_regN7 L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGI_j L j H).
Qed.

Lemma SG1_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_pc (SG1 L st s j r7 r9) = 55.
Proof.
  intros. unfold SG1. rewrite lp_exec_ld_pc, (ScanG7_pc_eq L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG1_halted :
  forall L st s j r7 r9, lp_halted (SG1 L st s j r7 r9) = false.
Proof. intros. unfold SG1. rewrite lp_exec_ld_halted. apply ScanG7_halted. Qed.

Lemma SG1_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG1 L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG1. rewrite lp_exec_reg_length.
  apply ScanG7_length. exact H.
Qed.

Lemma SG1_mem :
  forall L st s j r7 r9, lp_mem (SG1 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold SG1. rewrite literal_lp_mem_pLD, ScanG7_mem. reflexivity. Qed.

Lemma SG1_regN9 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lget_regN (lp_reg (SG1 L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros L st s j r7 r9 H Hmatch. unfold SG1.
  rewrite (lp_exec_ld_regN_eq (ScanG7 L st s j r7 r9) 9 7 1)
    by (rewrite (ScanG7_length L st s j r7 r9 (SGI_len L j H)); lia).
  change (word_payload
    (mem_get (lp_mem (ScanG7 L st s j r7 r9))
      (lget_reg (lp_reg (ScanG7 L st s j r7 r9)) 7 + 1)) =
    N.of_nat (j mod 8)).
  rewrite (ScanG7_reg7 L st s j r7 r9 H).
  replace (j * 8 + 104 + 1)
    with (fixture_table_base + 8 * j + 1) by (unfold fixture_table_base; lia).
  rewrite (ScanG7_mem L st s j r7 r9).
  rewrite (SGI_table L j H 1 ltac:(lia)).
  rewrite (fixture_table_symbol_field j (SGI_j L j H)).
  reflexivity.
Qed.

Lemma SG1_regN4 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lget_regN (lp_reg (SG1 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG1.
  rewrite (lp_exec_ld_regN_neq _ 9 7 1 4) by lia.
  exact (ScanG7_regN4 L st s j r7 r9 H).
Qed.

Lemma SG2_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_pc (SG2 L st s j r7 r9) = 56.
Proof.
  intros. unfold SG2. rewrite lp_exec_cmp_pc, (SG1_pc L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG2_halted :
  forall L st s j r7 r9, lp_halted (SG2 L st s j r7 r9) = false.
Proof. intros. unfold SG2. rewrite lp_exec_cmp_halted. apply SG1_halted. Qed.

Lemma SG2_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG2 L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG2. rewrite lp_exec_reg_length.
  apply SG1_length. exact H.
Qed.

Lemma SG2_mem :
  forall L st s j r7 r9, lp_mem (SG2 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold SG2. rewrite literal_lp_mem_pCMP, SG1_mem. reflexivity. Qed.

Lemma SG2_k :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_k (SG2 L st s j r7 r9) =
    pack_k
      (N.eqb (N.of_nat (j mod 8)) (N.of_nat s))
      (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)).
Proof.
  intros. unfold SG2. rewrite lp_exec_cmp_k.
  rewrite (SG1_regN9 L st s j r7 r9 H H0).
  rewrite (SG1_regN4 L st s j r7 r9 H H0).
  reflexivity.
Qed.

Lemma SG3_pc_eq :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 = s ->
    lp_pc (SG3 L st s j r7 r9) = 57.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_pc, (SG2_pc L st s j r7 r9 H H0).
  rewrite (SG2_k L st s j r7 r9 H H0).
  rewrite H1, N_eqb_self, N_ltb_self. reflexivity.
Qed.

Lemma SG3_pc_neq :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG3 L st s j r7 r9) = 79.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_pc, (SG2_pc L st s j r7 r9 H H0).
  rewrite (SG2_k L st s j r7 r9 H H0).
  assert (Heqb : N.eqb (N.of_nat (j mod 8)) (N.of_nat s) = false).
  { apply N.eqb_neq. intro E. apply H1.
    apply (f_equal N.to_nat) in E. rewrite Nat2N.id, Nat2N.id in E. exact E. }
  rewrite Heqb.
  destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)); reflexivity.
Qed.

Lemma SG3_halted :
  forall L st s j r7 r9, lp_halted (SG3 L st s j r7 r9) = false.
Proof. intros. unfold SG3. rewrite lp_exec_jmp_halted. apply SG2_halted. Qed.

Lemma SG3_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG3 L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG3. rewrite lp_exec_reg_length.
  apply SG2_length. exact H.
Qed.

Lemma SG3_mem :
  forall L st s j r7 r9, lp_mem (SG3 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold SG3. rewrite literal_lp_mem_pJMP, SG2_mem. reflexivity. Qed.

Lemma SG3_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 8 = N.of_nat j.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  unfold SG1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 8) by lia.
  apply (ScanG7_regN8 L st s j r7 r9 H).
Qed.

Lemma SG3_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  unfold SG1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 7) by lia.
  apply (ScanG7_regN7 L st s j r7 r9 H).
Qed.

Lemma SG3_regN9 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  apply (SG1_regN9 L st s j r7 r9 H H0).
Qed.

Lemma SG3_regN13 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 13 = N.of_nat 1.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  unfold SG1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 13) by lia.
  apply (ScanG7_regN13 L st s j r7 r9 H).
Qed.

Definition SG4 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SG3 L st s j r7 r9) (pADD 8 8 13).
Definition SG5 (L : LPState) (st s j : nat) (r7 r9 : N) : LPState :=
  lp_exec (SG4 L st s j r7 r9) (pJMP pALWAYS 47).

Lemma SG4_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG4 L st s j r7 r9) = 80.
Proof.
  intros. unfold SG4. rewrite lp_exec_add_pc.
  rewrite (SG3_pc_neq L st s j r7 r9 H H0 H1). reflexivity.
Qed.

Lemma SG4_halted :
  forall L st s j r7 r9, lp_halted (SG4 L st s j r7 r9) = false.
Proof. intros. unfold SG4. rewrite lp_exec_add_halted. apply SG3_halted. Qed.

Lemma SG4_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG4 L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG4. rewrite lp_exec_reg_length.
  apply SG3_length. exact H.
Qed.

Lemma SG4_mem :
  forall L st s j r7 r9, lp_mem (SG4 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold SG4. rewrite lp_exec_add_mem, SG3_mem. reflexivity. Qed.

Lemma SG4_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG4 L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold SG4.
  rewrite (lp_exec_add_regN_eq (SG3 L st s j r7 r9) 8 8 13)
    by (rewrite (SG3_length L st s j r7 r9 (SGI_len L j H)); lia).
  rewrite (SG3_regN8 L st s j r7 r9 H).
  rewrite (SG3_regN13 L st s j r7 r9 H).
  apply (scan_mod32N_succ_184 j (SGI_j L j H)).
Qed.

Lemma SG5_pc :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_pc (SG5 L st s j r7 r9) = 47.
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_pc, (SG4_pc L st s j r7 r9 H H0 H1).
  rewrite (pred_passes_pALWAYS_lt4 (lp_k (SG4 L st s j r7 r9))).
  - reflexivity.
  - unfold SG4. rewrite lp_exec_add_k. apply pack_k_lt4.
Qed.

Lemma SG3_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  unfold SG1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 1) by lia.
  apply (ScanG7_regN1 L st s j r7 r9 H).
Qed.

Lemma SG3_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG3. rewrite lp_exec_jmp_regN.
  unfold SG2. rewrite lp_exec_cmp_regN.
  unfold SG1. rewrite (lp_exec_ld_regN_neq _ 9 7 1 4) by lia.
  apply (ScanG7_regN4 L st s j r7 r9 H).
Qed.

Lemma SG4_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG4 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG4.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  apply (SG3_regN7 L st s j r7 r9 H).
Qed.

Lemma SG4_regN9 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lget_regN (lp_reg (SG4 L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG4.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 9) by lia.
  apply (SG3_regN9 L st s j r7 r9 H H0).
Qed.

Lemma SG4_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG4 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG4.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 1) by lia.
  apply (SG3_regN1 L st s j r7 r9 H).
Qed.

Lemma SG4_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG4 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG4.
  rewrite (lp_exec_add_regN_neq _ 8 8 13 4) by lia.
  apply (SG3_regN4 L st s j r7 r9 H).
Qed.

Lemma SG4_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (SG4 L st s j r7 r9) = 0.
Proof.
  intros. unfold SG4. rewrite lp_exec_add_k.
  rewrite (SG3_regN8 L st s j r7 r9 H).
  rewrite (SG3_regN13 L st s j r7 r9 H).
  apply (scan_add_k_zero_184 j (SGI_j L j H)).
Qed.

Lemma SG4_length' :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG4 L st s j r7 r9)) = 16.
Proof. intros. exact (SG4_length L st s j r7 r9 H). Qed.

Lemma SG5_halted :
  forall L st s j r7 r9, lp_halted (SG5 L st s j r7 r9) = false.
Proof. intros. unfold SG5. rewrite lp_exec_jmp_halted. apply SG4_halted. Qed.

Lemma SG5_length :
  forall L st s j r7 r9, List.length (lp_reg L) = 16 ->
    List.length (lp_reg (SG5 L st s j r7 r9)) = 16.
Proof.
  intros. unfold SG5. rewrite lp_exec_reg_length.
  apply SG4_length. exact H.
Qed.

Lemma SG5_mem :
  forall L st s j r7 r9, lp_mem (SG5 L st s j r7 r9) = lp_mem L.
Proof. intros. unfold SG5. rewrite literal_lp_mem_pJMP, SG4_mem. reflexivity. Qed.

Lemma SG5_regN8 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 8 = N.of_nat (j + 1).
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_regN.
  apply (SG4_regN8 L st s j r7 r9 H).
Qed.

Lemma SG5_regN7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 7 =
    mod32N (N.add (shl32N (N.of_nat j) 3) (N.of_nat 104)).
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_regN.
  apply (SG4_regN7 L st s j r7 r9 H).
Qed.

Lemma SG5_regN9 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 9 = N.of_nat (j mod 8).
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_regN.
  apply (SG4_regN9 L st s j r7 r9 H H0).
Qed.

Lemma SG5_regN1 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 1 = N.of_nat st.
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_regN.
  apply (SG4_regN1 L st s j r7 r9 H).
Qed.

Lemma SG5_regN4 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 4 = N.of_nat s.
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_regN.
  apply (SG4_regN4 L st s j r7 r9 H).
Qed.

Lemma SG5_k :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_k (SG5 L st s j r7 r9) = 0.
Proof.
  intros. unfold SG5. rewrite lp_exec_jmp_k.
  apply (SG4_k L st s j r7 r9 H).
Qed.

Lemma SG5_out :
  forall L st s j r7 r9, lp_out (SG5 L st s j r7 r9) = lp_out L.
Proof.
  intros. unfold SG5, SG4, SG3, SG2, SG1,
    ScanG7, ScanG6, ScanG5, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_exec_jmp_out, lp_exec_add_out, lp_exec_jmp_out,
    lp_exec_cmp_out, lp_exec_ld_out,
    lp_exec_jmp_out, lp_exec_cmp_out, lp_exec_ld_out,
    lp_exec_add_out, lp_exec_shl_out, lp_exec_jmp_out,
    lp_exec_cmp_out.
  apply ScanG_out.
Qed.

Lemma SG5_regN7_eq_SG3 :
  forall L st s j r7 r9,
    lget_regN (lp_reg (SG5 L st s j r7 r9)) 7 =
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 7.
Proof.
  intros. unfold SG5, SG4.
  rewrite lp_exec_jmp_regN, (lp_exec_add_regN_neq _ 8 8 13 7) by lia.
  reflexivity.
Qed.

Lemma SG5_regN_of_L :
  forall L st s j r7 r9 i,
    ScanGInv L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (SG5 L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold SG5, SG4, SG3, SG2, SG1,
    ScanG7, ScanG6, ScanG5, ScanG4, ScanG3, ScanG2, ScanG1.
  rewrite lp_exec_jmp_regN, lp_exec_add_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite lp_exec_ld_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite lp_exec_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

Lemma SG5_eq_ScanG_succ :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    j + 1 < 184 ->
    SG5 L st s j r7 r9 =
    ScanG L st s (j + 1)
      (lget_regN (lp_reg (SG3 L st s j r7 r9)) 7)
      (lget_regN (lp_reg (SG3 L st s j r7 r9)) 9).
Proof.
  intros L st s j r7 r9 H Hmatch Hne Hj1.
  apply lp_state_eq.
  - rewrite (SG5_pc L st s j r7 r9 H Hmatch Hne). rewrite ScanG_pc. reflexivity.
  - apply reg_ext.
    + rewrite (SG5_length L st s j r7 r9 (SGI_len L j H)).
      rewrite (ScanG_length L st s (j+1)
        (lget_regN (lp_reg (SG3 L st s j r7 r9)) 7)
        (lget_regN (lp_reg (SG3 L st s j r7 r9)) 9)
        (SGI_len L j H)).
      reflexivity.
    + intro i.
      destruct (Nat.eq_dec i 1) as [-> | Hi1].
      * rewrite (SG5_regN1 L st s j r7 r9 H).
        rewrite (ScanG_regN1_len L st s (j+1) _ _ (SGI_len L j H)).
        reflexivity.
      * destruct (Nat.eq_dec i 4) as [-> | Hi4].
        -- rewrite (SG5_regN4 L st s j r7 r9 H).
           rewrite (ScanG_regN4_len L st s (j+1) _ _ (SGI_len L j H)).
           reflexivity.
        -- destruct (Nat.eq_dec i 8) as [-> | Hi8].
           ++ rewrite (SG5_regN8 L st s j r7 r9 H).
              rewrite (ScanG_regN8_len L st s (j+1) _ _ (SGI_len L j H)).
              reflexivity.
           ++ destruct (Nat.eq_dec i 7) as [-> | Hi7].
              ** rewrite (SG5_regN7_eq_SG3 L st s j r7 r9).
                 rewrite (ScanG_regN7_len L st s (j+1) _ _ (SGI_len L j H)).
                 reflexivity.
              ** destruct (Nat.eq_dec i 9) as [-> | Hi9].
                 --- rewrite (SG5_regN9 L st s j r7 r9 H Hmatch).
                     rewrite (ScanG_regN9_len L st s (j+1) _ _ (SGI_len L j H)).
                     rewrite (SG3_regN9 L st s j r7 r9 H Hmatch).
                     reflexivity.
                 --- rewrite (SG5_regN_of_L L st s j r7 r9 i H
                       Hi1 Hi4 Hi8 Hi7 Hi9).
                     symmetry.
                     apply (ScanG_regN_of_L L st s (j+1)
                       (lget_regN (lp_reg (SG3 L st s j r7 r9)) 7)
                       (lget_regN (lp_reg (SG3 L st s j r7 r9)) 9)
                       i Hi1 Hi4 Hi8 Hi7 Hi9).
  - rewrite (SG5_mem L st s j r7 r9). rewrite ScanG_mem. reflexivity.
  - rewrite (SG5_k L st s j r7 r9 H). symmetry. apply ScanG_k.
  - rewrite (SG5_halted L st s j r7 r9). symmetry. apply ScanG_halted.
  - rewrite (SG5_out L st s j r7 r9). symmetry. apply ScanG_out.
Qed.

Lemma ScanG7_step_any :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_step (ScanG6 L st s j r7 r9) = ScanG7 L st s j r7 r9.
Proof.
  intros. unfold lp_step, ScanG7.
  rewrite (ScanG6_pc L st s j r7 r9 H), (ScanG6_mem L st s j r7 r9).
  rewrite (SGI_code L j H 53 ltac:(lia)). reflexivity.
Qed.

Lemma SG1_code :
  forall L st s j r7 r9, ScanGInv L j -> CodeOKm (lp_mem (SG1 L st s j r7 r9)).
Proof. intros. rewrite SG1_mem. exact (SGI_code L j H). Qed.

Lemma SG2_code :
  forall L st s j r7 r9, ScanGInv L j -> CodeOKm (lp_mem (SG2 L st s j r7 r9)).
Proof. intros. rewrite SG2_mem. exact (SGI_code L j H). Qed.

Lemma SG3_code :
  forall L st s j r7 r9, ScanGInv L j -> CodeOKm (lp_mem (SG3 L st s j r7 r9)).
Proof. intros. rewrite SG3_mem. exact (SGI_code L j H). Qed.

Lemma SG4_code :
  forall L st s j r7 r9, ScanGInv L j -> CodeOKm (lp_mem (SG4 L st s j r7 r9)).
Proof. intros. rewrite SG4_mem. exact (SGI_code L j H). Qed.

Lemma SG5_code :
  forall L st s j r7 r9, ScanGInv L j -> CodeOKm (lp_mem (SG5 L st s j r7 r9)).
Proof. intros. rewrite SG5_mem. exact (SGI_code L j H). Qed.

Lemma SG1_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_step (ScanG7 L st s j r7 r9) = SG1 L st s j r7 r9.
Proof.
  intros. unfold lp_step, SG1.
  rewrite (ScanG7_pc_eq L st s j r7 r9 H H0), (ScanG7_mem L st s j r7 r9).
  rewrite (SGI_code L j H 54 ltac:(lia)). reflexivity.
Qed.

Lemma SG2_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_step (SG1 L st s j r7 r9) = SG2 L st s j r7 r9.
Proof.
  intros. unfold lp_step, SG2.
  rewrite (SG1_pc L st s j r7 r9 H H0), (SG1_mem L st s j r7 r9).
  rewrite (SGI_code L j H 55 ltac:(lia)). reflexivity.
Qed.

Lemma SG3_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_step (SG2 L st s j r7 r9) = SG3 L st s j r7 r9.
Proof.
  intros. unfold lp_step, SG3.
  rewrite (SG2_pc L st s j r7 r9 H H0), (SG2_mem L st s j r7 r9).
  rewrite (SGI_code L j H 56 ltac:(lia)). reflexivity.
Qed.

Lemma SG1_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run 1 (ScanG7 L st s j r7 r9) = SG1 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG7 L st s j r7 r9) (ScanG7_halted L st s j r7 r9)).
  apply (SG1_step L st s j r7 r9 H H0).
Qed.

Lemma SG2_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run 1 (SG1 L st s j r7 r9) = SG2 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (SG1 L st s j r7 r9) (SG1_halted L st s j r7 r9)).
  apply (SG2_step L st s j r7 r9 H H0).
Qed.

Lemma SG3_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run 1 (SG2 L st s j r7 r9) = SG3 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (SG2 L st s j r7 r9) (SG2_halted L st s j r7 r9)).
  apply (SG3_step L st s j r7 r9 H H0).
Qed.

Lemma SG_run_ten :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run 10 (ScanG L st s j r7 r9) = SG3 L st s j r7 r9.
Proof.
  intros L st s j r7 r9 H Hmatch.
  rewrite (lp_run_succ 9 (ScanG L st s j r7 r9) (ScanG_halted L st s j r7 r9)).
  rewrite (ScanG1_step L st s j r7 r9 H).
  rewrite (lp_run_succ 8 (ScanG1 L st s j r7 r9) (ScanG1_halted L st s j r7 r9)).
  rewrite (ScanG2_step L st s j r7 r9 H).
  rewrite (lp_run_succ 7 (ScanG2 L st s j r7 r9) (ScanG2_halted L st s j r7 r9)).
  rewrite (ScanG3_step L st s j r7 r9 H).
  rewrite (lp_run_succ 6 (ScanG3 L st s j r7 r9) (ScanG3_halted L st s j r7 r9)).
  rewrite (ScanG4_step L st s j r7 r9 H).
  rewrite (lp_run_succ 5 (ScanG4 L st s j r7 r9) (ScanG4_halted L st s j r7 r9)).
  rewrite (ScanG5_step L st s j r7 r9 H).
  rewrite (lp_run_succ 4 (ScanG5 L st s j r7 r9) (ScanG5_halted L st s j r7 r9)).
  rewrite (ScanG6_step L st s j r7 r9 H).
  rewrite (lp_run_succ 3 (ScanG6 L st s j r7 r9) (ScanG6_halted L st s j r7 r9)).
  rewrite (ScanG7_step_any L st s j r7 r9 H).
  rewrite (lp_run_succ 2 (ScanG7 L st s j r7 r9) (ScanG7_halted L st s j r7 r9)).
  rewrite (SG1_step L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succ 1 (SG1 L st s j r7 r9) (SG1_halted L st s j r7 r9)).
  rewrite (SG2_step L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succ 0 (SG2 L st s j r7 r9) (SG2_halted L st s j r7 r9)).
  rewrite (SG3_step L st s j r7 r9 H Hmatch).
  reflexivity.
Qed.

Lemma SG4_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_step (SG3 L st s j r7 r9) = SG4 L st s j r7 r9.
Proof.
  intros. unfold lp_step, SG4.
  rewrite (SG3_pc_neq L st s j r7 r9 H H0 H1), (SG3_mem L st s j r7 r9).
  rewrite (SGI_code L j H 79 ltac:(lia)). reflexivity.
Qed.

Lemma SG5_step :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_step (SG4 L st s j r7 r9) = SG5 L st s j r7 r9.
Proof.
  intros. unfold lp_step, SG5.
  rewrite (SG4_pc L st s j r7 r9 H H0 H1), (SG4_mem L st s j r7 r9).
  rewrite (SGI_code L j H 80 ltac:(lia)). reflexivity.
Qed.

Lemma SG_run_twelve_mismatch :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_run 12 (ScanG L st s j r7 r9) = SG5 L st s j r7 r9.
Proof.
  intros L st s j r7 r9 H Hmatch Hne.
  change (lp_run (10 + 2) (ScanG L st s j r7 r9) = SG5 L st s j r7 r9).
  rewrite (lp_run_add 10 2 (ScanG L st s j r7 r9)).
  2: { rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
       exact (SG3_halted L st s j r7 r9). }
  rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
  rewrite (lp_run_succ 1 (SG3 L st s j r7 r9) (SG3_halted L st s j r7 r9)).
  rewrite (SG4_step L st s j r7 r9 H Hmatch Hne).
  rewrite (lp_run_succ 0 (SG4 L st s j r7 r9) (SG4_halted L st s j r7 r9)).
  apply (SG5_step L st s j r7 r9 H Hmatch Hne).
Qed.

Lemma SG1_safe :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run_safe 1 (SG1 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply SG1_halted.
  - rewrite (SG1_pc L st s j r7 r9 H H0), (SG1_mem L st s j r7 r9).
    rewrite (SGI_code L j H 55 ltac:(lia)). reflexivity.
  - rewrite (SG1_pc L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma SG2_k_neq3 :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_k (SG2 L st s j r7 r9) <> 3.
Proof.
  intros. rewrite (SG2_k L st s j r7 r9 H H0).
  destruct (N.eqb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E.
  - destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E2.
    + cbn. intro H3. apply N.eqb_eq in E. apply N.ltb_lt in E2.
      rewrite E in E2. exact (N.lt_irrefl _ E2).
    + cbn. intro H3. discriminate H3.
  - destruct (N.ltb (N.of_nat (j mod 8)) (N.of_nat s)) eqn:E2;
      cbn; intro H3; discriminate H3.
Qed.

Lemma SG2_safe :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run_safe 1 (SG2 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply SG2_halted.
  - rewrite (SG2_pc L st s j r7 r9 H H0), (SG2_mem L st s j r7 r9).
    rewrite (SGI_code L j H 56 ltac:(lia)). reflexivity.
  - rewrite (SG2_pc L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_jmp. apply (SG2_k_neq3 L st s j r7 r9 H H0).
Qed.

Lemma SG3_safe_miss :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_run_safe 1 (SG3 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply SG3_halted.
  - rewrite (SG3_pc_neq L st s j r7 r9 H H0 H1), (SG3_mem L st s j r7 r9).
    rewrite (SGI_code L j H 79 ltac:(lia)). reflexivity.
  - rewrite (SG3_pc_neq L st s j r7 r9 H H0 H1). reflexivity.
  - apply LPInstrSide_add_local; [lia|lia|lia|lia|].
    rewrite (SG3_regN8 L st s j r7 r9 H).
    rewrite (SG3_regN13 L st s j r7 r9 H).
    rewrite Nat2N.id.
    change (j + 1 < 2 ^ 32).
    apply Nat.le_lt_trans with 256.
    + pose proof (SGI_j L j H). lia.
    + exact two32_gt_256.
Qed.

Lemma SG4_safe :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_run_safe 1 (SG4 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply SG4_halted.
  - rewrite (SG4_pc L st s j r7 r9 H H0 H1), (SG4_mem L st s j r7 r9).
    rewrite (SGI_code L j H 80 ltac:(lia)). reflexivity.
  - rewrite (SG4_pc L st s j r7 r9 H H0 H1). reflexivity.
  - apply LPInstrSide_jmp.
    rewrite (SG4_k L st s j r7 r9 H). lia.
Qed.

Print Assumptions SG3_pc_eq.
Print Assumptions SG3_pc_neq.
Print Assumptions SG5_pc.
Print Assumptions SG5_eq_ScanG_succ.
Print Assumptions SG_run_ten.
Print Assumptions SG_run_twelve_mismatch.
Lemma ScanG7_run_any :
  forall L st s j r7 r9, ScanGInv L j ->
    lp_run 1 (ScanG6 L st s j r7 r9) = ScanG7 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (ScanG6 L st s j r7 r9)
    (ScanG6_halted L st s j r7 r9)).
  apply (ScanG7_step_any L st s j r7 r9 H).
Qed.

Lemma ScanG7_safe_hit :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run_safe 1 (ScanG7 L st s j r7 r9) fixture_prog_full.
Proof.
  intros. eapply lp_run_safe_one_step.
  - apply ScanG7_halted.
  - rewrite (ScanG7_pc_eq L st s j r7 r9 H H0), (ScanG7_mem L st s j r7 r9).
    rewrite (SGI_code L j H 54 ltac:(lia)). reflexivity.
  - rewrite (ScanG7_pc_eq L st s j r7 r9 H H0). reflexivity.
  - apply LPInstrSide_ld; lia.
Qed.

Lemma SG4_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_run 1 (SG3 L st s j r7 r9) = SG4 L st s j r7 r9.
Proof.
  intros. rewrite (lp_run_succ 0 (SG3 L st s j r7 r9)
    (SG3_halted L st s j r7 r9)).
  apply (SG4_step L st s j r7 r9 H H0 H1).
Qed.

Lemma SG_safe_twelve_mismatch :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 <> s ->
    lp_run_safe 12 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 H Hmatch Hne.
  change (lp_run_safe (1 + 11) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 11).
  - apply (ScanG_safe L st s j r7 r9 H).
  - rewrite (ScanG1_run L st s j r7 r9 H).
    change (lp_run_safe (1 + 10) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 10).
    + apply (ScanG1_safe L st s j r7 r9 H).
    + rewrite (ScanG2_run L st s j r7 r9 H).
      change (lp_run_safe (1 + 9) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 9).
      * apply (ScanG2_safe L st s j r7 r9 H).
      * rewrite (ScanG3_run L st s j r7 r9 H).
        change (lp_run_safe (1 + 8) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 8).
        -- apply (ScanG3_safe L st s j r7 r9 H).
        -- rewrite (ScanG4_run L st s j r7 r9 H).
          change (lp_run_safe (1 + 7) (ScanG4 L st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_append with (a := 1) (b := 7).
          ++ apply (ScanG4_safe L st s j r7 r9 H).
          ++ rewrite (ScanG5_run L st s j r7 r9 H).
            change (lp_run_safe (1 + 6) (ScanG5 L st s j r7 r9) fixture_prog_full).
            eapply lp_run_safe_append with (a := 1) (b := 6).
            ** apply (ScanG5_safe L st s j r7 r9 H).
            ** rewrite (ScanG6_run L st s j r7 r9 H).
              change (lp_run_safe (1 + 5) (ScanG6 L st s j r7 r9) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 5).
              --- apply (ScanG6_safe L st s j r7 r9 H).
              --- rewrite (ScanG7_run_any L st s j r7 r9 H).
                change (lp_run_safe (1 + 4) (ScanG7 L st s j r7 r9) fixture_prog_full).
                eapply lp_run_safe_append with (a := 1) (b := 4).
                +++ apply (ScanG7_safe_hit L st s j r7 r9 H Hmatch).
                +++ rewrite (SG1_run L st s j r7 r9 H Hmatch).
                  change (lp_run_safe (1 + 3) (SG1 L st s j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_append with (a := 1) (b := 3).
                  *** apply (SG1_safe L st s j r7 r9 H Hmatch).
                  *** rewrite (SG2_run L st s j r7 r9 H Hmatch).
                    change (lp_run_safe (1 + 2) (SG2 L st s j r7 r9) fixture_prog_full).
                    eapply lp_run_safe_append with (a := 1) (b := 2).
                    ---- apply (SG2_safe L st s j r7 r9 H Hmatch).
                    ---- rewrite (SG3_run L st s j r7 r9 H Hmatch).
                      change (lp_run_safe (1 + 1) (SG3 L st s j r7 r9) fixture_prog_full).
                      eapply lp_run_safe_append with (a := 1) (b := 1).
                      ++++ apply (SG3_safe_miss L st s j r7 r9 H Hmatch Hne).
                      ++++ rewrite (SG4_run L st s j r7 r9 H Hmatch Hne).
                        change (lp_run_safe (1 + 0) (SG4 L st s j r7 r9) fixture_prog_full).
                        eapply lp_run_safe_append with (a := 1) (b := 0).
                        **** apply (SG4_safe L st s j r7 r9 H Hmatch Hne).
                        **** cbn. exact I.
Qed.

Lemma SG_safe_ten_hit :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st ->
    lp_run_safe 10 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 H Hmatch.
  change (lp_run_safe (1 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 1) (b := 9).
  - apply (ScanG_safe L st s j r7 r9 H).
  - rewrite (ScanG1_run L st s j r7 r9 H).
    change (lp_run_safe (1 + 8) (ScanG1 L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 1) (b := 8).
    + apply (ScanG1_safe L st s j r7 r9 H).
    + rewrite (ScanG2_run L st s j r7 r9 H).
      change (lp_run_safe (1 + 7) (ScanG2 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 1) (b := 7).
      * apply (ScanG2_safe L st s j r7 r9 H).
      * rewrite (ScanG3_run L st s j r7 r9 H).
        change (lp_run_safe (1 + 6) (ScanG3 L st s j r7 r9) fixture_prog_full).
        eapply lp_run_safe_append with (a := 1) (b := 6).
        -- apply (ScanG3_safe L st s j r7 r9 H).
        -- rewrite (ScanG4_run L st s j r7 r9 H).
          change (lp_run_safe (1 + 5) (ScanG4 L st s j r7 r9) fixture_prog_full).
          eapply lp_run_safe_append with (a := 1) (b := 5).
          ++ apply (ScanG4_safe L st s j r7 r9 H).
          ++ rewrite (ScanG5_run L st s j r7 r9 H).
            change (lp_run_safe (1 + 4) (ScanG5 L st s j r7 r9) fixture_prog_full).
            eapply lp_run_safe_append with (a := 1) (b := 4).
            ** apply (ScanG5_safe L st s j r7 r9 H).
            ** rewrite (ScanG6_run L st s j r7 r9 H).
              change (lp_run_safe (1 + 3) (ScanG6 L st s j r7 r9) fixture_prog_full).
              eapply lp_run_safe_append with (a := 1) (b := 3).
              --- apply (ScanG6_safe L st s j r7 r9 H).
              --- rewrite (ScanG7_run_any L st s j r7 r9 H).
                change (lp_run_safe (1 + 2) (ScanG7 L st s j r7 r9) fixture_prog_full).
                eapply lp_run_safe_append with (a := 1) (b := 2).
                +++ apply (ScanG7_safe_hit L st s j r7 r9 H Hmatch).
                +++ rewrite (SG1_run L st s j r7 r9 H Hmatch).
                  change (lp_run_safe (1 + 1) (SG1 L st s j r7 r9) fixture_prog_full).
                  eapply lp_run_safe_append with (a := 1) (b := 1).
                  *** apply (SG1_safe L st s j r7 r9 H Hmatch).
                  *** rewrite (SG2_run L st s j r7 r9 H Hmatch).
                    change (lp_run_safe (1 + 0) (SG2 L st s j r7 r9) fixture_prog_full).
                    eapply lp_run_safe_append with (a := 1) (b := 0).
                    ---- apply (SG2_safe L st s j r7 r9 H Hmatch).
                    ---- cbn. exact I.
Qed.

Lemma SG_hit_run :
  forall L st s j r7 r9, ScanGInv L j -> j / 8 = st -> j mod 8 = s ->
    lp_run 10 (ScanG L st s j r7 r9) = SG3 L st s j r7 r9 /\
    lp_pc (SG3 L st s j r7 r9) = 57.
Proof.
  intros. split.
  - apply (SG_run_ten L st s j r7 r9 H H0).
  - apply (SG3_pc_eq L st s j r7 r9 H H0 H1).
Qed.

Definition PreludeFrameInv (L : LPState) (head : nat) : Prop :=
  lget_regN (lp_reg L) 2 = N.of_nat head /\
  lget_regN (lp_reg L) 3 = N.of_nat (tape_lo + head) /\
  lget_regN (lp_reg L) 0 = 0%N /\
  lget_regN (lp_reg L) 15 = N.of_nat 32 /\
  head < 256.

Lemma SG3_reg7 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_reg (lp_reg (SG3 L st s j r7 r9)) 7 = j * 8 + 104.
Proof.
  intros. unfold lget_reg.
  rewrite (SG3_regN7 L st s j r7 r9 H).
  rewrite to_nat_mod32N_add_small.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id. reflexivity.
  - rewrite (scan_to_nat_shl_184 j (SGI_j L j H)). rewrite Nat2N.id.
    change (j * 8 + 104 < 2 ^ 32). apply scan_add104_lt_two32_184.
    exact (SGI_j L j H).
Qed.

Lemma SG3_regN7_N :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 7 = N.of_nat (j * 8 + 104).
Proof.
  intros. apply N2Nat.inj. rewrite Nat2N.id.
  apply (SG3_reg7 L st s j r7 r9 H).
Qed.

Lemma SG3_regN_of_L :
  forall L st s j r7 r9 i,
    ScanGInv L j ->
    i <> 1 -> i <> 4 -> i <> 8 -> i <> 7 -> i <> 9 ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) i = lget_regN (lp_reg L) i.
Proof.
  intros. unfold SG3, SG2, SG1, ScanG7, ScanG6, ScanG5, ScanG4,
    ScanG3, ScanG2, ScanG1.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite lp_exec_ld_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite lp_exec_ld_regN_neq by lia.
  rewrite lp_exec_add_regN_neq by lia.
  rewrite lp_exec_shl_regN_neq by lia.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  apply (ScanG_regN_of_L L st s j r7 r9 i H0 H1 H2 H3 H4).
Qed.

Lemma SG3_ActionInv :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    ActionInv (SG3 L st s j r7 r9) j head.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym.
  assert (Hpc : lp_pc (SG3 L st s j r7 r9) = 57)
    by (apply (SG3_pc_eq L st s j r7 r9 H Hmatch Hsym)).
  assert (Hhalt : lp_halted (SG3 L st s j r7 r9) = false)
    by (apply (SG3_halted L st s j r7 r9)).
  assert (Hlen : List.length (lp_reg (SG3 L st s j r7 r9)) = 16)
    by (apply (SG3_length L st s j r7 r9 (SGI_len L j H))).
  assert (Hwf : MemP_wf (lp_mem (SG3 L st s j r7 r9)))
    by (rewrite (SG3_mem L st s j r7 r9); apply (SGI_wf L j H)).
  assert (Hcode : CodeOKm (lp_mem (SG3 L st s j r7 r9)))
    by (rewrite (SG3_mem L st s j r7 r9); apply (SGI_code L j H)).
  assert (Htable : TableRowInv (lp_mem (SG3 L st s j r7 r9)) j)
    by (rewrite (SG3_mem L st s j r7 r9); apply (SGI_table L j H)).
  assert (Hreg7 : lget_regN (lp_reg (SG3 L st s j r7 r9)) 7 =
    N.of_nat (j * 8 + 104))
    by (apply (SG3_regN7_N L st s j r7 r9 H)).
  assert (Hreg2 : lget_regN (lp_reg (SG3 L st s j r7 r9)) 2 = N.of_nat head).
  { rewrite (SG3_regN_of_L L st s j r7 r9 2 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 HF). }
  assert (Hreg3 : lget_regN (lp_reg (SG3 L st s j r7 r9)) 3 =
    N.of_nat (tape_lo + head)).
  { rewrite (SG3_regN_of_L L st s j r7 r9 3 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 (proj2 HF)). }
  assert (Hreg0 : lget_regN (lp_reg (SG3 L st s j r7 r9)) 0 = 0%N).
  { rewrite (SG3_regN_of_L L st s j r7 r9 0 H
      ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
    apply (proj1 (proj2 (proj2 HF))). }
  assert (Hreg13 : lget_regN (lp_reg (SG3 L st s j r7 r9)) 13 = 1%N)
    by (apply (SG3_regN13 L st s j r7 r9 H)).
  assert (Hj : j < 184) by (apply (SGI_j L j H)).
  assert (Hhead : head < 256)
    by (apply (proj2 (proj2 (proj2 (proj2 HF))))).
  unfold ActionInv. tauto.
Qed.

Lemma ScanG_action_prelude_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    lp_run 16 (ScanG L st s j r7 r9) =
    A6 (SG3 L st s j r7 r9).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym.
  change (lp_run (10 + 6) (ScanG L st s j r7 r9) =
    A6 (SG3 L st s j r7 r9)).
  rewrite (lp_run_add 10 6 (ScanG L st s j r7 r9)).
  2: { rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
       exact (SG3_halted L st s j r7 r9). }
  rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
  apply (action_prelude_run (SG3 L st s j r7 r9) j head
    (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
Qed.

Lemma SG3_link :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    lget_regN (lp_reg (SG3 L st s j r7 r9)) 15 = N.of_nat 32.
Proof.
  intros L st s j r7 r9 head H HF.
  rewrite (SG3_regN_of_L L st s j r7 r9 15 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  apply (proj1 (proj2 (proj2 (proj2 HF)))).
Qed.

Lemma SG_WriteInv_move0 :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    WriteInv (DL2 (SG3 L st s j r7 r9)) j (head - 1).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3 L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_link L st s j r7 r9 head H HF)).
  destruct (action_move0_run (SG3 L st s j r7 r9) j head HA Hpos Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| wi_pc := Hpc; wi_halted := Hhalt;
    wi_len := DL2_len (SG3 L st s j r7 r9) j head HA;
    wi_wf := _; wi_code := DL2_code (SG3 L st s j r7 r9) j head HA;
    wi_table := DL2_table (SG3 L st s j r7 r9) j head HA;
    wi_reg2 := Hr2; wi_reg7 := Hr7; wi_reg15 := _; wi_reg0 := _;
    wi_j := SGI_j L j H |}.
  - rewrite (DL2_mem (SG3 L st s j r7 r9)). apply (A6_wf (SG3 L st s j r7 r9) j head HA).
  - rewrite (DL2_regN15_gen (SG3 L st s j r7 r9)). exact Hlink.
  - rewrite (DL2_regN0_gen (SG3 L st s j r7 r9)). apply (AI_reg0 (SG3 L st s j r7 r9) j head HA).
Qed.

Lemma SG_WriteInv_move1 :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    WriteInv (DM (SG3 L st s j r7 r9)) j head.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3 L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_link L st s j r7 r9 head H HF)).
  destruct (action_move1_run (SG3 L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| wi_pc := Hpc; wi_halted := Hhalt;
    wi_len := DM_len (SG3 L st s j r7 r9) j head HA;
    wi_wf := _; wi_code := DM_code (SG3 L st s j r7 r9) j head HA;
    wi_table := DM_table (SG3 L st s j r7 r9) j head HA;
    wi_reg2 := Hr2; wi_reg7 := Hr7; wi_reg15 := _; wi_reg0 := _;
    wi_j := SGI_j L j H |}.
  - rewrite (DM_mem (SG3 L st s j r7 r9)). apply (A6_wf (SG3 L st s j r7 r9) j head HA).
  - rewrite (DM_regN15_gen (SG3 L st s j r7 r9)). exact Hlink.
  - rewrite (DM_regN0_gen (SG3 L st s j r7 r9)). apply (AI_reg0 (SG3 L st s j r7 r9) j head HA).
Qed.

Lemma SG_WriteInv_move2 :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    WriteInv (DR4 (SG3 L st s j r7 r9)) j (head + 1).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hlink : lget_regN (lp_reg (SG3 L st s j r7 r9)) 15 = N.of_nat 32)
    by (apply (SG3_link L st s j r7 r9 head H HF)).
  destruct (action_move2_run (SG3 L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  refine {| wi_pc := Hpc; wi_halted := Hhalt;
    wi_len := DR4_len (SG3 L st s j r7 r9) j head HA;
    wi_wf := _; wi_code := DR4_code (SG3 L st s j r7 r9) j head HA;
    wi_table := DR4_table (SG3 L st s j r7 r9) j head HA;
    wi_reg2 := Hr2; wi_reg7 := Hr7; wi_reg15 := _; wi_reg0 := _;
    wi_j := SGI_j L j H |}.
  - rewrite (DR4_mem (SG3 L st s j r7 r9)). apply (A6_wf (SG3 L st s j r7 r9) j head HA).
  - rewrite (DR4_regN15_gen (SG3 L st s j r7 r9)). exact Hlink.
  - rewrite (DR4_regN0_gen (SG3 L st s j r7 r9)). apply (AI_reg0 (SG3 L st s j r7 r9) j head HA).
Qed.

Print Assumptions SG_safe_twelve_mismatch.
Print Assumptions SG_safe_ten_hit.
Print Assumptions SG_hit_run.
Print Assumptions ScanG_action_prelude_run.
Lemma ScanG_move0_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    lp_run 18 (ScanG L st s j r7 r9) = DL2 (SG3 L st s j r7 r9).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move0_run (SG3 L st s j r7 r9) j head HA Hpos Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_run (16 + 2) (ScanG L st s j r7 r9) =
    DL2 (SG3 L st s j r7 r9)).
  rewrite (lp_run_add 16 2 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_halted L st s j r7 r9). }
  rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Lemma ScanG_move0_halt0_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run 25 (ScanG L st s j r7 r9) =
    W7 (DL2 (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove Hhalt.
  assert (Hwrite : WriteInv (DL2 (SG3 L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0 L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove)).
  change (lp_run (18 + 7) (ScanG L st s j r7 r9) =
    W7 (DL2 (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 18 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move0_run (SG3 L st s j r7 r9) j head HA Hpos Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
  apply (writeback_halt0_run (DL2 (SG3 L st s j r7 r9)) j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move1_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    lp_run 20 (ScanG L st s j r7 r9) = DM (SG3 L st s j r7 r9).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move1_run (SG3 L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_run (16 + 4) (ScanG L st s j r7 r9) =
    DM (SG3 L st s j r7 r9)).
  rewrite (lp_run_add 16 4 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_halted L st s j r7 r9). }
  rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Lemma ScanG_move2_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    lp_run 20 (ScanG L st s j r7 r9) = DR4 (SG3 L st s j r7 r9).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  destruct (action_move2_run (SG3 L st s j r7 r9) j head HA Hmove)
    as [Hrun [Hpc [Hhalt [Hr2 Hr7]]]].
  change (lp_run (16 + 4) (ScanG L st s j r7 r9) =
    DR4 (SG3 L st s j r7 r9)).
  rewrite (lp_run_add 16 4 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
       exact (SG3_halted L st s j r7 r9). }
  rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
  exact Hrun.
Qed.

Lemma ScanG_move0_halt1_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run 27 (ScanG L st s j r7 r9) =
    WH3 (DL2 (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove Hhalt.
  assert (Hwrite : WriteInv (DL2 (SG3 L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0 L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove)).
  change (lp_run (18 + 9) (ScanG L st s j r7 r9) =
    WH3 (DL2 (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 18 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move0_run (SG3 L st s j r7 r9) j head HA Hpos Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
  apply (writeback_halt1_run (DL2 (SG3 L st s j r7 r9)) j (head - 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt0_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run 27 (ScanG L st s j r7 r9) =
    W7 (DM (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInv (DM (SG3 L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run (20 + 7) (ScanG L st s j r7 r9) =
    W7 (DM (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 20 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move1_run (SG3 L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt0_run (DM (SG3 L st s j r7 r9)) j head Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt1_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run 29 (ScanG L st s j r7 r9) =
    WH3 (DM (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInv (DM (SG3 L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run (20 + 9) (ScanG L st s j r7 r9) =
    WH3 (DM (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 20 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move1_run (SG3 L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt1_run (DM (SG3 L st s j r7 r9)) j head Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt0_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run 27 (ScanG L st s j r7 r9) =
    W7 (DR4 (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInv (DR4 (SG3 L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run (20 + 7) (ScanG L st s j r7 r9) =
    W7 (DR4 (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 20 7 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move2_run (SG3 L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt0_run (DR4 (SG3 L st s j r7 r9)) j (head + 1) Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt1_run :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run 29 (ScanG L st s j r7 r9) =
    WH3 (DR4 (SG3 L st s j r7 r9)).
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (Hwrite : WriteInv (DR4 (SG3 L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run (20 + 9) (ScanG L st s j r7 r9) =
    WH3 (DR4 (SG3 L st s j r7 r9))).
  rewrite (lp_run_add 20 9 (ScanG L st s j r7 r9)).
  2: { rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
       assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
         by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
       destruct (action_move2_run (SG3 L st s j r7 r9) j head HA Hmove)
         as [Hrun [Hpc [Hh [Hr2 Hr7]]]].
       exact Hh. }
  rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
  apply (writeback_halt1_run (DR4 (SG3 L st s j r7 r9)) j (head + 1) Hwrite Hhalt).
Qed.

Lemma ScanGInv_of_all :
  forall L j0 j, ScanGInv L j0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    j < 184 -> ScanGInv L j.
Proof.
  intros L j0 j H Hall Hj.
  destruct H as [Hh [Hlen [Hwf [Hcode [_ [H5 [H6 [H13 _]]]]]]]].
  unfold ScanGInv.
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

Lemma ScanG_cycle_run_mismatch :
  forall L st s j r7 r9,
    ScanGInv L j -> j / 8 <> st -> j + 1 < 184 ->
    exists r7' r9',
      lp_run 9 (ScanG L st s j r7 r9) = ScanG L st s (j + 1) r7' r9'.
Proof.
  intros L st s j r7 r9 H Hne Hj.
  exists (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 7),
         (lget_regN (lp_reg (ScanG7 L st s j r7 r9)) 9).
  rewrite (ScanG_run_nine_mismatch L st s j r7 r9 H Hne).
  apply (ScanG9_eq_ScanG_succ L st s j r7 r9 H Hne Hj).
Qed.

Lemma ScanG_cycle_run_symbol_mismatch :
  forall L st s j r7 r9,
    ScanGInv L j -> j / 8 = st -> j mod 8 <> s -> j + 1 < 184 ->
    exists r7' r9',
      lp_run 12 (ScanG L st s j r7 r9) = ScanG L st s (j + 1) r7' r9'.
Proof.
  intros L st s j r7 r9 H Hmatch Hne Hj.
  exists (lget_regN (lp_reg (SG3 L st s j r7 r9)) 7),
         (lget_regN (lp_reg (SG3 L st s j r7 r9)) 9).
  rewrite (SG_run_twelve_mismatch L st s j r7 r9 H Hmatch Hne).
  apply (SG5_eq_ScanG_succ L st s j r7 r9 H Hmatch Hne Hj).
Qed.

Lemma ScanG_skip_mismatch_run :
  forall n L st s j r7 r9,
    j + n < 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    ScanGInv L j ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    exists r7' r9',
      lp_run (9 * n) (ScanG L st s j r7 r9) =
      ScanG L st s (j + n) r7' r9'.
Proof.
  induction n as [|n IH]; intros L st s j r7 r9 Hbound Hmis Hinv Hall.
  - exists r7, r9. cbn. rewrite Nat.add_0_r. reflexivity.
  - assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    assert (Hj1 : j + 1 < 184) by lia.
    destruct (ScanG_cycle_run_mismatch L st s j r7 r9 Hinv Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hle : j + 1 + n < 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    assert (Hinv1 : ScanGInv L (j + 1))
      by (apply (ScanGInv_of_all L j (j + 1)); [exact Hinv|exact Hall|lia]).
    destruct (IH L st s (j + 1) r7' r9' Hle Hmis' Hinv1 Hall)
      as [r7'' [r9'' Hrun']].
    exists r7'', r9''.
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 9 (9 * n) (ScanG L st s j r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st s (j + 1) r7' r9'). }
    rewrite Hrun, Hrun'.
    replace (j + S n) with (j + 1 + n) by lia. reflexivity.
Qed.

Lemma ScanG_search_from_run :
  forall d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInv L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    exists r7' r9',
      lp_run (12 * d + 10)
        (ScanG L st (k + d) (8 * st + k) r7 r9) =
      SG3 L st (k + d) (8 * st + k + d) r7' r9'.
Proof.
  induction d as [|d IH]; intros k L st r7 r9 Hst Hkd Hinv Hall.
  - exists r7, r9.
    replace (k + 0) with k by lia.
    replace (8 * st + k + 0) with (8 * st + k) by lia.
    replace (12 * 0 + 10) with 10 by lia.
    apply (SG_run_ten L st k (8 * st + k) r7 r9 Hinv).
    apply (div8_add st k); lia.
  - assert (Hk : k < 8) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). lia. }
    assert (Hj1 : 8 * st + k + 1 < 184) by lia.
    destruct (ScanG_cycle_run_symbol_mismatch L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInv L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_all L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    destruct (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall)
      as [r7'' [r9'' Hsearch]].
    exists r7'', r9''.
    assert (Hfuel : 12 * S d + 10 = 12 + (12 * d + 10)) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 12 (12 * d + 10)
      (ScanG L st (k + S d) (8 * st + k) r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st (k + S d) (8 * st + k + 1) r7' r9'). }
    rewrite Hrun.
    replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
    replace (k + S d) with (k + 1 + d) by lia.
    replace (8 * st + k + S d) with (8 * st + (k + 1) + d) by lia.
    exact Hsearch.
Qed.

Lemma ScanG_search_run :
  forall L st s r7 r9,
    st < 23 -> s < 8 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    exists r7' r9',
      lp_run (9 * (8 * st) + (12 * s + 10))
        (ScanG L st s 0 r7 r9) =
      SG3 L st s (8 * st + s) r7' r9'.
Proof.
  intros L st s r7 r9 Hst Hs Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_run (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInv L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_all L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  destruct (ScanG_search_from_run s 0 L st r7' r9' Hst ltac:(lia) Hinv0 Hall)
    as [r7'' [r9'' Hsearch]].
  exists r7'', r9''.
  rewrite (lp_run_add (9 * (8 * st)) (12 * s + 10)
    (ScanG L st s 0 r7 r9)).
  2: { rewrite Hskiprun.
       apply (ScanG_halted L st s (0 + 8 * st) r7' r9'). }
  rewrite Hskiprun.
  replace (0 + 8 * st) with (8 * st + 0) by lia.
  replace (0 + s) with s in Hsearch by lia.
  replace (8 * st + 0 + s) with (8 * st + s) in Hsearch by lia.
  exact Hsearch.
Qed.

Lemma ScanG_search_row_from_run :
  forall d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInv L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    exists r7' r9',
      lp_run (12 * d)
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
    destruct (ScanG_cycle_run_symbol_mismatch L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInv L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_all L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    destruct (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall)
      as [r7'' [r9'' Hsearch]].
    exists r7'', r9''.
    assert (Hfuel : 12 * S d = 12 + 12 * d) by lia.
    rewrite Hfuel.
    rewrite (lp_run_add 12 (12 * d)
      (ScanG L st (k + S d) (8 * st + k) r7 r9)).
    2: { rewrite Hrun.
         apply (ScanG_halted L st (k + S d) (8 * st + k + 1) r7' r9'). }
    rewrite Hrun.
    replace (k + S d) with (k + 1 + d) by lia.
    replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
    replace (8 * st + k + S d) with (8 * st + (k + 1) + d) by lia.
    exact Hsearch.
Qed.

Lemma ScanG_search_row_run :
  forall L st s r7 r9,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    exists r7' r9',
      lp_run (9 * (8 * st) + 12 * s)
        (ScanG L st s 0 r7 r9) =
      ScanG L st s (8 * st + s) r7' r9'.
Proof.
  intros L st s r7 r9 Hst Hs Hj Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_run (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInv L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_all L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  destruct (ScanG_search_row_from_run s 0 L st r7' r9'
    Hst ltac:(lia) Hinv0 Hall) as [r7'' [r9'' Hsearch]].
  exists r7'', r9''.
  rewrite (lp_run_add (9 * (8 * st)) (12 * s)
    (ScanG L st s 0 r7 r9)).
  2: { rewrite Hskiprun.
       apply (ScanG_halted L st s (0 + 8 * st) r7' r9'). }
  rewrite Hskiprun.
  replace (0 + 8 * st) with (8 * st + 0) by lia.
  replace (0 + s) with s in Hsearch by lia.
  replace (8 * st + 0 + s) with (8 * st + s) in Hsearch by lia.
  exact Hsearch.
Qed.

Definition BodyPost (L X : LPState) : Prop :=
  lp_pc X = 32 /\
  lp_halted X = false /\
  List.length (lp_reg X) = 16 /\
  CodeOKm (lp_mem X) /\
  lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 /\
  lget_regN (lp_reg X) 13 = N.of_nat 1 /\
  lget_regN (lp_reg X) 0 = 0%N /\
  lget_regN (lp_reg X) 15 = N.of_nat 32.

Lemma W7_reg0 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (W7 X)) 0 = 0%N.
Proof.
  intros. unfold W7.
  change (lget_regN (lp_reg (W6 X)) 0 = 0%N).
  apply (W6_reg0 X j nh H).
Qed.

Lemma W7_reg15 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (W7 X)) 15 = N.of_nat 32.
Proof.
  intros. unfold W7.
  change (lget_regN (lp_reg (W6 X)) 15 = N.of_nat 32).
  apply (W6_reg15 X j nh H).
Qed.

Lemma WH3_reg0 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH3 X)) 0 = 0%N.
Proof.
  intros. unfold WH3.
  change (lget_regN (lp_reg (WH2 X)) 0 = 0%N).
  unfold WH2.
  change (lget_regN (lp_reg (WH1 X)) 0 = 0%N).
  apply (WH1_reg0 X j nh H).
Qed.

Lemma WH3_reg15 :
  forall X j nh, WriteInv X j nh ->
    lget_regN (lp_reg (WH3 X)) 15 = N.of_nat 32.
Proof.
  intros. unfold WH3.
  change (lget_regN (lp_reg (WH2 X)) 15 = N.of_nat 32).
  apply (WH2_reg15 X j nh H).
Qed.

Lemma W7_body_post :
  forall L X j nh,
    WriteInv X j nh ->
    lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 ->
    lget_regN (lp_reg X) 13 = N.of_nat 1 ->
    BodyPost L (W7 X).
Proof.
  intros L X j nh HW H11 H13. unfold BodyPost.
  split; [apply (W7_pc X j nh HW)|].
  split; [apply (W7_halted X j nh HW)|].
  split; [apply (W7_len X j nh HW)|].
  split; [apply (W7_code X j nh HW)|].
  split.
  - rewrite (W7_regN11 X). exact H11.
  - split.
    + rewrite (W7_regN13 X). exact H13.
    + split.
      * apply (W7_reg0 X j nh HW).
      * apply (W7_reg15 X j nh HW).
Qed.

Lemma WH3_body_post :
  forall L X j nh,
    WriteInv X j nh ->
    lget_regN (lp_reg X) 11 = lget_regN (lp_reg L) 11 ->
    lget_regN (lp_reg X) 13 = N.of_nat 1 ->
    BodyPost L (WH3 X).
Proof.
  intros L X j nh HW H11 H13. unfold BodyPost.
  split; [apply (WH3_pc X j nh HW)|].
  split; [apply (WH3_halted X j nh HW)|].
  split; [apply (WH3_len X j nh HW)|].
  split; [apply (WH3_code X j nh HW)|].
  split.
  - rewrite (WH3_regN11 X). exact H11.
  - split.
    + rewrite (WH3_regN13 X). exact H13.
    + split.
      * apply (WH3_reg0 X j nh HW).
      * apply (WH3_reg15 X j nh HW).
Qed.

Lemma DL2_SG3_regN11 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (DL2 (SG3 L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DL2_regN11_gen (SG3 L st s j r7 r9)).
  rewrite (SG3_regN_of_L L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DM_SG3_regN11 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (DM (SG3 L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DM_regN11_gen (SG3 L st s j r7 r9)).
  rewrite (SG3_regN_of_L L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DR4_SG3_regN11 :
  forall L st s j r7 r9, ScanGInv L j ->
    lget_regN (lp_reg (DR4 (SG3 L st s j r7 r9))) 11 =
    lget_regN (lp_reg L) 11.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DR4_regN11_gen (SG3 L st s j r7 r9)).
  rewrite (SG3_regN_of_L L st s j r7 r9 11 H
    ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia) ltac:(lia)).
  reflexivity.
Qed.

Lemma DL2_SG3_regN13 :
  forall L st s j r7 r9,
    ScanGInv L j ->
    lget_regN (lp_reg (DL2 (SG3 L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DL2_regN13_gen (SG3 L st s j r7 r9)).
  apply (SG3_regN13 L st s j r7 r9 H).
Qed.

Lemma DM_SG3_regN13 :
  forall L st s j r7 r9,
    ScanGInv L j ->
    lget_regN (lp_reg (DM (SG3 L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DM_regN13_gen (SG3 L st s j r7 r9)).
  apply (SG3_regN13 L st s j r7 r9 H).
Qed.

Lemma DR4_SG3_regN13 :
  forall L st s j r7 r9,
    ScanGInv L j ->
    lget_regN (lp_reg (DR4 (SG3 L st s j r7 r9))) 13 = N.of_nat 1.
Proof.
  intros L st s j r7 r9 H.
  rewrite (DR4_regN13_gen (SG3 L st s j r7 r9)).
  apply (SG3_regN13 L st s j r7 r9 H).
Qed.

Lemma ScanG_search_move0_halt0_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    0 < head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 25)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hpos Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7 (DL2 (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 25
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move0_halt0_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hpos Hmove Hhalt).
  - apply (W7_body_post L (DL2 (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head - 1)).
    + apply (SG_WriteInv_move0 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hpos Hmove).
    + apply DL2_SG3_regN11. exact Hinvj.
    + apply (DL2_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move0_halt1_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    0 < head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 27)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hpos Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3 (DL2 (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move0_halt1_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hpos Hmove Hhalt).
  - apply (WH3_body_post L (DL2 (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head - 1)).
    + apply (SG_WriteInv_move0 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hpos Hmove).
    + apply DL2_SG3_regN11. exact Hinvj.
    + apply (DL2_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move1_halt0_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 27)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7 (DM (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move1_halt0_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (W7_body_post L (DM (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) head).
    + apply (SG_WriteInv_move1 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DM_SG3_regN11. exact Hinvj.
    + apply (DM_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move1_halt1_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 29)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3 (DM (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 29
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move1_halt1_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (WH3_body_post L (DM (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) head).
    + apply (SG_WriteInv_move1 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DM_SG3_regN11. exact Hinvj.
    + apply (DM_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move2_halt0_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 = 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 27)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (W7 (DR4 (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 27
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move2_halt0_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (W7_body_post L (DR4 (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head + 1)).
    + apply (SG_WriteInv_move2 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DR4_SG3_regN11. exact Hinvj.
    + apply (DR4_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Lemma ScanG_search_move2_halt1_run :
  forall L st s r7 r9 head,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    PreludeFrameInv L head ->
    nth 3 (nth (8 * st + s) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * st + s) fixture_table []) 0 <> 0 ->
    exists X,
      lp_run (9 * (8 * st) + 12 * s + 29)
        (ScanG L st s 0 r7 r9) = X /\ BodyPost L X.
Proof.
  intros L st s r7 r9 head Hst Hs Hj Hinv Hall HF Hmove Hhalt.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hsearch]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  assert (Hmatchj : (8 * st + s) / 8 = st) by (apply (div8_add st s); lia).
  assert (Hsymj : (8 * st + s) mod 8 = s) by (apply (mod8_add st s); lia).
  exists (WH3 (DR4 (SG3 L st s (8 * st + s) r7' r9'))).
  split.
  - rewrite (lp_run_add (9 * (8 * st) + 12 * s) 29
      (ScanG L st s 0 r7 r9)).
    2: { rewrite Hsearch.
         apply (ScanG_halted L st s (8 * st + s) r7' r9'). }
    rewrite Hsearch.
    apply (ScanG_move2_halt1_run L st s (8 * st + s) r7' r9' head
      Hinvj HF Hmatchj Hsymj Hmove Hhalt).
  - apply (WH3_body_post L (DR4 (SG3 L st s (8 * st + s) r7' r9'))
      (8 * st + s) (head + 1)).
    + apply (SG_WriteInv_move2 L st s (8 * st + s) r7' r9' head
        Hinvj HF Hmatchj Hsymj Hmove).
    + apply DR4_SG3_regN11. exact Hinvj.
    + apply (DR4_SG3_regN13 L st s (8 * st + s) r7' r9'). exact Hinvj.
Qed.

Print Assumptions ScanG_search_run.
Print Assumptions ScanG_search_move2_halt1_run.
Print Assumptions SG_WriteInv_move0.
Print Assumptions ScanG_move0_halt0_run.
Print Assumptions ScanG_move1_halt0_run.
Print Assumptions ScanG_move2_halt1_run.

(** ** Generic scan safety for arbitrary states and symbols

    [ScanG] is the memory- and head-parameterized scan head.  The run
    lemmas above skip mismatching state rows and mismatching symbol
    columns for an arbitrary [st < 23] and [s < 8].  The following
    mirror those inductions at the [lp_run_safe] level, so the safety
    frontier is no longer tied to the fixture's state 5. *)

Lemma ScanG_skip_mismatch_safe :
  forall n L st s j r7 r9,
    j + n < 184 ->
    (forall k, k < n -> (j + k) / 8 <> st) ->
    ScanGInv L j ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lp_run_safe (9 * n) (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  induction n as [|n IH]; intros L st s j r7 r9 Hbound Hmis Hinv Hall.
  - cbn. exact I.
  - assert (Hne : j / 8 <> st).
    { pose proof (Hmis 0 ltac:(lia)) as H0.
      replace (j + 0) with j in H0 by lia. exact H0. }
    assert (Hj1 : j + 1 < 184) by lia.
    destruct (ScanG_cycle_run_mismatch L st s j r7 r9 Hinv Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hle : j + 1 + n < 184) by lia.
    assert (Hmis' : forall k, k < n -> ((j + 1) + k) / 8 <> st).
    { intros k Hk. replace ((j + 1) + k) with (j + (k + 1)) by lia.
      apply Hmis. lia. }
    assert (Hinv1 : ScanGInv L (j + 1))
      by (apply (ScanGInv_of_all L j (j + 1)); [exact Hinv|exact Hall|lia]).
    assert (Hfuel : 9 * S n = 9 + 9 * n) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 9) (b := 9 * n).
    + apply (ScanG_safe_nine_mismatch L st s j r7 r9 Hinv Hne).
    + rewrite Hrun. apply (IH L st s (j + 1) r7' r9' Hle Hmis' Hinv1 Hall).
Qed.

Lemma ScanG_search_from_safe :
  forall d k L st r7 r9,
    st < 23 -> k + d < 8 ->
    ScanGInv L (8 * st + k) ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lp_run_safe (12 * d)
      (ScanG L st (k + d) (8 * st + k) r7 r9) fixture_prog_full.
Proof.
  induction d as [|d IH]; intros k L st r7 r9 Hst Hkd Hinv Hall.
  - replace (k + 0) with k by lia.
    replace (12 * 0) with 0 by lia.
    cbn. exact I.
  - assert (Hk : k < 8) by lia.
    assert (Hne : (8 * st + k) mod 8 <> k + S d).
    { rewrite (mod8_add st k Hk). lia. }
    assert (Hj1 : 8 * st + k + 1 < 184) by lia.
    destruct (ScanG_cycle_run_symbol_mismatch L st (k + S d)
      (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne Hj1)
      as [r7' [r9' Hrun]].
    assert (Hinv1 : ScanGInv L (8 * st + (k + 1))).
    { replace (8 * st + (k + 1)) with (8 * st + k + 1) by lia.
      apply (ScanGInv_of_all L (8 * st + k) (8 * st + k + 1));
        [exact Hinv|exact Hall|lia]. }
    assert (Hfuel : 12 * S d = 12 + 12 * d) by lia.
    rewrite Hfuel.
    eapply lp_run_safe_append with (a := 12) (b := 12 * d).
    + apply (SG_safe_twelve_mismatch L st (k + S d)
        (8 * st + k) r7 r9 Hinv (div8_add st k Hk) Hne).
    + rewrite Hrun.
      replace (k + S d) with (k + 1 + d) by lia.
      replace (8 * st + k + 1) with (8 * st + (k + 1)) by lia.
      apply (IH (k + 1) L st r7' r9' Hst ltac:(lia) Hinv1 Hall).
Qed.

Lemma ScanG_search_row_safe :
  forall L st s r7 r9,
    st < 23 -> s < 8 -> 8 * st + s < 184 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lp_run_safe (9 * (8 * st) + 12 * s)
      (ScanG L st s 0 r7 r9) fixture_prog_full.
Proof.
  intros L st s r7 r9 Hst Hs Hj Hinv Hall.
  assert (Hskip : forall k, k < 8 * st -> (0 + k) / 8 <> st).
  { intros k Hk. apply div8_ne_of_lt. exact Hk. }
  assert (Hbound : 0 + 8 * st < 184) by lia.
  destruct (ScanG_skip_mismatch_run (8 * st) L st s 0 r7 r9
    Hbound Hskip Hinv Hall) as [r7' [r9' Hskiprun]].
  assert (Hinv0 : ScanGInv L (8 * st + 0)).
  { replace (8 * st + 0) with (0 + 8 * st) by lia.
    apply (ScanGInv_of_all L 0 (0 + 8 * st));
      [exact Hinv|exact Hall|lia]. }
  eapply lp_run_safe_append with (a := 9 * (8 * st)) (b := 12 * s).
  - apply (ScanG_skip_mismatch_safe (8 * st) L st s 0 r7 r9
      Hbound Hskip Hinv Hall).
  - rewrite Hskiprun.
    replace (0 + 8 * st) with (8 * st + 0) by lia.
    replace (0 + s) with s by lia.
    apply (ScanG_search_from_safe s 0 L st r7' r9' Hst ltac:(lia) Hinv0 Hall).
Qed.

Theorem ScanG_search_safe :
  forall L st s r7 r9,
    st < 23 -> s < 8 ->
    ScanGInv L 0 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lp_run_safe (9 * (8 * st) + 12 * s + 10)
      (ScanG L st s 0 r7 r9) fixture_prog_full.
Proof.
  intros L st s r7 r9 Hst Hs Hinv Hall.
  assert (Hj : 8 * st + s < 184) by lia.
  destruct (ScanG_search_row_run L st s r7 r9 Hst Hs Hj Hinv Hall)
    as [r7' [r9' Hrun]].
  assert (Hinvj : ScanGInv L (8 * st + s)).
  { apply (ScanGInv_of_all L 0 (8 * st + s));
      [exact Hinv|exact Hall|lia]. }
  eapply lp_run_safe_append with
    (a := 9 * (8 * st) + 12 * s) (b := 10).
  - apply (ScanG_search_row_safe L st s r7 r9 Hst Hs Hj Hinv Hall).
  - rewrite Hrun.
    apply (SG_safe_ten_hit L st s (8 * st + s) r7' r9' Hinvj).
    apply (div8_add st s); exact Hs.
Qed.

Print Assumptions ScanG_skip_mismatch_safe.
Print Assumptions ScanG_search_from_safe.
Print Assumptions ScanG_search_row_safe.
Print Assumptions ScanG_search_safe.

(** ** Full scan-plus-action safety

    These are the [lp_run_safe] counterparts of the six
    [ScanG_move*_run] lemmas: ten steps for the symbol hit, six for the
    action prelude, two/four for the direction branch, and seven/nine
    for the writeback. *)

Lemma ScanG_move0_halt0_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 25 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DL2 (SG3 L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0 L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove)).
  change (lp_run_safe (18 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 18) (b := 7).
  - change (lp_run_safe (10 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 10) (b := 8).
    + apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
    + rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
      change (lp_run_safe (6 + 2) (SG3 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 6) (b := 2).
      * apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
      * rewrite (action_prelude_run (SG3 L st s j r7 r9) j head HA).
        apply (action_move0_safe (SG3 L st s j r7 r9) j head HA Hpos Hmove).
  - rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
    apply (writeback_halt0_safe (DL2 (SG3 L st s j r7 r9)) j (head - 1)
      Hwrite Hhalt).
Qed.

Lemma ScanG_move0_halt1_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    0 < head -> nth 3 (nth j fixture_table []) 0 = 0 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DL2 (SG3 L st s j r7 r9)) j (head - 1))
    by (apply (SG_WriteInv_move0 L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove)).
  change (lp_run_safe (18 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 18) (b := 9).
  - change (lp_run_safe (10 + 8) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 10) (b := 8).
    + apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
    + rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
      change (lp_run_safe (6 + 2) (SG3 L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 6) (b := 2).
      * apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
      * rewrite (action_prelude_run (SG3 L st s j r7 r9) j head HA).
        apply (action_move0_safe (SG3 L st s j r7 r9) j head HA Hpos Hmove).
  - rewrite (ScanG_move0_run L st s j r7 r9 head H HF Hmatch Hsym Hpos Hmove).
    apply (writeback_halt1_safe (DL2 (SG3 L st s j r7 r9)) j (head - 1)
      Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt0_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DM (SG3 L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run_safe (20 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 20) (b := 7).
  - change (lp_run_safe (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 16) (b := 4).
    + change (lp_run_safe (10 + 6) (ScanG L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 10) (b := 6).
      * apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
        apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
      apply (action_move1_safe (SG3 L st s j r7 r9) j head HA Hmove).
  - rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt0_safe (DM (SG3 L st s j r7 r9)) j head
      Hwrite Hhalt).
Qed.

Lemma ScanG_move1_halt1_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 1 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 29 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DM (SG3 L st s j r7 r9)) j head)
    by (apply (SG_WriteInv_move1 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run_safe (20 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 20) (b := 9).
  - change (lp_run_safe (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 16) (b := 4).
    + change (lp_run_safe (10 + 6) (ScanG L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 10) (b := 6).
      * apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
        apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
      apply (action_move1_safe (SG3 L st s j r7 r9) j head HA Hmove).
  - rewrite (ScanG_move1_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt1_safe (DM (SG3 L st s j r7 r9)) j head
      Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt0_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 = 0 ->
    lp_run_safe 27 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DR4 (SG3 L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run_safe (20 + 7) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 20) (b := 7).
  - change (lp_run_safe (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 16) (b := 4).
    + change (lp_run_safe (10 + 6) (ScanG L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 10) (b := 6).
      * apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
        apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
      apply (action_move2_safe (SG3 L st s j r7 r9) j head HA Hmove).
  - rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt0_safe (DR4 (SG3 L st s j r7 r9)) j (head + 1)
      Hwrite Hhalt).
Qed.

Lemma ScanG_move2_halt1_safe :
  forall L st s j r7 r9 head,
    ScanGInv L j -> PreludeFrameInv L head ->
    j / 8 = st -> j mod 8 = s ->
    nth 3 (nth j fixture_table []) 0 = 2 ->
    nth 5 (nth j fixture_table []) 0 <> 0 ->
    lp_run_safe 29 (ScanG L st s j r7 r9) fixture_prog_full.
Proof.
  intros L st s j r7 r9 head H HF Hmatch Hsym Hmove Hhalt.
  assert (HA : ActionInv (SG3 L st s j r7 r9) j head)
    by (apply (SG3_ActionInv L st s j r7 r9 head H HF Hmatch Hsym)).
  assert (Hwrite : WriteInv (DR4 (SG3 L st s j r7 r9)) j (head + 1))
    by (apply (SG_WriteInv_move2 L st s j r7 r9 head H HF Hmatch Hsym Hmove)).
  change (lp_run_safe (20 + 9) (ScanG L st s j r7 r9) fixture_prog_full).
  eapply lp_run_safe_append with (a := 20) (b := 9).
  - change (lp_run_safe (16 + 4) (ScanG L st s j r7 r9) fixture_prog_full).
    eapply lp_run_safe_append with (a := 16) (b := 4).
    + change (lp_run_safe (10 + 6) (ScanG L st s j r7 r9) fixture_prog_full).
      eapply lp_run_safe_append with (a := 10) (b := 6).
      * apply (SG_safe_ten_hit L st s j r7 r9 H Hmatch).
      * rewrite (SG_run_ten L st s j r7 r9 H Hmatch).
        apply (action_prelude_safe (SG3 L st s j r7 r9) j head HA).
    + rewrite (ScanG_action_prelude_run L st s j r7 r9 head H HF Hmatch Hsym).
      apply (action_move2_safe (SG3 L st s j r7 r9) j head HA Hmove).
  - rewrite (ScanG_move2_run L st s j r7 r9 head H HF Hmatch Hsym Hmove).
    apply (writeback_halt1_safe (DR4 (SG3 L st s j r7 r9)) j (head + 1)
      Hwrite Hhalt).
Qed.

Print Assumptions ScanG_move0_halt0_safe.
Print Assumptions ScanG_move1_halt0_safe.
Print Assumptions ScanG_move2_halt0_safe.
Print Assumptions ScanG_move0_halt1_safe.
Print Assumptions ScanG_move1_halt1_safe.
Print Assumptions ScanG_move2_halt1_safe.
