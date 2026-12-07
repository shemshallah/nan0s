(** * Returning from the counter loop to the main program

    After the run100 loop exits at pc 34, the literal program restores
    the saved return address from cell 103 and executes RET at pc 35.
    This module proves that path and composes it with
    [fixture_run100], reaching pc 7 (the main self-test) with the
    published abstract final configuration. *)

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
  MinskyNaN16LiteralSetup MinskyNaN16LiteralFixture.

Lemma fixture_prog_34_error :
  nth_error fixture_prog_full 34 = Some (pLD 15 0 103).
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_prog_35_error :
  nth_error fixture_prog_full 35 = Some pRET.
Proof. vm_compute. reflexivity. Qed.

Lemma ret_to_main :
  forall L,
    lp_pc L = 34 ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKm (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    word_payload (mem_get (lp_mem L) 103) = N.of_nat 7 ->
    exists X,
      lp_run 2 L = X /\
      lp_pc X = 7 /\
      lp_halted X = false /\
      lget_regN (lp_reg X) 15 = N.of_nat 7 /\
      lp_mem X = lp_mem L /\
      List.length (lp_reg X) = 16 /\
      lget_regN (lp_reg X) 0 = 0%N /\
      lget_regN (lp_reg X) 13 = 1%N.
Proof.
  intros L Hpc Hhalt Hlen Hcode Hr0 H13 Hp103.
  assert (Hdec34 : decode_word_p (mem_get (lp_mem L) 34) =
      Some (pLD 15 0 103)).
  { unfold CodeOKm in Hcode.
    rewrite (Hcode 34 ltac:(lia)).
    apply fixture_prog_34_error. }
  assert (Hstep1 : lp_step L = lp_exec L (pLD 15 0 103)).
  { unfold lp_step. rewrite Hpc, Hdec34. reflexivity. }
  set (L1 := lp_exec L (pLD 15 0 103)).
  assert (Hpc1 : lp_pc L1 = 35).
  { unfold L1. rewrite lp_exec_ld_pc, Hpc. reflexivity. }
  assert (Hhalt1 : lp_halted L1 = false).
  { unfold L1. exact Hhalt. }
  assert (Hmem1 : lp_mem L1 = lp_mem L).
  { unfold L1. apply literal_lp_mem_pLD. }
  assert (Hr15_1 : lget_regN (lp_reg L1) 15 = N.of_nat 7).
  { unfold L1.
    rewrite (lp_exec_ld_regN_eq L 15 0 103) by (rewrite Hlen; lia).
    assert (Hr0' : lget_reg (lp_reg L) 0 = 0).
    { unfold lget_reg. rewrite Hr0. reflexivity. }
    rewrite Hr0'. replace (0 + 103) with 103 by lia. exact Hp103. }
  assert (Hcode1 : CodeOKm (lp_mem L1)).
  { rewrite Hmem1. exact Hcode. }
  assert (Hdec35 : decode_word_p (mem_get (lp_mem L1) 35) = Some pRET).
  { unfold CodeOKm in Hcode1.
    rewrite (Hcode1 35 ltac:(lia)).
    apply fixture_prog_35_error. }
  assert (Hstep2 : lp_step L1 = lp_exec L1 pRET).
  { unfold lp_step. rewrite Hpc1, Hdec35. reflexivity. }
  assert (Hrun : lp_run 2 L = lp_exec L1 pRET).
  { change (lp_run (1 + 1) L = lp_exec L1 pRET).
    rewrite (lp_run_add 1 1 L).
    2: { rewrite (lp_run_succ 0 L Hhalt), Hstep1. exact Hhalt1. }
    rewrite (lp_run_succ 0 L Hhalt), Hstep1.
    change (lp_run 1 L1 = lp_exec L1 pRET).
    rewrite (lp_run_succ 0 L1 Hhalt1), Hstep2.
    reflexivity. }
  exists (lp_exec L1 pRET). split; [exact Hrun|].
  split.
  - rewrite lp_exec_ret_pc.
    apply (reg15_of_N L1 7 Hr15_1).
  - split.
    + rewrite lp_exec_ret_halted. exact Hhalt1.
    + split.
      * rewrite lp_exec_ret_regN. exact Hr15_1.
      * split.
        -- rewrite lp_exec_ret_mem, Hmem1. reflexivity.
        -- split.
           ++ rewrite lp_exec_reg_length. unfold L1.
              rewrite lp_exec_reg_length. exact Hlen.
           ++ split.
              ** rewrite lp_exec_ret_regN.
                 unfold L1. rewrite (lp_exec_ld_regN_neq _ 15 0 103 0) by lia.
                 exact Hr0.
              ** rewrite lp_exec_ret_regN.
                 unfold L1. rewrite (lp_exec_ld_regN_neq _ 15 0 103 13) by lia.
                 exact H13.
Qed.

Lemma loop_exit_to_main :
  forall X c K head,
    LoopFrame X c K 1 head ->
    exists k Y,
      lp_run k X = Y /\
      lp_pc Y = 7 /\
      lp_halted Y = false /\
      lget_regN (lp_reg Y) 15 = N.of_nat 7 /\
      lp_mem Y = lp_mem X.
Proof.
  intros X c K head Hfr.
  assert (Hcounter : AtCounter X 1).
  { unfold AtCounter. split; [exact (lf_pc Hfr)|].
    split; [exact (lf_halted Hfr)|].
    split; [exact (lf_len Hfr)|].
    split; [exact (lf_code Hfr)|].
    split.
    - rewrite (lf_r11 Hfr). reflexivity.
    - exact (lf_r13 Hfr). }
  destruct (loop_sub_jmp_zero X Hcounter)
    as [Hrun2 [Hpc2 [Hhalt2 [Hr11 Hmem2]]]].
  assert (Hlen2 : List.length (lp_reg (TestState X)) = 16)
    by (unfold TestState; rewrite lp_exec_reg_length;
        unfold SubState; rewrite lp_exec_reg_length; exact (lf_len Hfr)).
  assert (Hcode2 : CodeOKm (lp_mem (TestState X))).
  { rewrite Hmem2. change (CodeOK X). exact (lf_code Hfr). }
  assert (Hr02 : lget_regN (lp_reg (TestState X)) 0 = 0%N).
  { unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq X 11 11 13 0) by lia.
    exact (lf_r0 Hfr). }
  assert (Hp103_2 : word_payload
      (mem_get (lp_mem (TestState X)) 103) = N.of_nat 7).
  { rewrite Hmem2. exact (lf_p103 Hfr). }
  assert (H13_2 : lget_regN (lp_reg (TestState X)) 13 = 1%N).
  { unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq X 11 11 13 13) by lia.
    exact (lf_r13 Hfr). }
  destruct (ret_to_main (TestState X) Hpc2 Hhalt2 Hlen2 Hcode2 Hr02 H13_2 Hp103_2)
    as [Y Hrest].
  destruct Hrest as [HrunRet Hrest].
  destruct Hrest as [HpcY Hrest].
  destruct Hrest as [HhaltY Hrest].
  destruct Hrest as [Hr15Y Hrest].
  destruct Hrest as [HmemY Hrest].
  destruct Hrest as [HlenY Hrest].
  destruct Hrest as [Hr0Y Hrest].
  destruct Hrest as [H13Y Hrest].
  exists (2 + 2), Y. split.
  - rewrite (lp_run_add 2 2 X).
    2: { rewrite Hrun2. exact Hhalt2. }
    rewrite Hrun2. exact HrunRet.
  - split; [exact HpcY|].
    split; [exact HhaltY|].
    split; [exact Hr15Y|].
    rewrite HmemY, Hmem2. reflexivity.
Qed.

Theorem fixture_run100_pc7 :
  exists k X c',
    lp_run (10 + k) lp_reset = X /\
    lp_pc X = 7 /\
    lp_halted X = false /\
    lget_regN (lp_reg X) 15 = N.of_nat 7 /\
    c' = address_run 100 address_step_indexed initial_address_config /\
    a_state c' = 2 /\
    a_head c' = 38%Z /\
    a_halted c' = false /\
    word_payload (mem_get (lp_mem X) 100) = N.of_nat 2 /\
    word_payload (mem_get (lp_mem X) 101) = N.of_nat 166 /\
    word_payload (mem_get (lp_mem X) 102) = 0%N /\
    word_payload (mem_get (lp_mem X) 103) = N.of_nat 7 /\
    CodeOK X /\
    List.length (lp_reg X) = 16 /\
    lget_regN (lp_reg X) 0 = 0%N /\
    lget_regN (lp_reg X) 13 = 1%N.
Proof.
  destruct fixture_run100
    as [k0 [X2 [X3 [c' [head2 [Hfr2 [Hx [Hrun0 [Hpc3 [Hhalt3
        [Hr11 [Hc' [Hstate [Hhead Hhalt]]]]]]]]]]]]]].
  assert (HlenX : List.length (lp_reg X3) = 16).
  { rewrite Hx. unfold TestState. rewrite lp_exec_reg_length.
    unfold SubState. rewrite lp_exec_reg_length. exact (lf_len Hfr2). }
  assert (HcodeX : CodeOKm (lp_mem X3)).
  { rewrite Hx, (TestState_mem X2). change (CodeOK X2).
    exact (lf_code Hfr2). }
  assert (Hr0X : lget_regN (lp_reg X3) 0 = 0%N).
  { rewrite Hx. unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq X2 11 11 13 0) by lia.
    exact (lf_r0 Hfr2). }
  assert (Hp103X : word_payload (mem_get (lp_mem X3) 103) = N.of_nat 7).
  { rewrite Hx, (TestState_mem X2). exact (lf_p103 Hfr2). }
  assert (H13X : lget_regN (lp_reg X3) 13 = 1%N).
  { rewrite Hx. unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq X2 11 11 13 13) by lia.
    exact (lf_r13 Hfr2). }
  destruct (ret_to_main X3 Hpc3 Hhalt3 HlenX HcodeX Hr0X H13X Hp103X)
    as [Y Hrest].
  destruct Hrest as [HrunRet Hrest].
  destruct Hrest as [HpcY Hrest].
  destruct Hrest as [HhaltY Hrest].
  destruct Hrest as [Hr15Y Hrest].
  destruct Hrest as [HmemY Hrest].
  destruct Hrest as [HlenY Hrest].
  destruct Hrest as [Hr0Y Hrest].
  destruct Hrest as [H13Y Hrest].
  exists (k0 + 2), Y, c'. split.
  - change (lp_run ((10 + k0) + 2) lp_reset = Y).
    rewrite (lp_run_add (10 + k0) 2 lp_reset).
    2: { rewrite Hrun0. exact Hhalt3. }
    rewrite Hrun0. exact HrunRet.
  - split; [exact HpcY|].
    split; [exact HhaltY|].
    split; [exact Hr15Y|].
    split; [exact Hc'|].
    split; [exact Hstate|].
    split; [exact Hhead|].
    split; [exact Hhalt|].
    split.
    + rewrite HmemY, Hx, (TestState_mem X2).
      rewrite (lf_p100 Hfr2), Hstate. reflexivity.
    + split.
      * assert (Hhead2 : head2 = 166).
        { pose proof (lf_head_eq Hfr2) as Heq.
          rewrite Hhead in Heq. lia. }
        rewrite HmemY, Hx, (TestState_mem X2).
        rewrite (lf_p101 Hfr2), Hhead2. reflexivity.
      * split.
        -- rewrite HmemY, Hx, (TestState_mem X2).
           rewrite (lf_p102 Hfr2). reflexivity.
        -- split.
           ++ rewrite HmemY, Hx, (TestState_mem X2).
              exact (lf_p103 Hfr2).
           ++ split.
              ** change (CodeOKm (lp_mem Y)).
                 rewrite HmemY, Hx, (TestState_mem X2).
                 change (CodeOK X2). exact (lf_code Hfr2).
              ** split; [exact HlenY|].
                 split; [exact Hr0Y|exact H13Y].
Qed.
