(** * Executing the main-program HALT calls through the writes loop

    The FAIL (pc 96) and PASS (pc 26) entries both execute a one-instruction
    pointer setup, call the writes subroutine at pc 84, and then reach a
    HALT instruction at pc 98 or pc 28 respectively.  This module proves
    the corresponding safe literal runs and preserves the memory image
    and the nonzero halt cell through the HALT. *)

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
  MinskyNaN16LiteralX86MainExit MinskyNaN16LiteralX86PutsHalt
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition payload_at (tn : nat) (L : LPState) (a : nat) : N :=
  word_payload (mem_getN tn (lp_mem L) a).

Lemma lt_4352_two32 : 4352 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 13);
    [apply Nat.ltb_lt; vm_compute; reflexivity | apply Nat.pow_le_mono_r; lia].
Qed.

Lemma lt_4359_two32 : 4359 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 13);
    [apply Nat.ltb_lt; vm_compute; reflexivity | apply Nat.pow_le_mono_r; lia].
Qed.

Lemma mov1_call84_haltsN :
  forall tn L q a,
    lp_pc L = q ->
    ((q = 96 /\ a = 4359) \/ (q = 26 /\ a = 4352)) ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    (payload_at tn L a < 256)%N ->
    (payload_at tn L action_halt_addr <> 0%N) ->
    exists k Y,
      lp_runN tn k L = Y /\
      lp_run_safeN tn k L fixture_prog_full /\
      lp_halted Y = true /\
      lp_pc Y = S (S q) /\
      lp_mem Y = lp_mem L /\
      (payload_at tn Y action_halt_addr <> 0%N).
Proof.
  intros tn L q a Hpc Hqa Hhalt Hlen Hcode Hwf Hr0 Hr13 Hpay Hcell.
  assert (HnthMov : nth_error fixture_prog_full q = Some (pMOVI 1 a)).
  { destruct Hqa as [[Hq Ha]|[Hq Ha]]; rewrite Hq, Ha;
      vm_compute; reflexivity. }
  assert (Himm32 : a < 2 ^ 32).
  { destruct Hqa as [[_ Ha]|[_ Ha]]; rewrite Ha;
      [exact lt_4359_two32 | exact lt_4352_two32]. }
  assert (Hqlt : q < 99).
  { destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq; lia. }
  assert (HqSlt : S q < 99).
  { destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq; lia. }
  assert (HqSSlt : S (S q) < 99).
  { destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq; lia. }
  set (F1 := lp_execN tn L (pMOVI 1 a)).
  assert (Hstep1 : lp_stepN tn L = F1).
  { unfold F1.
    exact (lp_step_decodeN tn L q (pMOVI 1 a)
      Hpc Hqlt Hcode HnthMov). }
  assert (Hrun1 : lp_runN tn 1 L = F1).
  { rewrite (lp_runN_one tn L Hhalt). exact Hstep1. }
  assert (Hsafe1 : lp_run_safeN tn 1 L fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact Hhalt.
    - rewrite Hpc. rewrite (Hcode q ltac:(lia)). rewrite HnthMov.
      reflexivity.
    - rewrite Hpc. rewrite HnthMov. reflexivity.
    - apply LPInstrSideN_movi; [lia|lia|exact Himm32]. }
  assert (HpcF1 : lp_pc F1 = S q).
  { unfold F1. rewrite lp_execN_movi_pc, Hpc. reflexivity. }
  assert (HhaltF1 : lp_halted F1 = false).
  { unfold F1. rewrite lp_execN_movi_halted. exact Hhalt. }
  assert (HmemF1 : lp_mem F1 = lp_mem L).
  { unfold F1. apply literal_lp_memN_pMOVI. }
  assert (HlenF1 : List.length (lp_reg F1) = 16).
  { unfold F1. rewrite lp_execN_reg_length. exact Hlen. }
  assert (HcodeF1 : CodeOKmN tn (lp_mem F1)).
  { intros pc Hlt. rewrite HmemF1. exact (Hcode pc Hlt). }
  assert (HwfF1 : MemP_wfN tn (lp_mem F1)).
  { rewrite HmemF1. exact Hwf. }
  assert (Hr0F1 : lget_regN (lp_reg F1) 0 = 0%N).
  { unfold F1.
    rewrite (lp_execN_movi_regN_neq tn L 1 a 0) by lia.
    exact Hr0. }
  assert (Hr13F1 : lget_regN (lp_reg F1) 13 = 1%N).
  { unfold F1.
    rewrite (lp_execN_movi_regN_neq tn L 1 a 13) by lia.
    exact Hr13. }
  assert (Hr1F1_N : lget_regN (lp_reg F1) 1 = N.of_nat a).
  { unfold F1.
    apply (lp_execN_movi_regN_eq tn L 1 a).
    rewrite Hlen. lia. }
  assert (Hr1F1 : lget_reg (lp_reg F1) 1 = a).
  { unfold lget_reg. rewrite Hr1F1_N. apply Nat2N.id. }

  assert (HnthCall : nth_error fixture_prog_full (S q) = Some (pCALL 84)).
  { destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq;
      vm_compute; reflexivity. }
  assert (HpcF1lt : lp_pc F1 < 99).
  { rewrite HpcF1. destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq; lia. }
  set (F2 := lp_execN tn F1 (pCALL 84)).
  assert (Hstep2 : lp_stepN tn F1 = F2).
  { unfold F2.
    exact (lp_step_decodeN tn F1 (S q) (pCALL 84)
      HpcF1 HqSlt HcodeF1 HnthCall). }
  assert (Hrun2 : lp_runN tn 1 F1 = F2).
  { rewrite (lp_runN_one tn F1 HhaltF1). exact Hstep2. }
  assert (Hsafe2 : lp_run_safeN tn 1 F1 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact HhaltF1.
    - rewrite HpcF1. rewrite (HcodeF1 (S q) HqSlt).
      rewrite HnthCall. reflexivity.
    - rewrite HpcF1. rewrite HnthCall. reflexivity.
    - apply LPInstrSideN_call. exact HpcF1lt. }
  assert (HpcF2 : lp_pc F2 = 84).
  { unfold F2. apply lp_execN_call_pc. }
  assert (HhaltF2 : lp_halted F2 = false).
  { unfold F2. rewrite lp_execN_call_halted. exact HhaltF1. }
  assert (HmemF2 : lp_mem F2 = lp_mem L).
  { unfold F2. rewrite lp_execN_call_mem. exact HmemF1. }
  assert (HlenF2 : List.length (lp_reg F2) = 16).
  { unfold F2. rewrite lp_execN_reg_length. exact HlenF1. }
  assert (HcodeF2 : CodeOKmN tn (lp_mem F2)).
  { intros pc Hlt. rewrite HmemF2. exact (Hcode pc Hlt). }
  assert (HwfF2 : MemP_wfN tn (lp_mem F2)).
  { rewrite HmemF2. exact Hwf. }
  assert (Hr0F2 : lget_regN (lp_reg F2) 0 = 0%N).
  { unfold F2.
    rewrite (lp_execN_call_regN_neq tn F1 84 0) by lia.
    exact Hr0F1. }
  assert (Hr13F2 : lget_regN (lp_reg F2) 13 = 1%N).
  { unfold F2.
    rewrite (lp_execN_call_regN_neq tn F1 84 13) by lia.
    exact Hr13F1. }
  assert (Hr1F2 : lget_reg (lp_reg F2) 1 = a).
  { unfold F2, lget_reg.
    rewrite (lp_execN_call_regN_neq tn F1 84 1) by lia.
    rewrite Hr1F1_N. apply Nat2N.id. }
  assert (Hr15F2_N : lget_regN (lp_reg F2) 15 = N.of_nat (S (S q))).
  { unfold F2.
    rewrite (lp_execN_call_regN_eq tn F1 84 15 eq_refl HlenF1).
    rewrite HpcF1. reflexivity. }
  assert (HretF2 : lget_reg (lp_reg F2) 15 = S (S q)).
  { unfold lget_reg. rewrite Hr15F2_N. apply Nat2N.id. }
  assert (HpayF2 : (puts_payload tn F2 < 256)%N).
  { unfold puts_payload, payload_at in *.
    rewrite HmemF2, Hr1F2.
    exact Hpay. }
  destruct (puts_pc84_haltsN tn F2 HpcF2 HhaltF2 HlenF2 HcodeF2 HwfF2
    Hr0F2 Hr13F2 HpayF2) as [kp [Y1 HrestP]].
  destruct HrestP as (HrunP & HsafeP & HpcY1 & HhaltY1 & HmemY1 & HlenY1 &
        HcodeY1 & HwfY1 & Hr0Y1 & Hr13Y1 & Hr15Y1).
  assert (HpcY1' : lp_pc Y1 = S (S q)).
  { rewrite HpcY1, HretF2. reflexivity. }
  assert (HnthHalt : nth_error fixture_prog_full (S (S q)) = Some pHALT).
  { destruct Hqa as [[Hq _]|[Hq _]]; rewrite Hq;
      vm_compute; reflexivity. }
  set (F3 := lp_execN tn Y1 pHALT).
  assert (Hstep3 : lp_stepN tn Y1 = F3).
  { unfold F3.
    exact (lp_step_decodeN tn Y1 (S (S q)) pHALT
      HpcY1' HqSSlt HcodeY1 HnthHalt). }
  assert (Hrun3 : lp_runN tn 1 Y1 = F3).
  { rewrite (lp_runN_one tn Y1 HhaltY1). exact Hstep3. }
  assert (Hsafe3 : lp_run_safeN tn 1 Y1 fixture_prog_full).
  { eapply lp_run_safe_one_stepN.
    - exact HhaltY1.
    - rewrite HpcY1'. rewrite (HcodeY1 (S (S q)) HqSSlt).
      rewrite HnthHalt. reflexivity.
    - rewrite HpcY1'. rewrite HnthHalt. reflexivity.
    - unfold LPInstrSideN. exact I. }
  assert (HpcF3 : lp_pc F3 = S (S q)).
  { unfold F3. rewrite lp_execN_halt_pc. exact HpcY1'. }
  assert (HhaltF3 : lp_halted F3 = true).
  { unfold F3. apply lp_execN_halt_halted. }
  assert (HmemF3 : lp_mem F3 = lp_mem L).
  { unfold F3. rewrite lp_execN_halt_mem, HmemY1, HmemF2.
    reflexivity. }
  assert (HcellF3 : payload_at tn F3 action_halt_addr <> 0%N).
  { unfold payload_at in *.
    rewrite HmemF3. exact Hcell. }
  assert (Hrun12 : lp_runN tn 2 L = F2).
  { change (lp_runN tn (1 + 1) L = F2).
    exact (lp_runN_append_eq tn 1 1 L F1 F2 Hrun1 HhaltF1 Hrun2). }
  assert (Hrun12p : lp_runN tn (2 + kp) L = Y1).
  { exact (lp_runN_append_eq tn 2 kp L F2 Y1 Hrun12 HhaltF2 HrunP). }
  assert (HrunAll : lp_runN tn (2 + kp + 1) L = F3).
  { exact (lp_runN_append_eq tn (2 + kp) 1 L Y1 F3 Hrun12p HhaltY1 Hrun3). }
  assert (Hsafe12 : lp_run_safeN tn 2 L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 1 1 L F1 fixture_prog_full
      Hrun1 Hsafe1 Hsafe2). }
  assert (Hsafe12p : lp_run_safeN tn (2 + kp) L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn 2 kp L F2 fixture_prog_full
      Hrun12 Hsafe12 HsafeP). }
  assert (HsafeAll : lp_run_safeN tn (2 + kp + 1) L fixture_prog_full).
  { exact (lp_run_safeN_append_eq tn (2 + kp) 1 L Y1 fixture_prog_full
      Hrun12p Hsafe12p Hsafe3). }
  exists (2 + kp + 1), F3.
  split; [exact HrunAll|].
  split; [exact HsafeAll|].
  split; [exact HhaltF3|].
  split; [exact HpcF3|].
  split; [exact HmemF3|exact HcellF3].
Qed.

Lemma main_exit_paths_haltsN :
  forall tn L,
    (lp_pc L = 96 \/ lp_pc L = 26) ->
    lp_halted L = false ->
    List.length (lp_reg L) = 16 ->
    CodeOKmN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem L) ->
    lget_regN (lp_reg L) 0 = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    (payload_at tn L 4359 < 256)%N ->
    (payload_at tn L 4352 < 256)%N ->
    (payload_at tn L action_halt_addr <> 0%N) ->
    exists k Y,
      lp_runN tn k L = Y /\
      lp_run_safeN tn k L fixture_prog_full /\
      lp_halted Y = true /\
      lp_mem Y = lp_mem L /\
      (payload_at tn Y action_halt_addr <> 0%N).
Proof.
  intros tn L HpcCase Hhalt Hlen Hcode Hwf Hr0 Hr13 Hpay9 Hpay2 Hcell.
  destruct HpcCase as [Hpc96 | Hpc26].
  - destruct (mov1_call84_haltsN tn L 96 4359 Hpc96
      ltac:(left; split; reflexivity) Hhalt Hlen Hcode Hwf Hr0 Hr13
      Hpay9 Hcell) as [k [Y Hrest]].
    destruct Hrest as (Hrun & Hsafe & HhaltY & HpcY & HmemY & HcellY).
    exists k, Y. split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact HhaltY|].
    split; [exact HmemY|exact HcellY].
  - destruct (mov1_call84_haltsN tn L 26 4352 Hpc26
      ltac:(right; split; reflexivity) Hhalt Hlen Hcode Hwf Hr0 Hr13
      Hpay2 Hcell) as [k [Y Hrest]].
    destruct Hrest as (Hrun & Hsafe & HhaltY & HpcY & HmemY & HcellY).
    exists k, Y. split; [exact Hrun|].
    split; [exact Hsafe|].
    split; [exact HhaltY|].
    split; [exact HmemY|exact HcellY].
Qed.

Print Assumptions lt_4352_two32.
Print Assumptions lt_4359_two32.
Print Assumptions mov1_call84_haltsN.
Print Assumptions main_exit_paths_haltsN.
