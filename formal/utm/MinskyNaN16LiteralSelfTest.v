(** * The first main-program self-test check *)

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
  MinskyNaN16LiteralReturn.

Lemma lp_step_decode :
  forall L pc ins,
    lp_pc L = pc -> pc < 99 -> CodeOKm (lp_mem L) ->
    nth_error fixture_prog_full pc = Some ins ->
    lp_step L = lp_exec L ins.
Proof.
  intros L pc ins Hpc Hlt Hcode Hdec.
  unfold lp_step. rewrite Hpc.
  unfold CodeOKm in Hcode. rewrite (Hcode pc Hlt). rewrite Hdec.
  reflexivity.
Qed.

Lemma dec7 : nth_error fixture_prog_full 7 = Some (pLD 1 0 100).
Proof. vm_compute. reflexivity. Qed.
Lemma dec8 : nth_error fixture_prog_full 8 = Some (pMOVI 2 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec9 : nth_error fixture_prog_full 9 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec10 : nth_error fixture_prog_full 10 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.

Definition T1 (Y : LPState) : LPState := lp_exec Y (pLD 1 0 100).
Definition T2 (Y : LPState) : LPState := lp_exec (T1 Y) (pMOVI 2 2).
Definition T3 (Y : LPState) : LPState := lp_exec (T2 Y) (pCMP 1 2).
Definition T4 (Y : LPState) : LPState := lp_exec (T3 Y) (pJMP pNE 96).

Theorem selftest_state_check :
  forall Y,
    lp_pc Y = 7 ->
    lp_halted Y = false ->
    List.length (lp_reg Y) = 16 ->
    CodeOKm (lp_mem Y) ->
    lget_regN (lp_reg Y) 0 = 0%N ->
    lget_regN (lp_reg Y) 13 = 1%N ->
    word_payload (mem_get (lp_mem Y) 100) = N.of_nat 2 ->
    lp_run 4 Y = T4 Y /\
    lp_pc (T4 Y) = 11 /\
    lp_halted (T4 Y) = false /\
    lget_regN (lp_reg (T4 Y)) 1 = N.of_nat 2 /\
    lget_regN (lp_reg (T4 Y)) 2 = N.of_nat 2 /\
    lget_regN (lp_reg (T4 Y)) 0 = 0%N /\
    lget_regN (lp_reg (T4 Y)) 13 = 1%N /\
    lp_mem (T4 Y) = lp_mem Y /\
    CodeOKm (lp_mem (T4 Y)) /\
    List.length (lp_reg (T4 Y)) = 16.
Proof.
  intros Y Hpc Hhalt Hlen Hcode Hr0 Hr13 H100.
  assert (Hhalt1 : lp_halted (T1 Y) = false).
  { unfold T1. rewrite lp_exec_ld_halted. exact Hhalt. }
  assert (Hcode1 : CodeOKm (lp_mem (T1 Y))).
  { unfold T1. rewrite literal_lp_mem_pLD. exact Hcode. }
  assert (Hpc1 : lp_pc (T1 Y) = 8).
  { unfold T1. rewrite lp_exec_ld_pc, Hpc. reflexivity. }
  assert (Hstep1 : lp_step Y = T1 Y).
  { unfold T1. eapply lp_step_decode.
    - exact Hpc. - lia. - exact Hcode. - exact dec7. }
  assert (Hhalt2 : lp_halted (T2 Y) = false).
  { unfold T2. rewrite lp_exec_movi_halted. exact Hhalt1. }
  assert (Hcode2 : CodeOKm (lp_mem (T2 Y))).
  { unfold T2. rewrite literal_lp_mem_pMOVI. exact Hcode1. }
  assert (Hpc2 : lp_pc (T2 Y) = 9).
  { unfold T2. rewrite lp_exec_movi_pc, Hpc1. reflexivity. }
  assert (Hstep2 : lp_step (T1 Y) = T2 Y).
  { unfold T2. eapply lp_step_decode.
    - exact Hpc1. - lia. - exact Hcode1. - exact dec8. }
  assert (Hhalt3 : lp_halted (T3 Y) = false).
  { unfold T3. rewrite lp_exec_cmp_halted. exact Hhalt2. }
  assert (Hcode3 : CodeOKm (lp_mem (T3 Y))).
  { unfold T3. rewrite literal_lp_mem_pCMP. exact Hcode2. }
  assert (Hpc3 : lp_pc (T3 Y) = 10).
  { unfold T3. rewrite lp_exec_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (T3 Y) = 2).
  { unfold T3, T2, T1.
    rewrite lp_exec_cmp_k.
    rewrite (lp_exec_movi_regN_eq (lp_exec Y (pLD 1 0 100)) 2 2)
      by (rewrite lp_exec_reg_length; rewrite Hlen; lia).
    rewrite (lp_exec_movi_regN_neq (lp_exec Y (pLD 1 0 100)) 2 2 1)
      by lia.
    rewrite (lp_exec_ld_regN_eq Y 1 0 100) by (rewrite Hlen; lia).
    assert (Hl0 : lget_reg (lp_reg Y) 0 = 0).
    { unfold lget_reg. rewrite Hr0. reflexivity. }
    rewrite Hl0. replace (0 + 100) with 100 by lia. rewrite H100.
    rewrite N_eqb_self, N_ltb_self. reflexivity. }
  assert (Hstep3 : lp_step (T2 Y) = T3 Y).
  { unfold T3. eapply lp_step_decode.
    - exact Hpc2. - lia. - exact Hcode2. - exact dec9. }
  assert (Hhalt4 : lp_halted (T4 Y) = false).
  { unfold T4. rewrite lp_exec_jmp_halted. exact Hhalt3. }
  assert (Hcode4 : CodeOKm (lp_mem (T4 Y))).
  { unfold T4. rewrite literal_lp_mem_pJMP. exact Hcode3. }
  assert (Hpc4 : lp_pc (T4 Y) = 11).
  { unfold T4. rewrite lp_exec_jmp_pc, Hk3, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute; reflexivity. }
  assert (Hstep4 : lp_step (T3 Y) = T4 Y).
  { unfold T4. eapply lp_step_decode.
    - exact Hpc3. - lia. - exact Hcode3. - exact dec10. }
  assert (Hrun : lp_run 4 Y = T4 Y).
  { change (lp_run (S 3) Y = T4 Y).
    rewrite (lp_run_succ 3 Y Hhalt), Hstep1.
    change (lp_run 3 (T1 Y) = T4 Y).
    rewrite (lp_run_succ 2 (T1 Y) Hhalt1), Hstep2.
    change (lp_run 2 (T2 Y) = T4 Y).
    rewrite (lp_run_succ 1 (T2 Y) Hhalt2), Hstep3.
    change (lp_run 1 (T3 Y) = T4 Y).
    rewrite (lp_run_succ 0 (T3 Y) Hhalt3), Hstep4.
    reflexivity. }
  split; [exact Hrun|].
  split; [exact Hpc4|].
  split; [exact Hhalt4|].
  split.
  - unfold T4, T3, T2, T1.
    rewrite lp_exec_jmp_reg, lp_exec_cmp_reg,
      (lp_exec_movi_regN_neq _ 2 2 1) by lia.
    rewrite (lp_exec_ld_regN_eq Y 1 0 100) by (rewrite Hlen; lia).
    assert (Hl0 : lget_reg (lp_reg Y) 0 = 0).
    { unfold lget_reg. rewrite Hr0. reflexivity. }
    rewrite Hl0. replace (0 + 100) with 100 by lia. exact H100.
  - split.
    + unfold T4, T3, T2.
      rewrite lp_exec_jmp_reg, lp_exec_cmp_reg,
        (lp_exec_movi_regN_eq (T1 Y) 2 2)
        by (unfold T1; rewrite lp_exec_reg_length; rewrite Hlen; lia).
      reflexivity.
    + split.
      * unfold T4, T3, T2, T1.
        rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
        rewrite (lp_exec_movi_regN_neq (lp_exec Y (pLD 1 0 100)) 2 2 0) by lia.
        rewrite (lp_exec_ld_regN_neq _ 1 0 100 0) by lia.
        exact Hr0.
      * split.
        -- unfold T4, T3, T2, T1.
           rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
           rewrite (lp_exec_movi_regN_neq (lp_exec Y (pLD 1 0 100)) 2 2 13) by lia.
           rewrite (lp_exec_ld_regN_neq _ 1 0 100 13) by lia.
           exact Hr13.
        -- split.
           ++ unfold T4, T3, T2, T1. reflexivity.
           ++ split.
              ** unfold T4, T3, T2, T1. change (CodeOKm (lp_mem Y)).
                 exact Hcode.
              ** unfold T4, T3, T2, T1.
                 repeat rewrite lp_exec_reg_length. exact Hlen.
Qed.

Print Assumptions selftest_state_check.

(** * Head comparison *)

Lemma dec11 : nth_error fixture_prog_full 11 = Some (pLD 1 0 101).
Proof. vm_compute. reflexivity. Qed.
Lemma dec12 : nth_error fixture_prog_full 12 = Some (pMOVI 2 166).
Proof. vm_compute. reflexivity. Qed.
Lemma dec13 : nth_error fixture_prog_full 13 = Some (pCMP 1 2).
Proof. vm_compute. reflexivity. Qed.
Lemma dec14 : nth_error fixture_prog_full 14 = Some (pJMP pNE 96).
Proof. vm_compute. reflexivity. Qed.

Definition U1 (Y : LPState) : LPState := lp_exec (T4 Y) (pLD 1 0 101).
Definition U2 (Y : LPState) : LPState := lp_exec (U1 Y) (pMOVI 2 166).
Definition U3 (Y : LPState) : LPState := lp_exec (U2 Y) (pCMP 1 2).
Definition U4 (Y : LPState) : LPState := lp_exec (U3 Y) (pJMP pNE 96).

Theorem selftest_head_check :
  forall Y,
    lp_pc (T4 Y) = 11 ->
    lp_halted (T4 Y) = false ->
    List.length (lp_reg (T4 Y)) = 16 ->
    CodeOKm (lp_mem (T4 Y)) ->
    lget_regN (lp_reg (T4 Y)) 0 = 0%N ->
    lget_regN (lp_reg (T4 Y)) 13 = 1%N ->
    word_payload (mem_get (lp_mem (T4 Y)) 101) = N.of_nat 166 ->
    lp_run 4 (T4 Y) = U4 Y /\
    lp_pc (U4 Y) = 15 /\
    lp_halted (U4 Y) = false /\
    lget_regN (lp_reg (U4 Y)) 1 = N.of_nat 166 /\
    lget_regN (lp_reg (U4 Y)) 2 = N.of_nat 166 /\
    lget_regN (lp_reg (U4 Y)) 0 = 0%N /\
    lget_regN (lp_reg (U4 Y)) 13 = 1%N /\
    lp_mem (U4 Y) = lp_mem (T4 Y) /\
    CodeOKm (lp_mem (U4 Y)) /\
    List.length (lp_reg (U4 Y)) = 16.
Proof.
  intros Y Hpc Hhalt Hlen Hcode Hr0 Hr13 H101.
  assert (Hhalt1 : lp_halted (U1 Y) = false).
  { unfold U1. rewrite lp_exec_ld_halted. exact Hhalt. }
  assert (Hcode1 : CodeOKm (lp_mem (U1 Y))).
  { unfold U1. rewrite literal_lp_mem_pLD. exact Hcode. }
  assert (Hpc1 : lp_pc (U1 Y) = 12).
  { unfold U1. rewrite lp_exec_ld_pc, Hpc. reflexivity. }
  assert (Hstep1 : lp_step (T4 Y) = U1 Y).
  { unfold U1. eapply lp_step_decode.
    - exact Hpc. - lia. - exact Hcode. - exact dec11. }
  assert (Hhalt2 : lp_halted (U2 Y) = false).
  { unfold U2. rewrite lp_exec_movi_halted. exact Hhalt1. }
  assert (Hcode2 : CodeOKm (lp_mem (U2 Y))).
  { unfold U2. rewrite literal_lp_mem_pMOVI. exact Hcode1. }
  assert (Hpc2 : lp_pc (U2 Y) = 13).
  { unfold U2. rewrite lp_exec_movi_pc, Hpc1. reflexivity. }
  assert (Hstep2 : lp_step (U1 Y) = U2 Y).
  { unfold U2. eapply lp_step_decode.
    - exact Hpc1. - lia. - exact Hcode1. - exact dec12. }
  assert (Hhalt3 : lp_halted (U3 Y) = false).
  { unfold U3. rewrite lp_exec_cmp_halted. exact Hhalt2. }
  assert (Hcode3 : CodeOKm (lp_mem (U3 Y))).
  { unfold U3. rewrite literal_lp_mem_pCMP. exact Hcode2. }
  assert (Hpc3 : lp_pc (U3 Y) = 14).
  { unfold U3. rewrite lp_exec_cmp_pc, Hpc2. reflexivity. }
  assert (Hk3 : lp_k (U3 Y) = 2).
  { unfold U3, U2.
    rewrite lp_exec_cmp_k.
    rewrite (lp_exec_movi_regN_eq (U1 Y) 2 166)
      by (unfold U1; rewrite lp_exec_reg_length; rewrite Hlen; lia).
    rewrite (lp_exec_movi_regN_neq (U1 Y) 2 166 1) by lia.
    unfold U1.
    rewrite (lp_exec_ld_regN_eq (T4 Y) 1 0 101) by (rewrite Hlen; lia).
    assert (Hl0 : lget_reg (lp_reg (T4 Y)) 0 = 0).
    { unfold lget_reg. rewrite Hr0. reflexivity. }
    rewrite Hl0. replace (0 + 101) with 101 by lia. rewrite H101.
    rewrite N_eqb_self, N_ltb_self. reflexivity. }
  assert (Hstep3 : lp_step (U2 Y) = U3 Y).
  { unfold U3. eapply lp_step_decode.
    - exact Hpc2. - lia. - exact Hcode2. - exact dec13. }
  assert (Hhalt4 : lp_halted (U4 Y) = false).
  { unfold U4. rewrite lp_exec_jmp_halted. exact Hhalt3. }
  assert (Hcode4 : CodeOKm (lp_mem (U4 Y))).
  { unfold U4. rewrite literal_lp_mem_pJMP. exact Hcode3. }
  assert (Hpc4 : lp_pc (U4 Y) = 15).
  { unfold U4. rewrite lp_exec_jmp_pc, Hk3, Hpc3.
    replace (pred_nat pNE) with 3 by reflexivity.
    vm_compute; reflexivity. }
  assert (Hstep4 : lp_step (U3 Y) = U4 Y).
  { unfold U4. eapply lp_step_decode.
    - exact Hpc3. - lia. - exact Hcode3. - exact dec14. }
  assert (Hrun : lp_run 4 (T4 Y) = U4 Y).
  { change (lp_run (S 3) (T4 Y) = U4 Y).
    rewrite (lp_run_succ 3 (T4 Y) Hhalt), Hstep1.
    change (lp_run 3 (U1 Y) = U4 Y).
    rewrite (lp_run_succ 2 (U1 Y) Hhalt1), Hstep2.
    change (lp_run 2 (U2 Y) = U4 Y).
    rewrite (lp_run_succ 1 (U2 Y) Hhalt2), Hstep3.
    change (lp_run 1 (U3 Y) = U4 Y).
    rewrite (lp_run_succ 0 (U3 Y) Hhalt3), Hstep4.
    reflexivity. }
  split; [exact Hrun|].
  split; [exact Hpc4|].
  split; [exact Hhalt4|].
  split.
  - unfold U4, U3, U2.
    rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
    rewrite (lp_exec_movi_regN_neq (U1 Y) 2 166 1) by lia.
    unfold U1.
    rewrite (lp_exec_ld_regN_eq (T4 Y) 1 0 101) by (rewrite Hlen; lia).
    assert (Hl0 : lget_reg (lp_reg (T4 Y)) 0 = 0).
    { unfold lget_reg. rewrite Hr0. reflexivity. }
    rewrite Hl0. replace (0 + 101) with 101 by lia. exact H101.
  - split.
    + unfold U4, U3, U2.
      rewrite lp_exec_jmp_reg, lp_exec_cmp_reg,
        (lp_exec_movi_regN_eq (U1 Y) 2 166)
        by (unfold U1; rewrite lp_exec_reg_length; rewrite Hlen; lia).
      reflexivity.
    + split.
      * unfold U4, U3, U2.
        rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
        rewrite (lp_exec_movi_regN_neq (U1 Y) 2 166 0) by lia.
        unfold U1.
        rewrite (lp_exec_ld_regN_neq _ 1 0 101 0) by lia.
        exact Hr0.
      * split.
        -- unfold U4, U3, U2.
           rewrite lp_exec_jmp_reg, lp_exec_cmp_reg.
           rewrite (lp_exec_movi_regN_neq (U1 Y) 2 166 13) by lia.
           unfold U1.
           rewrite (lp_exec_ld_regN_neq _ 1 0 101 13) by lia.
           exact Hr13.
        -- split.
           ++ unfold U4, U3, U2, U1. reflexivity.
           ++ split.
              ** unfold U4, U3, U2, U1. change (CodeOKm (lp_mem (T4 Y))).
                 exact Hcode.
              ** unfold U4, U3, U2, U1.
                 repeat rewrite lp_exec_reg_length. exact Hlen.
Qed.

Print Assumptions selftest_head_check.

(** * Loop-entry setup *)

Lemma dec15 : nth_error fixture_prog_full 15 = Some (pMOVI 3 4224).
Proof. vm_compute. reflexivity. Qed.
Lemma dec16 : nth_error fixture_prog_full 16 = Some (pMOVI 4 1576).
Proof. vm_compute. reflexivity. Qed.
Lemma dec17 : nth_error fixture_prog_full 17 = Some (pMOVI 5 73).
Proof. vm_compute. reflexivity. Qed.

Definition V1 (Y : LPState) : LPState := lp_exec (U4 Y) (pMOVI 3 4224).
Definition V2 (Y : LPState) : LPState := lp_exec (V1 Y) (pMOVI 4 1576).
Definition V3 (Y : LPState) : LPState := lp_exec (V2 Y) (pMOVI 5 73).

Theorem selftest_loop_entry :
  forall Y,
    lp_pc (U4 Y) = 15 ->
    lp_halted (U4 Y) = false ->
    List.length (lp_reg (U4 Y)) = 16 ->
    CodeOKm (lp_mem (U4 Y)) ->
    lget_regN (lp_reg (U4 Y)) 0 = 0%N ->
    lget_regN (lp_reg (U4 Y)) 13 = 1%N ->
    lp_run 3 (U4 Y) = V3 Y /\
    lp_pc (V3 Y) = 18 /\
    lp_halted (V3 Y) = false /\
    lget_regN (lp_reg (V3 Y)) 3 = N.of_nat 4224 /\
    lget_regN (lp_reg (V3 Y)) 4 = N.of_nat 1576 /\
    lget_regN (lp_reg (V3 Y)) 5 = N.of_nat 73 /\
    lget_regN (lp_reg (V3 Y)) 0 = 0%N /\
    lget_regN (lp_reg (V3 Y)) 13 = 1%N /\
    lp_mem (V3 Y) = lp_mem (U4 Y) /\
    CodeOKm (lp_mem (V3 Y)) /\
    List.length (lp_reg (V3 Y)) = 16.
Proof.
  intros Y Hpc Hhalt Hlen Hcode Hr0 Hr13.
  assert (Hhalt1 : lp_halted (V1 Y) = false).
  { unfold V1. rewrite lp_exec_movi_halted. exact Hhalt. }
  assert (Hcode1 : CodeOKm (lp_mem (V1 Y))).
  { unfold V1. rewrite literal_lp_mem_pMOVI. exact Hcode. }
  assert (Hpc1 : lp_pc (V1 Y) = 16).
  { unfold V1. rewrite lp_exec_movi_pc, Hpc. reflexivity. }
  assert (Hstep1 : lp_step (U4 Y) = V1 Y).
  { unfold V1. eapply lp_step_decode.
    - exact Hpc. - lia. - exact Hcode. - exact dec15. }
  assert (Hhalt2 : lp_halted (V2 Y) = false).
  { unfold V2. rewrite lp_exec_movi_halted. exact Hhalt1. }
  assert (Hcode2 : CodeOKm (lp_mem (V2 Y))).
  { unfold V2. rewrite literal_lp_mem_pMOVI. exact Hcode1. }
  assert (Hpc2 : lp_pc (V2 Y) = 17).
  { unfold V2. rewrite lp_exec_movi_pc, Hpc1. reflexivity. }
  assert (Hstep2 : lp_step (V1 Y) = V2 Y).
  { unfold V2. eapply lp_step_decode.
    - exact Hpc1. - lia. - exact Hcode1. - exact dec16. }
  assert (Hhalt3 : lp_halted (V3 Y) = false).
  { unfold V3. rewrite lp_exec_movi_halted. exact Hhalt2. }
  assert (Hcode3 : CodeOKm (lp_mem (V3 Y))).
  { unfold V3. rewrite literal_lp_mem_pMOVI. exact Hcode2. }
  assert (Hpc3 : lp_pc (V3 Y) = 18).
  { unfold V3. rewrite lp_exec_movi_pc, Hpc2. reflexivity. }
  assert (Hstep3 : lp_step (V2 Y) = V3 Y).
  { unfold V3. eapply lp_step_decode.
    - exact Hpc2. - lia. - exact Hcode2. - exact dec17. }
  assert (Hrun : lp_run 3 (U4 Y) = V3 Y).
  { change (lp_run (S 2) (U4 Y) = V3 Y).
    rewrite (lp_run_succ 2 (U4 Y) Hhalt), Hstep1.
    change (lp_run 2 (V1 Y) = V3 Y).
    rewrite (lp_run_succ 1 (V1 Y) Hhalt1), Hstep2.
    change (lp_run 1 (V2 Y) = V3 Y).
    rewrite (lp_run_succ 0 (V2 Y) Hhalt2), Hstep3.
    reflexivity. }
  split; [exact Hrun|].
  split; [exact Hpc3|].
  split; [exact Hhalt3|].
  split.
  - unfold V3.
    rewrite (lp_exec_movi_regN_neq (V2 Y) 5 73 3) by lia.
    unfold V2.
    rewrite (lp_exec_movi_regN_neq (V1 Y) 4 1576 3) by lia.
    unfold V1.
    rewrite (lp_exec_movi_regN_eq (U4 Y) 3 4224)
      by (rewrite Hlen; lia).
    reflexivity.
  - split.
    + unfold V3.
      rewrite (lp_exec_movi_regN_neq (V2 Y) 5 73 4) by lia.
      unfold V2.
      rewrite (lp_exec_movi_regN_eq (V1 Y) 4 1576)
        by (unfold V1; rewrite lp_exec_reg_length; rewrite Hlen; lia).
      reflexivity.
    + split.
      * unfold V3.
        rewrite (lp_exec_movi_regN_eq (V2 Y) 5 73)
          by (unfold V2; unfold V1; repeat rewrite lp_exec_reg_length;
              rewrite Hlen; lia).
        reflexivity.
      * split.
        -- unfold V3.
           rewrite (lp_exec_movi_regN_neq (V2 Y) 5 73 0) by lia.
           unfold V2.
           rewrite (lp_exec_movi_regN_neq (V1 Y) 4 1576 0) by lia.
           unfold V1.
           rewrite (lp_exec_movi_regN_neq (U4 Y) 3 4224 0) by lia.
           exact Hr0.
        -- split.
           ++ unfold V3.
              rewrite (lp_exec_movi_regN_neq (V2 Y) 5 73 13) by lia.
              unfold V2.
              rewrite (lp_exec_movi_regN_neq (V1 Y) 4 1576 13) by lia.
              unfold V1.
              rewrite (lp_exec_movi_regN_neq (U4 Y) 3 4224 13) by lia.
              exact Hr13.
           ++ split.
              ** unfold V3, V2, V1. reflexivity.
              ** split.
                 --- unfold V3, V2, V1. change (CodeOKm (lp_mem (U4 Y))).
                     exact Hcode.
                 --- unfold V3, V2, V1.
                     repeat rewrite lp_exec_reg_length. exact Hlen.
Qed.

Print Assumptions selftest_loop_entry.
