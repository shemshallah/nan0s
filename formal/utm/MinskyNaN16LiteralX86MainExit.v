(** * Leaving the counter loop and reaching the main test

    This module proves that a [HaltedFrameN] at counter [1] exits the
    universal loop, loads the saved return address 7 from cell 103, and
    reaches the main self-test at pc 7, with a safe four-step literal run
    and all main-entry state invariants.  The cell-103 payload hypothesis
    is supplied by the caller (for reachable loop frames it is 7). *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralImage
  MinskyNaN16LiteralBridge MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralPuts
  MinskyNaN16LiteralLoader MinskyNaN16LiteralLoaderN
  MinskyNaN16LiteralImageN MinskyNaN16LiteralLoopControl
  MinskyNaN16LiteralLoopControlN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopFrameN
  MinskyNaN16LiteralLoopHaltN MinskyNaN16LiteralLoopIterN
  MinskyNaN16LiteralLoopSafeN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralStaticSafety MinskyNaN16Universality
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma lp_step_decodeN :
  forall tn L pc ins,
    lp_pc L = pc ->
    pc < 99 ->
    CodeOKmN tn (lp_mem L) ->
    nth_error fixture_prog_full pc = Some ins ->
    lp_stepN tn L = lp_execN tn L ins.
Proof.
  intros tn L pc ins Hpc Hlt Hcode Hnth.
  unfold lp_stepN.
  rewrite Hpc.
  rewrite (Hcode pc Hlt).
  rewrite Hnth.
  reflexivity.
Qed.

Lemma lp_runN_one :
  forall tn L,
    lp_halted L = false ->
    lp_runN tn 1 L = lp_stepN tn L.
Proof.
  intros tn L H. rewrite (lp_run_succN tn 0 L H). reflexivity.
Qed.

Lemma haltedframe_exit_runN :
  forall tn X c Kw head,
    HaltedFrameN tn X c Kw 1 head ->
    word_payload (mem_getN tn (lp_mem X) 103) = N.of_nat 7 ->
    exists Y,
      lp_runN tn 4 X = Y /\
      lp_run_safeN tn 4 X fixture_prog_full /\
      lp_pc Y = 7 /\
      lp_halted Y = false /\
      lp_mem Y = lp_mem X /\
      List.length (lp_reg Y) = 16 /\
      CodeOKmN tn (lp_mem Y) /\
      MemP_wfN tn (lp_mem Y) /\
      lget_regN (lp_reg Y) 0 = 0%N /\
      lget_regN (lp_reg Y) 13 = 1%N.
Proof.
  intros tn X c Kw head Hfr Hp103.
  assert (Hc : AtCounterN tn X 1).
  { split; [exact (hfn_pc Hfr)|].
    split; [exact (hfn_halted Hfr)|].
    split; [exact (hfn_len Hfr)|].
    split; [exact (hfn_code Hfr)|].
    split; [exact (hfn_r11 Hfr)| exact (hfn_r13 Hfr)]. }
  destruct (loop_sub_jmp_zeroN tn X Hc)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT0]]]].
  assert (Hstep1 : lp_stepN tn X = SubStateN tn X).
  { unfold SubStateN.
    exact (lp_step_decodeN tn X 32 (pSUB 11 11 13)
      (hfn_pc Hfr) ltac:(lia) (hfn_code Hfr)
      ltac:(vm_compute; reflexivity)). }
  assert (Hrun1 : lp_runN tn 1 X = SubStateN tn X).
  { rewrite (lp_runN_one tn X (hfn_halted Hfr)). exact Hstep1. }
  assert (Hsafe1 : lp_run_safeN tn 1 X fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact (hfn_halted Hfr).
    - rewrite (hfn_pc Hfr).
      rewrite (hfn_code Hfr 32 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite (hfn_pc Hfr). vm_compute. reflexivity.
    - apply LPInstrSideN_sub_local; [lia|lia|lia|lia|].
      rewrite (hfn_r13 Hfr), (hfn_r11 Hfr).
      cbn. lia. }
  assert (HcodeSub : CodeOKmN tn (lp_mem (SubStateN tn X))).
  { intros pc Hpc. rewrite SubStateN_mem.
    exact (hfn_code Hfr pc Hpc). }
  assert (HkSub : lp_k (SubStateN tn X) <> 3).
  { unfold SubStateN. rewrite lp_execN_sub_k.
    rewrite (hfn_r11 Hfr), (hfn_r13 Hfr).
    change (pack_k (N.eqb (sub32N 1%N 1%N) 0%N)
      (N.ltb 1%N 1%N) <> 3).
    rewrite sub32N_one_one.
    intro E. vm_compute in E. discriminate E. }
  assert (Hstep2 : lp_stepN tn (SubStateN tn X) = TestStateN tn X).
  { unfold TestStateN.
    exact (lp_step_decodeN tn (SubStateN tn X) 33 (pJMP pNE 31)
      (SubStateN_pc tn X 1 Hc) ltac:(lia) HcodeSub
      ltac:(vm_compute; reflexivity)). }
  assert (HrunSub : lp_runN tn 1 (SubStateN tn X) = TestStateN tn X).
  { rewrite (lp_runN_one tn (SubStateN tn X)
      (SubStateN_halted tn X 1 Hc)). exact Hstep2. }
  assert (Hsafe2 : lp_run_safeN tn 1 (SubStateN tn X) fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact (SubStateN_halted tn X 1 Hc).
    - rewrite (SubStateN_pc tn X 1 Hc), SubStateN_mem.
      rewrite (hfn_code Hfr 33 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite (SubStateN_pc tn X 1 Hc).
      vm_compute. reflexivity.
    - apply LPInstrSideN_jmp. exact HkSub. }
  assert (HrunCtrl : lp_runN tn 2 X = TestStateN tn X).
  { change (lp_runN tn (1 + 1) X = TestStateN tn X).
    rewrite (lp_run_addN tn 1 1 X).
    2: { rewrite Hrun1. exact (SubStateN_halted tn X 1 Hc). }
    rewrite Hrun1, HrunSub. reflexivity. }
  assert (HsafeCtrl : lp_run_safeN tn 2 X fixture_prog_full).
  { change (lp_run_safeN tn (1 + 1) X fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 1).
    - exact Hsafe1.
    - rewrite Hrun1. exact Hsafe2. }
  assert (HmemT : lp_mem (TestStateN tn X) = lp_mem X).
  { apply TestStateN_mem. }
  assert (HcodeT : CodeOKmN tn (lp_mem (TestStateN tn X))).
  { intros pc Hpc. rewrite HmemT. exact (hfn_code Hfr pc Hpc). }
  assert (HlenT : List.length (lp_reg (TestStateN tn X)) = 16).
  { unfold TestStateN, SubStateN. repeat rewrite lp_execN_reg_length.
    exact (hfn_len Hfr). }
  assert (Hr0T_N : lget_regN (lp_reg (TestStateN tn X)) 0 = 0%N).
  { unfold TestStateN, SubStateN.
    rewrite lp_execN_jmp_regN.
    rewrite (lp_execN_sub_regN_neq tn X 11 11 13 0) by lia.
    exact (hfn_r0 Hfr). }
  assert (Hr0T : lget_reg (lp_reg (TestStateN tn X)) 0 = 0).
  { unfold lget_reg. rewrite Hr0T_N. reflexivity. }
  assert (Hr13T : lget_regN (lp_reg (TestStateN tn X)) 13 = 1%N).
  { unfold TestStateN, SubStateN.
    rewrite lp_execN_jmp_regN.
    rewrite (lp_execN_sub_regN_neq tn X 11 11 13 13) by lia.
    exact (hfn_r13 Hfr). }
  set (L34 := lp_execN tn (TestStateN tn X) (pLD 15 0 103)).
  assert (HstepLD : lp_stepN tn (TestStateN tn X) = L34).
  { unfold L34.
    exact (lp_step_decodeN tn (TestStateN tn X) 34 (pLD 15 0 103)
      HpcT ltac:(lia) HcodeT ltac:(vm_compute; reflexivity)). }
  assert (HrunLD : lp_runN tn 1 (TestStateN tn X) = L34).
  { rewrite (lp_runN_one tn (TestStateN tn X) HhaltT). exact HstepLD. }
  assert (HsafeLD : lp_run_safeN tn 1 (TestStateN tn X) fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact HhaltT.
    - rewrite HpcT, HmemT.
      rewrite (hfn_code Hfr 34 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite HpcT. vm_compute. reflexivity.
    - apply LPInstrSideN_ld; lia. }
  assert (HpcL34 : lp_pc L34 = 35).
  { unfold L34. rewrite lp_execN_ld_pc, HpcT. reflexivity. }
  assert (HhaltL34 : lp_halted L34 = false).
  { unfold L34. rewrite lp_execN_ld_halted. exact HhaltT. }
  assert (HmemL34 : lp_mem L34 = lp_mem X).
  { unfold L34. rewrite literal_lp_memN_pLD. exact HmemT. }
  assert (HlenL34 : List.length (lp_reg L34) = 16).
  { unfold L34. rewrite lp_execN_reg_length. exact HlenT. }
  assert (Hr15L34 : lget_regN (lp_reg L34) 15 = N.of_nat 7).
  { unfold L34.
    rewrite (lp_execN_ld_regN_eq tn (TestStateN tn X) 15 0 103)
      by (rewrite HlenT; lia).
    rewrite Hr0T.
    replace (0 + 103) with 103 by lia.
    change (word_payload (mem_getN tn (lp_mem (TestStateN tn X)) 103) =
      N.of_nat 7).
    rewrite HmemT. exact Hp103. }
  assert (Hr0L34_N : lget_regN (lp_reg L34) 0 = 0%N).
  { unfold L34.
    rewrite (lp_execN_ld_regN_neq tn (TestStateN tn X) 15 0 103 0) by lia.
    exact Hr0T_N. }
  assert (Hr13L34_N : lget_regN (lp_reg L34) 13 = 1%N).
  { unfold L34.
    rewrite (lp_execN_ld_regN_neq tn (TestStateN tn X) 15 0 103 13) by lia.
    exact Hr13T. }
  assert (HcodeL34 : CodeOKmN tn (lp_mem L34)).
  { intros pc Hpc. rewrite HmemL34. exact (hfn_code Hfr pc Hpc). }
  set (Y := lp_execN tn L34 pRET).
  assert (HstepRET : lp_stepN tn L34 = Y).
  { unfold Y.
    exact (lp_step_decodeN tn L34 35 pRET
      HpcL34 ltac:(lia) HcodeL34 ltac:(vm_compute; reflexivity)). }
  assert (HrunRET : lp_runN tn 1 L34 = Y).
  { rewrite (lp_runN_one tn L34 HhaltL34). exact HstepRET. }
  assert (HsafeRET : lp_run_safeN tn 1 L34 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact HhaltL34.
    - rewrite HpcL34, HmemL34.
      rewrite (hfn_code Hfr 35 ltac:(lia)).
      vm_compute. reflexivity.
    - rewrite HpcL34. vm_compute. reflexivity.
    - unfold LPInstrSideN. exact I. }
  assert (HpcY : lp_pc Y = 7).
  { unfold Y. rewrite lp_execN_ret_pc.
    unfold lget_reg. rewrite Hr15L34.
    rewrite Nat2N.id. reflexivity. }
  assert (HhaltY : lp_halted Y = false).
  { unfold Y. rewrite lp_execN_ret_halted. exact HhaltL34. }
  assert (HmemY : lp_mem Y = lp_mem X).
  { unfold Y. rewrite lp_execN_ret_mem. exact HmemL34. }
  assert (HlenY : List.length (lp_reg Y) = 16).
  { unfold Y. rewrite lp_execN_reg_length. exact HlenL34. }
  assert (Hr0Y : lget_regN (lp_reg Y) 0 = 0%N).
  { unfold Y. rewrite lp_execN_ret_regN. exact Hr0L34_N. }
  assert (Hr13Y : lget_regN (lp_reg Y) 13 = 1%N).
  { unfold Y. rewrite lp_execN_ret_regN. exact Hr13L34_N. }
  assert (HcodeY : CodeOKmN tn (lp_mem Y)).
  { intros pc Hpc. rewrite HmemY. exact (hfn_code Hfr pc Hpc). }
  assert (HwfY : MemP_wfN tn (lp_mem Y)).
  { rewrite HmemY. exact (hfn_wf Hfr). }
  assert (HrunLDRet : lp_runN tn 2 (TestStateN tn X) = Y).
  { change (lp_runN tn (1 + 1) (TestStateN tn X) = Y).
    rewrite (lp_run_addN tn 1 1 (TestStateN tn X)).
    2: { rewrite HrunLD. exact HhaltL34. }
    rewrite HrunLD, HrunRET. reflexivity. }
  assert (Hrun4 : lp_runN tn 4 X = Y).
  { change (lp_runN tn (2 + 2) X = Y).
    rewrite (lp_run_addN tn 2 2 X).
    2: { rewrite HrunCtrl. exact HhaltT. }
    rewrite HrunCtrl, HrunLDRet. reflexivity. }
  assert (HsafeLDRet : lp_run_safeN tn 2 (TestStateN tn X) fixture_prog_full).
  { change (lp_run_safeN tn (1 + 1) (TestStateN tn X) fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 1) (b := 1).
    - exact HsafeLD.
    - rewrite HrunLD. exact HsafeRET. }
  assert (Hsafe4 : lp_run_safeN tn 4 X fixture_prog_full).
  { change (lp_run_safeN tn (2 + 2) X fixture_prog_full).
    eapply lp_run_safe_appendN with (a := 2) (b := 2).
    - exact HsafeCtrl.
    - rewrite HrunCtrl. exact HsafeLDRet. }
  exists Y.
  split; [exact Hrun4|].
  split; [exact Hsafe4|].
  split; [exact HpcY|].
  split; [exact HhaltY|].
  split; [exact HmemY|].
  split; [exact HlenY|].
  split; [exact HcodeY|].
  split; [exact HwfY|].
  split; [exact Hr0Y|exact Hr13Y].
Qed.

Print Assumptions lp_step_decodeN.
Print Assumptions lp_runN_one.
Print Assumptions haltedframe_exit_runN.
