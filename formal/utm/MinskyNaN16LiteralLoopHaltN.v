(** * Tape-size-parameterized halted-entry loop iteration

    Once cell 102 holds a nonzero word, the pc 36 prelude takes the
    halted return path and one counter iteration still runs back to pc
    32.  This is the [lp_runN] mirror of [MinskyNaN16LiteralLoopHalt]. *)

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
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopHalt.

Record HaltedFrameN
    (tn : nat) (L : LPState) (c : AddressConfig) (K n head : nat) : Prop := {
  hfn_pc : lp_pc L = 32;
  hfn_halted : lp_halted L = false;
  hfn_len : List.length (lp_reg L) = 16;
  hfn_code : CodeOKmN tn (lp_mem L);
  hfn_wf : MemP_wfN tn (lp_mem L);
  hfn_r11 : lget_regN (lp_reg L) 11 = N.of_nat n;
  hfn_r13 : lget_regN (lp_reg L) 13 = 1%N;
  hfn_r0 : lget_regN (lp_reg L) 0 = 0%N;
  hfn_r15 : lget_regN (lp_reg L) 15 = N.of_nat 32;
  hfn_head_eq : a_head c = (Z.of_nat head - Z.of_nat K)%Z;
  hfn_p100 : word_payload (mem_getN tn (lp_mem L) 100) =
    N.of_nat (a_state c);
  hfn_p101 : word_payload (mem_getN tn (lp_mem L) 101) = N.of_nat head;
  hfn_p99 : word_payload (mem_getN tn (lp_mem L) 99) = N.of_nat tape_lo;
  hfn_p102 : word_payload (mem_getN tn (lp_mem L) 102) <> 0%N;
  hfn_head_bound : head < tn
}.

Arguments hfn_pc {tn L c K n head} _.
Arguments hfn_halted {tn L c K n head} _.
Arguments hfn_len {tn L c K n head} _.
Arguments hfn_code {tn L c K n head} _.
Arguments hfn_wf {tn L c K n head} _.
Arguments hfn_r11 {tn L c K n head} _.
Arguments hfn_r13 {tn L c K n head} _.
Arguments hfn_r0 {tn L c K n head} _.
Arguments hfn_r15 {tn L c K n head} _.
Arguments hfn_head_eq {tn L c K n head} _.
Arguments hfn_p100 {tn L c K n head} _.
Arguments hfn_p101 {tn L c K n head} _.
Arguments hfn_p99 {tn L c K n head} _.
Arguments hfn_p102 {tn L c K n head} _.
Arguments hfn_head_bound {tn L c K n head} _.

Lemma fixture_prog_78_errorN :
  nth_error fixture_prog_full 78 = Some pRET.
Proof. vm_compute. reflexivity. Qed.

Lemma halted_iter_runN :
  forall tn L c K n head,
    0 < n -> S n < 2 ^ 32 ->
    HaltedFrameN tn L c K (S n) head ->
    exists k X,
      lp_runN tn k L = X /\
      HaltedFrameN tn X c K n head.
Proof.
  intros tn L c K n head Hnpos Hnlt Hfr.
  pose proof (hfn_halted Hfr) as HhaltL.
  pose proof (hfn_code Hfr) as HcodeL.
  assert (Hcounter : AtCounterN tn L (S n)).
  { unfold AtCounterN. split; [exact (hfn_pc Hfr)|].
    split; [exact (hfn_halted Hfr)|].
    split; [exact (hfn_len Hfr)|].
    split; [exact (hfn_code Hfr)|].
    split; [exact (hfn_r11 Hfr)| exact (hfn_r13 Hfr)]. }
  destruct (loop_sub_jmp_succN tn L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCallTN tn (TestStateN tn L)).
  { unfold AtCallTN. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestStateN. rewrite lp_execN_reg_length.
      unfold SubStateN. rewrite lp_execN_reg_length.
      exact (hfn_len Hfr).
    - apply (TestStateN_codeN tn L (S n) Hcounter). }
  assert (Hrun3 : lp_runN tn 3 L = CallStateN tn (TestStateN tn L)).
  { change (lp_runN tn (2 + 1) L = CallStateN tn (TestStateN tn L)).
    rewrite (lp_run_addN tn 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_runN tn (TestStateN tn L) Hcall). }
  assert (Hsi : StepInvN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head).
  { unfold StepInvN. repeat match goal with |- _ /\ _ => split end.
    - apply CallStateN_pc.
    - apply CallStateN_halted. exact Hcall.
    - unfold CallStateN. rewrite lp_execN_reg_length.
      exact (AtCallTN_length tn (TestStateN tn L) Hcall).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (hfn_wf Hfr).
    - unfold CodeOKmN. intros pc Hpc.
      rewrite CallStateN_mem, (TestStateN_mem tn L).
      apply HcodeL. exact Hpc.
    - apply CallStateN_regN15. exact Hcall.
    - unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 0) by lia.
      unfold TestStateN. rewrite lp_execN_jmp_regN.
      unfold SubStateN.
      rewrite (lp_execN_sub_regN_neq tn L 11 11 13 0) by lia.
      exact (hfn_r0 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (hfn_p100 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (hfn_p101 Hfr).
    - unfold CallStateN. rewrite lp_execN_call_mem, (TestStateN_mem tn L).
      exact (hfn_p99 Hfr).
    - exact (hfn_head_bound Hfr). }
  assert (Hne : word_payload
      (mem_getN tn (lp_mem (CallStateN tn (TestStateN tn L))) 102) <> 0%N).
  { rewrite CallStateN_mem, (TestStateN_mem tn L). exact (hfn_p102 Hfr). }
  assert (Hsp3 : lp_runN tn 3 (CallStateN tn (TestStateN tn L)) =
      SP3N tn (CallStateN tn (TestStateN tn L))).
  { rewrite (lp_run_succN tn 2 (CallStateN tn (TestStateN tn L))
      (SIN_halted tn _ (a_state c) head Hsi)).
    rewrite (SP1_stepN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
    rewrite (lp_run_succN tn 1
      (SP1N tn (CallStateN tn (TestStateN tn L)))
      (SP1_haltedN tn _ (a_state c) head Hsi)).
    rewrite (SP2_stepN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
    rewrite (lp_run_succN tn 0
      (SP2N tn (CallStateN tn (TestStateN tn L)))
      (SP2_haltedN tn _ (a_state c) head Hsi)).
    apply (SP3_stepN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi). }
  assert (HretStep : lp_stepN tn
      (SP3N tn (CallStateN tn (TestStateN tn L))) =
      lp_execN tn (SP3N tn (CallStateN tn (TestStateN tn L))) pRET).
  { unfold lp_stepN.
    rewrite (SP3_pc_haltN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi Hne).
    rewrite (SP3_codeN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi 78 ltac:(lia)).
    rewrite fixture_prog_78_errorN. reflexivity. }
  assert (Hret : lp_runN tn 1
      (SP3N tn (CallStateN tn (TestStateN tn L))) =
      lp_execN tn (SP3N tn (CallStateN tn (TestStateN tn L))) pRET).
  { rewrite (lp_run_succN tn 0
      (SP3N tn (CallStateN tn (TestStateN tn L)))
      (SP3_haltedN tn (CallStateN tn (TestStateN tn L))
        (a_state c) head Hsi)).
    exact HretStep. }
  assert (Hrun6 : lp_runN tn 6 L =
      SP3N tn (CallStateN tn (TestStateN tn L))).
  { change (lp_runN tn (3 + 3) L =
      SP3N tn (CallStateN tn (TestStateN tn L))).
    rewrite (lp_run_addN tn 3 3 L).
    2: { rewrite Hrun3. apply (CallStateN_halted tn (TestStateN tn L) Hcall). }
    rewrite Hrun3. exact Hsp3. }
  assert (Hrun7 : lp_runN tn 7 L =
      lp_execN tn (SP3N tn (CallStateN tn (TestStateN tn L))) pRET).
  { change (lp_runN tn (6 + 1) L =
      lp_execN tn (SP3N tn (CallStateN tn (TestStateN tn L))) pRET).
    rewrite (lp_run_addN tn 6 1 L).
    2: { rewrite Hrun6.
         apply (SP3_haltedN tn (CallStateN tn (TestStateN tn L))
           (a_state c) head Hsi). }
    rewrite Hrun6. exact Hret. }
  assert (Hr11SP3 : lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 11 =
      N.of_nat n).
  { unfold SP3N, SP2N, SP1N.
    rewrite lp_execN_jmp_regN, lp_execN_cmp_regN,
      (lp_execN_ld_regN_neq tn _ 1 0 102 11) by lia.
    rewrite CallStateN_regN11. exact Hr11T. }
  assert (Hr13SP3 : lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 13 = 1%N).
  { unfold SP3N, SP2N, SP1N.
    rewrite lp_execN_jmp_regN, lp_execN_cmp_regN,
      (lp_execN_ld_regN_neq tn _ 1 0 102 13) by lia.
    unfold CallStateN. rewrite (lp_execN_call_regN_neq tn _ 36 13) by lia.
    unfold TestStateN. rewrite lp_execN_jmp_regN.
    unfold SubStateN.
    rewrite (lp_execN_sub_regN_neq tn L 11 11 13 13) by lia.
    exact (hfn_r13 Hfr). }
  exists 7, (lp_execN tn
    (SP3N tn (CallStateN tn (TestStateN tn L))) pRET).
  split; [exact Hrun7|].
  refine {| hfn_pc := _;
            hfn_halted := _;
            hfn_len := _;
            hfn_code := _;
            hfn_wf := _;
            hfn_r11 := _;
            hfn_r13 := _;
            hfn_r0 := _;
            hfn_r15 := _;
            hfn_head_eq := hfn_head_eq Hfr;
            hfn_p100 := _;
            hfn_p101 := _;
            hfn_p99 := _;
            hfn_p102 := _;
            hfn_head_bound := hfn_head_bound Hfr |}.
  - rewrite lp_execN_ret_pc.
    apply (reg15_of_N (SP3N tn (CallStateN tn (TestStateN tn L))) 32
      (SP3_reg15N tn (CallStateN tn (TestStateN tn L))
        (a_state c) head Hsi)).
  - rewrite lp_execN_ret_halted.
    apply (SP3_haltedN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
  - rewrite lp_execN_reg_length.
    apply (SP3_lenN tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact HcodeL.
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact (hfn_wf Hfr).
  - change (lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 11 =
      N.of_nat n). exact Hr11SP3.
  - change (lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 13 = 1%N).
    exact Hr13SP3.
  - change (lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 0 = 0%N).
    apply (SP3_reg0N tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
  - change (lget_regN
      (lp_reg (SP3N tn (CallStateN tn (TestStateN tn L)))) 15 =
      N.of_nat 32).
    apply (SP3_reg15N tn (CallStateN tn (TestStateN tn L))
      (a_state c) head Hsi).
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact (hfn_p100 Hfr).
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact (hfn_p101 Hfr).
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact (hfn_p99 Hfr).
  - rewrite lp_execN_ret_mem, SP3_memN, CallStateN_mem, (TestStateN_mem tn L).
    exact (hfn_p102 Hfr).
Qed.

Print Assumptions halted_iter_runN.
