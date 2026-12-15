(** * The arithmetic/back-edge half of one cell iteration *)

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
  MinskyChartEncoding MinskyChartScan MinskyNaN16Universality
  MinskyNaN16LiteralScan MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralActionPrelude MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep
  MinskyNaN16LiteralLoopHalt MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralSetup MinskyNaN16LiteralFixture
  MinskyNaN16LiteralReturn MinskyNaN16LiteralSelfTest
  MinskyNaN16LiteralCellCheck MinskyNaN16LiteralCellLoop
  MinskyNaN16LiteralCellStep.

Lemma dec22 : nth_error fixture_prog_full 22 = Some (pADD 3 3 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec23 : nth_error fixture_prog_full 23 = Some (pADD 4 4 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec24 : nth_error fixture_prog_full 24 = Some (pSUB 5 5 13).
Proof. vm_compute. reflexivity. Qed.
Lemma dec25 : nth_error fixture_prog_full 25 = Some (pJMP pNE 18).
Proof. vm_compute. reflexivity. Qed.

Lemma C4_regN_other :
  forall L i, i <> 1 -> i <> 2 ->
    lget_regN (lp_reg (C4 L)) i = lget_regN (lp_reg L) i.
Proof.
  intros L i H1 H2.
  unfold C4, C3, C2.
  rewrite lp_exec_jmp_regN, lp_exec_cmp_regN.
  rewrite (lp_exec_ld_regN_neq (C1 L) 2 4 0 i) by lia.
  unfold C1.
  rewrite (lp_exec_ld_regN_neq L 1 3 0 i) by lia.
  reflexivity.
Qed.

Definition A1 (L : LPState) : LPState := lp_exec (C4 L) (pADD 3 3 13).
Definition A2 (L : LPState) : LPState := lp_exec (A1 L) (pADD 4 4 13).
Definition A3 (L : LPState) : LPState := lp_exec (A2 L) (pSUB 5 5 13).
Definition A4 (L : LPState) : LPState := lp_exec (A3 L) (pJMP pNE 18).

Print Assumptions C4_regN_other.

Lemma A3_regN_other_from_C4 :
  forall L i, i <> 3 -> i <> 4 -> i <> 5 ->
    lget_regN (lp_reg (A3 L)) i = lget_regN (lp_reg (C4 L)) i.
Proof.
  intros L i H3 H4 H5.
  unfold A3.
  rewrite (lp_exec_sub_regN_neq (A2 L) 5 5 13 i) by lia.
  unfold A2.
  rewrite (lp_exec_add_regN_neq (A1 L) 4 4 13 i) by lia.
  unfold A1.
  rewrite (lp_exec_add_regN_neq (C4 L) 3 3 13 i) by lia.
  reflexivity.
Qed.

Lemma N_eqb_nat_zero_false :
  forall n, 0 < n -> N.eqb (N.of_nat n) 0%N = false.
Proof.
  intros n Hn. apply N.eqb_neq. intro H.
  apply (f_equal N.to_nat) in H. rewrite Nat2N.id in H. cbn in H. lia.
Qed.

Lemma two32_gt_4352 : 4352 < 2 ^ 32.
Proof.
  apply Nat.lt_trans with (2 ^ 13).
  - vm_compute. lia.
  - apply Nat.pow_lt_mono_r; lia.
Qed.

Lemma N_ltb_nat_one_false :
  forall n, 1 <= n -> N.ltb (N.of_nat n) 1%N = false.
Proof.
  intros n Hn.
  destruct n as [|m]; [lia|].
  rewrite Nat2N.inj_succ.
  apply N.ltb_ge.
  replace 1%N with (N.succ 0) by reflexivity.
  apply (proj1 (N.succ_le_mono 0 (N.of_nat m))).
  apply N.le_0_l.
Qed.

Lemma cell_arith_base :
  forall Y k L,
    k < 73 ->
    CellInv Y k L ->
    lp_pc (C4 L) = 22 ->
    lp_k (C4 L) = 2 ->
    lp_halted (C4 L) = false ->
    List.length (lp_reg (C4 L)) = 16 ->
    CodeOKm (lp_mem (C4 L)) ->
    lp_run 3 (C4 L) = A3 L /\
    lget_regN (lp_reg (A3 L)) 3 = N.of_nat (4224 + (k + 1)) /\
    lget_regN (lp_reg (A3 L)) 4 = N.of_nat (1576 + (k + 1)) /\
    lget_regN (lp_reg (A3 L)) 5 = N.of_nat (73 - (k + 1)) /\
    lp_k (A3 L) =
      pack_k (N.eqb (N.of_nat (73 - (k + 1))) 0%N)
             (N.ltb (N.of_nat (73 - k)) 1%N) /\
    lget_regN (lp_reg (A3 L)) 0 = 0%N /\
    lget_regN (lp_reg (A3 L)) 13 = 1%N /\
    lget_regN (lp_reg (A3 L)) 15 = N.of_nat 7 /\
    lp_pc (A3 L) = 25 /\
    lp_halted (A3 L) = false /\
    lp_mem (A3 L) = lp_mem Y /\
    CodeOKm (lp_mem (A3 L)) /\
    List.length (lp_reg (A3 L)) = 16.
Proof.
  intros Y k L Hk73 Hinv Hpc4 Hk4 Hhalt4 Hlen4 Hcode4.
  assert (Hr3_4 : lget_regN (lp_reg (C4 L)) 3 = N.of_nat (4224 + k)).
  { rewrite (C4_regN_other L 3) by lia. exact (ci_r3 Hinv). }
  assert (Hr4_4 : lget_regN (lp_reg (C4 L)) 4 = N.of_nat (1576 + k)).
  { rewrite (C4_regN_other L 4) by lia. exact (ci_r4 Hinv). }
  assert (Hr5_4 : lget_regN (lp_reg (C4 L)) 5 = N.of_nat (73 - k)).
  { rewrite (C4_regN_other L 5) by lia. exact (ci_r5 Hinv). }
  assert (Hr0_4 : lget_regN (lp_reg (C4 L)) 0 = 0%N).
  { rewrite (C4_regN_other L 0) by lia. exact (ci_r0 Hinv). }
  assert (Hr13_4 : lget_regN (lp_reg (C4 L)) 13 = 1%N).
  { rewrite (C4_regN_other L 13) by lia. exact (ci_r13 Hinv). }
  assert (Hr15_4 : lget_regN (lp_reg (C4 L)) 15 = N.of_nat 7).
  { rewrite (C4_regN_other L 15) by lia. exact (ci_r15 Hinv). }
  assert (Hmem4 : lp_mem (C4 L) = lp_mem Y).
  { unfold C4, C3, C2, C1.
    rewrite literal_lp_mem_pJMP.
    rewrite literal_lp_mem_pCMP.
    rewrite literal_lp_mem_pLD.
    rewrite literal_lp_mem_pLD.
    exact (ci_mem Hinv). }
  assert (Hhalt1 : lp_halted (A1 L) = false).
  { unfold A1. rewrite lp_exec_add_halted. exact Hhalt4. }
  assert (Hmem1 : lp_mem (A1 L) = lp_mem Y).
  { unfold A1. rewrite literal_lp_mem_pADD. exact Hmem4. }
  assert (Hcode1 : CodeOKm (lp_mem (A1 L))).
  { rewrite Hmem1, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc1 : lp_pc (A1 L) = 23).
  { unfold A1. rewrite lp_exec_add_pc, Hpc4. reflexivity. }
  assert (Hstep1 : lp_step (C4 L) = A1 L).
  { unfold A1. eapply lp_step_decode.
    - exact Hpc4. - lia. - exact Hcode4. - exact dec22. }
  assert (Hr3_1 : lget_regN (lp_reg (A1 L)) 3 = N.of_nat (4224 + (k + 1))).
  { unfold A1.
    rewrite (lp_exec_add_regN_eq (C4 L) 3 3 13) by (rewrite Hlen4; lia).
    rewrite Hr3_4, Hr13_4.
    rewrite (mod32N_succ_one (4224 + k)) by (apply Nat.lt_trans with 4352; [lia|exact two32_gt_4352]).
    replace (4224 + k + 1) with (4224 + (k + 1)) by lia. reflexivity. }
  assert (Hhalt2 : lp_halted (A2 L) = false).
  { unfold A2. rewrite lp_exec_add_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem (A2 L) = lp_mem Y).
  { unfold A2. rewrite literal_lp_mem_pADD. exact Hmem1. }
  assert (Hcode2 : CodeOKm (lp_mem (A2 L))).
  { rewrite Hmem2, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc2 : lp_pc (A2 L) = 24).
  { unfold A2. rewrite lp_exec_add_pc, Hpc1. reflexivity. }
  assert (Hstep2 : lp_step (A1 L) = A2 L).
  { unfold A2. eapply lp_step_decode.
    - exact Hpc1. - lia. - exact Hcode1. - exact dec23. }
  assert (Hr13_1 : lget_regN (lp_reg (A1 L)) 13 = 1%N).
  { unfold A1. rewrite (lp_exec_add_regN_neq (C4 L) 3 3 13 13) by lia.
    exact Hr13_4. }
  assert (Hr4_2 : lget_regN (lp_reg (A2 L)) 4 = N.of_nat (1576 + (k + 1))).
  { unfold A2.
    rewrite (lp_exec_add_regN_eq (A1 L) 4 4 13)
      by (unfold A1; rewrite lp_exec_reg_length; rewrite Hlen4; lia).
    unfold A1.
    rewrite (lp_exec_add_regN_neq (C4 L) 3 3 13 4) by lia.
    rewrite (lp_exec_add_regN_neq (C4 L) 3 3 13 13) by lia.
    rewrite Hr4_4, Hr13_4.
    rewrite (mod32N_succ_one (1576 + k)) by (apply Nat.lt_trans with 4352; [lia|exact two32_gt_4352]).
    replace (1576 + k + 1) with (1576 + (k + 1)) by lia. reflexivity. }
  assert (Hr3_2 : lget_regN (lp_reg (A2 L)) 3 = N.of_nat (4224 + (k + 1))).
  { unfold A2. rewrite (lp_exec_add_regN_neq (A1 L) 4 4 13 3) by lia.
    exact Hr3_1. }
  assert (Hhalt3 : lp_halted (A3 L) = false).
  { unfold A3. rewrite lp_exec_sub_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem (A3 L) = lp_mem Y).
  { unfold A3. rewrite lp_exec_sub_mem. exact Hmem2. }
  assert (Hcode3 : CodeOKm (lp_mem (A3 L))).
  { rewrite Hmem3, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc3 : lp_pc (A3 L) = 25).
  { unfold A3. rewrite lp_exec_sub_pc, Hpc2. reflexivity. }
  assert (Hstep3 : lp_step (A2 L) = A3 L).
  { unfold A3. eapply lp_step_decode.
    - exact Hpc2. - lia. - exact Hcode2. - exact dec24. }
  assert (Hr13_2 : lget_regN (lp_reg (A2 L)) 13 = 1%N).
  { unfold A2. rewrite (lp_exec_add_regN_neq (A1 L) 4 4 13 13) by lia.
    exact Hr13_1. }
  assert (Hr5_2 : lget_regN (lp_reg (A2 L)) 5 = N.of_nat (73 - k)).
  { unfold A2. rewrite (lp_exec_add_regN_neq (A1 L) 4 4 13 5) by lia.
    unfold A1. rewrite (lp_exec_add_regN_neq (C4 L) 3 3 13 5) by lia.
    exact Hr5_4. }
  assert (Hr5_3 : lget_regN (lp_reg (A3 L)) 5 = N.of_nat (73 - (k + 1))).
  { unfold A3.
    rewrite (lp_exec_sub_regN_eq (A2 L) 5 5 13)
      by (unfold A2; unfold A1; repeat rewrite lp_exec_reg_length;
          rewrite Hlen4; lia).
    rewrite Hr5_2, Hr13_2.
    rewrite (sub32N_pred (73 - k)) by (first [lia | apply Nat.lt_trans with 256; [lia|exact two32_gt_256]]).
    replace (73 - k - 1) with (73 - (k + 1)) by lia. reflexivity. }
  assert (HkA3 : lp_k (A3 L) =
      pack_k (N.eqb (N.of_nat (73 - (k + 1))) 0%N)
             (N.ltb (N.of_nat (73 - k)) 1%N)).
  { unfold A3. rewrite lp_exec_sub_k.
    rewrite Hr5_2, Hr13_2.
    rewrite (sub32N_pred (73 - k))
      by (first [lia | apply Nat.lt_trans with 256;
                  [lia|exact two32_gt_256]]).
    replace (73 - k - 1) with (73 - (k + 1)) by lia. reflexivity. }
  assert (Hr3_3 : lget_regN (lp_reg (A3 L)) 3 = N.of_nat (4224 + (k + 1))).
  { unfold A3. rewrite (lp_exec_sub_regN_neq (A2 L) 5 5 13 3) by lia.
    exact Hr3_2. }
  assert (Hr4_3 : lget_regN (lp_reg (A3 L)) 4 = N.of_nat (1576 + (k + 1))).
  { unfold A3. rewrite (lp_exec_sub_regN_neq (A2 L) 5 5 13 4) by lia.
    exact Hr4_2. }
  assert (Hr0_3 : lget_regN (lp_reg (A3 L)) 0 = 0%N).
  { rewrite (A3_regN_other_from_C4 L 0) by lia.
    rewrite (C4_regN_other L 0) by lia. exact (ci_r0 Hinv). }
  assert (Hr13_3 : lget_regN (lp_reg (A3 L)) 13 = 1%N).
  { rewrite (A3_regN_other_from_C4 L 13) by lia.
    rewrite (C4_regN_other L 13) by lia. exact (ci_r13 Hinv). }
  assert (Hr15_3 : lget_regN (lp_reg (A3 L)) 15 = N.of_nat 7).
  { rewrite (A3_regN_other_from_C4 L 15) by lia.
    rewrite (C4_regN_other L 15) by lia. exact (ci_r15 Hinv). }
  assert (Hlen3 : List.length (lp_reg (A3 L)) = 16).
  { unfold A3, A2, A1. repeat rewrite lp_exec_reg_length. exact Hlen4. }
  assert (Hrun : lp_run 3 (C4 L) = A3 L).
  { change (lp_run (S 2) (C4 L) = A3 L).
    rewrite (lp_run_succ 2 (C4 L) Hhalt4), Hstep1.
    change (lp_run 2 (A1 L) = A3 L).
    rewrite (lp_run_succ 1 (A1 L) Hhalt1), Hstep2.
    change (lp_run 1 (A2 L) = A3 L).
    rewrite (lp_run_succ 0 (A2 L) Hhalt2), Hstep3.
    reflexivity. }
  split; [exact Hrun|].
  split; [exact Hr3_3|].
  split; [exact Hr4_3|].
  split; [exact Hr5_3|].
  split; [exact HkA3|].
  split; [exact Hr0_3|].
  split; [exact Hr13_3|].
  split; [exact Hr15_3|].
  split; [exact Hpc3|].
  split; [exact Hhalt3|].
  split; [exact Hmem3|].
  split; [exact Hcode3|exact Hlen3].
Qed.

Print Assumptions cell_arith_base.

Lemma cell_arith_iter :
  forall Y k L,
    k < 72 ->
    CellInv Y k L ->
    cell_eq Y k ->
    lp_pc (C4 L) = 22 ->
    lp_k (C4 L) = 2 ->
    lp_halted (C4 L) = false ->
    List.length (lp_reg (C4 L)) = 16 ->
    CodeOKm (lp_mem (C4 L)) ->
    exists L', lp_run 4 (C4 L) = L' /\ CellInv Y (k + 1) L'.
Proof.
  intros Y k L Hk72 Hinv Hcell Hpc4 Hk4 Hhalt4 Hlen4 Hcode4.
  destruct (cell_arith_base Y k L ltac:(lia) Hinv Hpc4 Hk4 Hhalt4 Hlen4 Hcode4)
    as [Hrun3 Hrest].
  destruct Hrest as [Hr3 Hrest].
  destruct Hrest as [Hr4 Hrest].
  destruct Hrest as [Hr5 Hrest].
  destruct Hrest as [HkA3 Hrest].
  destruct Hrest as [Hr0 Hrest].
  destruct Hrest as [Hr13 Hrest].
  destruct Hrest as [Hr15 Hrest].
  destruct Hrest as [Hpc3 Hrest].
  destruct Hrest as [Hhalt3 Hrest].
  destruct Hrest as [Hmem3 Hrest].
  destruct Hrest as [Hcode3 Hlen3].
  assert (Hflag0 : lp_k (A3 L) = 0).
  { rewrite HkA3.
    rewrite N_eqb_nat_zero_false by lia.
    rewrite N_ltb_nat_one_false by lia.
    reflexivity. }
  assert (HhaltA : lp_halted (A4 L) = false).
  { unfold A4. rewrite lp_exec_jmp_halted. exact Hhalt3. }
  assert (HpcA : lp_pc (A4 L) = 18).
  { unfold A4. rewrite lp_exec_jmp_pc, Hflag0, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute; reflexivity. }
  assert (Hstep : lp_step (A3 L) = A4 L).
  { unfold A4. eapply lp_step_decode.
    - exact Hpc3. - lia. - exact Hcode3. - exact dec25. }
  assert (Hrun1 : lp_run 1 (A3 L) = A4 L).
  { rewrite (lp_run_succ 0 (A3 L) Hhalt3). exact Hstep. }
  assert (Hrun4 : lp_run 4 (C4 L) = A4 L).
  { change (lp_run (3 + 1) (C4 L) = A4 L).
    rewrite (lp_run_add 3 1 (C4 L)).
    2: { rewrite Hrun3. exact Hhalt3. }
    rewrite Hrun3. exact Hrun1. }
  exists (A4 L). split; [exact Hrun4|].
  refine {| ci_pc := HpcA;
            ci_halted := HhaltA;
            ci_mem := _;
            ci_r3 := _;
            ci_r4 := _;
            ci_r5 := _;
            ci_r0 := _;
            ci_r13 := _;
            ci_r15 := _;
            ci_code := _;
            ci_len := _ |}.
  - unfold A4. rewrite literal_lp_mem_pJMP. exact Hmem3.
  - unfold A4. rewrite lp_exec_jmp_regN. exact Hr3.
  - unfold A4. rewrite lp_exec_jmp_regN. exact Hr4.
  - unfold A4. rewrite lp_exec_jmp_regN. exact Hr5.
  - unfold A4. rewrite lp_exec_jmp_regN.
    rewrite (A3_regN_other_from_C4 L 0) by lia.
    rewrite (C4_regN_other L 0) by lia. exact (ci_r0 Hinv).
  - unfold A4. rewrite lp_exec_jmp_regN.
    rewrite (A3_regN_other_from_C4 L 13) by lia.
    rewrite (C4_regN_other L 13) by lia. exact (ci_r13 Hinv).
  - unfold A4. rewrite lp_exec_jmp_regN.
    rewrite (A3_regN_other_from_C4 L 15) by lia.
    rewrite (C4_regN_other L 15) by lia. exact (ci_r15 Hinv).
  - unfold A4. rewrite literal_lp_mem_pJMP.
    rewrite Hmem3, <- (ci_mem Hinv). exact (ci_code Hinv).
  - unfold A4. rewrite lp_exec_reg_length. exact Hlen3.
Qed.

Lemma cell_arith_last :
  forall Y L,
    CellInv Y 72 L ->
    cell_eq Y 72 ->
    lp_pc (C4 L) = 22 ->
    lp_k (C4 L) = 2 ->
    lp_halted (C4 L) = false ->
    List.length (lp_reg (C4 L)) = 16 ->
    CodeOKm (lp_mem (C4 L)) ->
    exists L',
      lp_run 4 (C4 L) = L' /\
      lp_pc L' = 26 /\ lp_halted L' = false /\
      lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
      List.length (lp_reg L') = 16.
Proof.
  intros Y L Hinv Hcell Hpc4 Hk4 Hhalt4 Hlen4 Hcode4.
  destruct (cell_arith_base Y 72 L ltac:(lia) Hinv Hpc4 Hk4 Hhalt4 Hlen4 Hcode4)
    as [Hrun3 Hrest].
  destruct Hrest as [Hr3 Hrest].
  destruct Hrest as [Hr4 Hrest].
  destruct Hrest as [Hr5 Hrest].
  destruct Hrest as [HkA3 Hrest].
  destruct Hrest as [Hr0 Hrest].
  destruct Hrest as [Hr13 Hrest].
  destruct Hrest as [Hr15 Hrest].
  destruct Hrest as [Hpc3 Hrest].
  destruct Hrest as [Hhalt3 Hrest].
  destruct Hrest as [Hmem3 Hrest].
  destruct Hrest as [Hcode3 Hlen3].
  assert (Hflag2 : lp_k (A3 L) = 2).
  { rewrite HkA3. vm_compute. reflexivity. }
  assert (HhaltA : lp_halted (A4 L) = false).
  { unfold A4. rewrite lp_exec_jmp_halted. exact Hhalt3. }
  assert (HpcA : lp_pc (A4 L) = 26).
  { unfold A4. rewrite lp_exec_jmp_pc, Hflag2, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute; reflexivity. }
  assert (Hstep : lp_step (A3 L) = A4 L).
  { unfold A4. eapply lp_step_decode.
    - exact Hpc3. - lia. - exact Hcode3. - exact dec25. }
  assert (Hrun1 : lp_run 1 (A3 L) = A4 L).
  { rewrite (lp_run_succ 0 (A3 L) Hhalt3). exact Hstep. }
  assert (Hrun4 : lp_run 4 (C4 L) = A4 L).
  { change (lp_run (3 + 1) (C4 L) = A4 L).
    rewrite (lp_run_add 3 1 (C4 L)).
    2: { rewrite Hrun3. exact Hhalt3. }
    rewrite Hrun3. exact Hrun1. }
  exists (A4 L). split; [exact Hrun4|].
  split; [exact HpcA|].
  split; [exact HhaltA|].
  split.
  - unfold A4. rewrite literal_lp_mem_pJMP. exact Hmem3.
  - split.
    + unfold A4. rewrite literal_lp_mem_pJMP.
      rewrite Hmem3, <- (ci_mem Hinv). exact (ci_code Hinv).
    + unfold A4. rewrite lp_exec_reg_length. exact Hlen3.
Qed.

Print Assumptions cell_arith_iter.
Print Assumptions cell_arith_last.

Lemma cell_iter :
  forall Y k L,
    k < 72 ->
    CellInv Y k L ->
    cell_eq Y k ->
    exists L', lp_run 8 L = L' /\ CellInv Y (k + 1) L'.
Proof.
  intros Y k L Hk72 Hinv Hcell.
  destruct (cell_compare_step Y k L ltac:(lia) Hinv Hcell)
    as [Hrun4 Hrest].
  destruct Hrest as [Hpc4 Hrest].
  destruct Hrest as [Hhalt4 Hrest].
  destruct Hrest as [Hk4 Hrest].
  destruct Hrest as [Hr1 Hrest].
  destruct Hrest as [Hr2 Hrest].
  destruct Hrest as [Hr12 Hrest].
  destruct Hrest as [Hmem4 Hrest].
  destruct Hrest as [Hcode4 Hlen4].
  destruct (cell_arith_iter Y k L Hk72 Hinv Hcell
    Hpc4 Hk4 Hhalt4 Hlen4 Hcode4) as [L' [Hrun4' Hinv']].
  exists L'. split.
  - change (lp_run (4 + 4) L = L').
    rewrite (lp_run_add 4 4 L).
    2: { rewrite Hrun4. exact Hhalt4. }
    rewrite Hrun4. exact Hrun4'.
  - exact Hinv'.
Qed.

Lemma cell_last :
  forall Y L,
    CellInv Y 72 L ->
    cell_eq Y 72 ->
    exists L',
      lp_run 8 L = L' /\
      lp_pc L' = 26 /\ lp_halted L' = false /\
      lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
      List.length (lp_reg L') = 16.
Proof.
  intros Y L Hinv Hcell.
  destruct (cell_compare_step Y 72 L ltac:(lia) Hinv Hcell)
    as [Hrun4 Hrest].
  destruct Hrest as [Hpc4 Hrest].
  destruct Hrest as [Hhalt4 Hrest].
  destruct Hrest as [Hk4 Hrest].
  destruct Hrest as [Hr1 Hrest].
  destruct Hrest as [Hr2 Hrest].
  destruct Hrest as [Hr12 Hrest].
  destruct Hrest as [Hmem4 Hrest].
  destruct Hrest as [Hcode4 Hlen4].
  destruct (cell_arith_last Y L Hinv Hcell
    Hpc4 Hk4 Hhalt4 Hlen4 Hcode4)
    as [L' [Hrun4' [Hpc [Hhalt [Hmem [Hcode Hlen]]]]]].
  exists L'. split.
  - change (lp_run (4 + 4) L = L').
    rewrite (lp_run_add 4 4 L).
    2: { rewrite Hrun4. exact Hhalt4. }
    rewrite Hrun4. exact Hrun4'.
  - split; [exact Hpc|].
    split; [exact Hhalt|].
    split; [exact Hmem|].
    split; [exact Hcode|exact Hlen].
Qed.

Theorem cell_loop_all :
  forall Y,
    (forall k, k < 73 -> cell_eq Y k) ->
    forall L,
      CellInv Y 0 L ->
      exists L',
        lp_run (8 * 73) L = L' /\
        lp_pc L' = 26 /\ lp_halted L' = false /\
        lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
        List.length (lp_reg L') = 16.
Proof.
  intros Y Hcell L Hinv.
  apply (cell_loop Y Hcell
    (fun k L Hk Hinv Hcell => cell_iter Y k L Hk Hinv Hcell)
    (fun L Hinv Hcell => cell_last Y L Hinv Hcell) L Hinv).
Qed.

Print Assumptions cell_iter.
Print Assumptions cell_last.
Print Assumptions cell_loop_all.
