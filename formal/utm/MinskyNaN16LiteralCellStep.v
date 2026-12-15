(** * The comparison half of one pc18 iteration *)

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
  MinskyNaN16LiteralCellCheck MinskyNaN16LiteralCellLoop.

Lemma dec18 : nth_error fixture_prog_full 18 = Some (pLD 1 3 0).
Proof. vm_compute. reflexivity. Qed.
Lemma dec19 : nth_error fixture_prog_full 19 = Some (pLD 2 4 0).
Proof. vm_compute. reflexivity. Qed.
Lemma dec20 : nth_error fixture_prog_full 20 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec21 : nth_error fixture_prog_full 21 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.

Definition C1 (L : LPState) : LPState := lp_exec L (pLD 1 3 0).
Definition C2 (L : LPState) : LPState := lp_exec (C1 L) (pLD 2 4 0).
Definition C3 (L : LPState) : LPState := lp_exec (C2 L) (pCMP 1 2).
Definition C4 (L : LPState) : LPState := lp_exec (C3 L) (pJMP pNE 96).

Lemma cell_compare_step :
  forall Y k L,
    k < 73 ->
    CellInv Y k L ->
    cell_eq Y k ->
    lp_run 4 L = C4 L /\
    lp_pc (C4 L) = 22 /\
    lp_halted (C4 L) = false /\
    lp_k (C4 L) = 2 /\
    lget_regN (lp_reg (C4 L)) 1 =
      word_payload (mem_get (lp_mem Y) (4224 + k)) /\
    lget_regN (lp_reg (C4 L)) 2 =
      word_payload (mem_get (lp_mem Y) (1576 + k)) /\
    lget_regN (lp_reg (C4 L)) 1 = lget_regN (lp_reg (C4 L)) 2 /\
    lp_mem (C4 L) = lp_mem Y /\
    CodeOKm (lp_mem (C4 L)) /\
    List.length (lp_reg (C4 L)) = 16.
Proof.
  intros Y k L Hk Hinv Hcell.
  assert (Hlen : List.length (lp_reg L) = 16) by exact (ci_len Hinv).
  assert (Hr3 : lget_reg (lp_reg L) 3 = 4224 + k).
  { unfold lget_reg. rewrite (ci_r3 Hinv). apply Nat2N.id. }
  assert (Hr4 : lget_reg (lp_reg L) 4 = 1576 + k).
  { unfold lget_reg. rewrite (ci_r4 Hinv). apply Nat2N.id. }
  assert (Hhalt1 : lp_halted (C1 L) = false).
  { unfold C1. rewrite lp_exec_ld_halted. exact (ci_halted Hinv). }
  assert (Hmem1 : lp_mem (C1 L) = lp_mem Y).
  { unfold C1. rewrite literal_lp_mem_pLD. exact (ci_mem Hinv). }
  assert (Hcode1 : CodeOKm (lp_mem (C1 L))).
  { rewrite Hmem1, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc1 : lp_pc (C1 L) = 19).
  { unfold C1. rewrite lp_exec_ld_pc, (ci_pc Hinv). reflexivity. }
  assert (Hstep1 : lp_step L = C1 L).
  { unfold C1. eapply lp_step_decode.
    - exact (ci_pc Hinv). - lia. - exact (ci_code Hinv). - exact dec18. }
  assert (Hr1_1 : lget_regN (lp_reg (C1 L)) 1 =
      word_payload (mem_get (lp_mem Y) (4224 + k))).
  { unfold C1.
    rewrite (lp_exec_ld_regN_eq L 1 3 0) by (rewrite Hlen; lia).
    rewrite Hr3. replace (4224 + k + 0) with (4224 + k) by lia.
    rewrite (ci_mem Hinv). reflexivity. }
  assert (Hhalt2 : lp_halted (C2 L) = false).
  { unfold C2. rewrite lp_exec_ld_halted. exact Hhalt1. }
  assert (Hmem2 : lp_mem (C2 L) = lp_mem Y).
  { unfold C2. rewrite literal_lp_mem_pLD. exact Hmem1. }
  assert (Hcode2 : CodeOKm (lp_mem (C2 L))).
  { rewrite Hmem2, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc2 : lp_pc (C2 L) = 20).
  { unfold C2. rewrite lp_exec_ld_pc, Hpc1. reflexivity. }
  assert (Hstep2 : lp_step (C1 L) = C2 L).
  { unfold C2. eapply lp_step_decode.
    - exact Hpc1. - lia. - exact Hcode1. - exact dec19. }
  assert (Hr4_1 : lget_reg (lp_reg (C1 L)) 4 = 1576 + k).
  { unfold C1. unfold lget_reg.
    rewrite (lp_exec_ld_regN_neq L 1 3 0 4) by lia.
    exact Hr4. }
  assert (Hr2_2 : lget_regN (lp_reg (C2 L)) 2 =
      word_payload (mem_get (lp_mem Y) (1576 + k))).
  { unfold C2.
    rewrite (lp_exec_ld_regN_eq (C1 L) 2 4 0)
      by (unfold C1; rewrite lp_exec_reg_length; rewrite Hlen; lia).
    rewrite Hr4_1. replace (1576 + k + 0) with (1576 + k) by lia.
    rewrite Hmem1. reflexivity. }
  assert (Hr1_2 : lget_regN (lp_reg (C2 L)) 1 =
      word_payload (mem_get (lp_mem Y) (4224 + k))).
  { unfold C2.
    rewrite (lp_exec_ld_regN_neq (C1 L) 2 4 0 1) by lia.
    exact Hr1_1. }
  assert (Hhalt3 : lp_halted (C3 L) = false).
  { unfold C3. rewrite lp_exec_cmp_halted. exact Hhalt2. }
  assert (Hmem3 : lp_mem (C3 L) = lp_mem Y).
  { unfold C3. rewrite literal_lp_mem_pCMP. exact Hmem2. }
  assert (Hcode3 : CodeOKm (lp_mem (C3 L))).
  { rewrite Hmem3, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc3 : lp_pc (C3 L) = 21).
  { unfold C3. rewrite lp_exec_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (C3 L) = 2).
  { unfold C3. rewrite lp_exec_cmp_k.
    rewrite Hr1_2, Hr2_2.
    unfold cell_eq in Hcell. rewrite Hcell.
    rewrite N_eqb_self, N_ltb_self. reflexivity. }
  assert (Hstep3 : lp_step (C2 L) = C3 L).
  { unfold C3. eapply lp_step_decode.
    - exact Hpc2. - lia. - exact Hcode2. - exact dec20. }
  assert (Hhalt4 : lp_halted (C4 L) = false).
  { unfold C4. rewrite lp_exec_jmp_halted. exact Hhalt3. }
  assert (Hmem4 : lp_mem (C4 L) = lp_mem Y).
  { unfold C4. rewrite literal_lp_mem_pJMP. exact Hmem3. }
  assert (Hcode4 : CodeOKm (lp_mem (C4 L))).
  { rewrite Hmem4, <- (ci_mem Hinv). exact (ci_code Hinv). }
  assert (Hpc4 : lp_pc (C4 L) = 22).
  { unfold C4. rewrite lp_exec_jmp_pc, Hk3, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute; reflexivity. }
  assert (Hstep4 : lp_step (C3 L) = C4 L).
  { unfold C4. eapply lp_step_decode.
    - exact Hpc3. - lia. - exact Hcode3. - exact dec21. }
  assert (Hrun : lp_run 4 L = C4 L).
  { change (lp_run (S 3) L = C4 L).
    rewrite (lp_run_succ 3 L (ci_halted Hinv)), Hstep1.
    change (lp_run 3 (C1 L) = C4 L).
    rewrite (lp_run_succ 2 (C1 L) Hhalt1), Hstep2.
    change (lp_run 2 (C2 L) = C4 L).
    rewrite (lp_run_succ 1 (C2 L) Hhalt2), Hstep3.
    change (lp_run 1 (C3 L) = C4 L).
    rewrite (lp_run_succ 0 (C3 L) Hhalt3), Hstep4.
    reflexivity. }
  split; [exact Hrun|].
  split; [exact Hpc4|].
  split; [exact Hhalt4|].
  split; [unfold C4; rewrite lp_exec_jmp_k; exact Hk3|].
  split.
  - unfold C4, C3, C2.
    rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
    rewrite (lp_exec_ld_regN_neq (C1 L) 2 4 0 1) by lia.
    exact Hr1_1.
  - split.
    + unfold C4, C3.
      rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
      exact Hr2_2.
    + split.
      * unfold C4, C3.
        rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
        rewrite Hr2_2.
        unfold C2.
        rewrite (lp_exec_ld_regN_neq (C1 L) 2 4 0 1) by lia.
        rewrite Hr1_1.
        unfold cell_eq in Hcell. rewrite Hcell. reflexivity.
      * split.
        -- unfold C4, C3, C2, C1.
           rewrite literal_lp_mem_pJMP.
           rewrite literal_lp_mem_pCMP.
           rewrite literal_lp_mem_pLD.
           rewrite literal_lp_mem_pLD.
           exact (ci_mem Hinv).
        -- split.
           ++ unfold C4, C3, C2, C1.
              rewrite literal_lp_mem_pJMP.
              rewrite literal_lp_mem_pCMP.
              rewrite literal_lp_mem_pLD.
              rewrite literal_lp_mem_pLD.
              exact (ci_code Hinv).
           ++ unfold C4, C3, C2, C1.
              repeat rewrite lp_exec_reg_length. exact Hlen.
Qed.

Print Assumptions cell_compare_step.
