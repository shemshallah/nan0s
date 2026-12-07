(** * The halted-entry loop iteration

    Once the simulation has written a nonzero halt word to cell 102,
    the prelude at pc 36 takes the `JMP pNE 78` path and the body is
    skipped.  This module proves that one counter iteration still runs
    and returns to pc 32, preserving the halted frame.  Together with
    [body_iter_run] this covers both branches of the run100 driver. *)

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
  MinskyNaN16LiteralLoopFrame MinskyNaN16LiteralLoopStep.

Record HaltedFrame
    (L : LPState) (c : AddressConfig) (K n head : nat) : Prop := {
  hf_pc : lp_pc L = 32;
  hf_halted : lp_halted L = false;
  hf_len : List.length (lp_reg L) = 16;
  hf_code : CodeOK L;
  hf_wf : MemP_wf (lp_mem L);
  hf_r11 : lget_regN (lp_reg L) 11 = N.of_nat n;
  hf_r13 : lget_regN (lp_reg L) 13 = 1%N;
  hf_r0 : lget_regN (lp_reg L) 0 = 0%N;
  hf_r15 : lget_regN (lp_reg L) 15 = N.of_nat 32;
  hf_head_eq : a_head c = (Z.of_nat head - Z.of_nat K)%Z;
  hf_p100 : word_payload (mem_get (lp_mem L) 100) = N.of_nat (a_state c);
  hf_p101 : word_payload (mem_get (lp_mem L) 101) = N.of_nat head;
  hf_p99 : word_payload (mem_get (lp_mem L) 99) = N.of_nat tape_lo;
  hf_p102 : word_payload (mem_get (lp_mem L) 102) <> 0%N;
  hf_head_bound : head < 256
}.

Arguments hf_pc {L c K n head} _.
Arguments hf_halted {L c K n head} _.
Arguments hf_len {L c K n head} _.
Arguments hf_code {L c K n head} _.
Arguments hf_wf {L c K n head} _.
Arguments hf_r11 {L c K n head} _.
Arguments hf_r13 {L c K n head} _.
Arguments hf_r0 {L c K n head} _.
Arguments hf_r15 {L c K n head} _.
Arguments hf_head_eq {L c K n head} _.
Arguments hf_p100 {L c K n head} _.
Arguments hf_p101 {L c K n head} _.
Arguments hf_p99 {L c K n head} _.
Arguments hf_p102 {L c K n head} _.
Arguments hf_head_bound {L c K n head} _.

(** The instruction at pc 78 is the common return. *)

Lemma fixture_prog_78_error :
  nth_error fixture_prog_full 78 = Some pRET.
Proof. vm_compute. reflexivity. Qed.

Lemma halted_iter_run :
  forall L c K n head,
    0 < n -> S n < 2 ^ 32 ->
    HaltedFrame L c K (S n) head ->
    exists k X,
      lp_run k L = X /\
      HaltedFrame X c K n head.
Proof.
  intros L c K n head Hnpos Hnlt Hfr.
  pose proof (hf_halted Hfr) as HhaltL.
  pose proof (hf_code Hfr) as HcodeL. unfold CodeOK in HcodeL.
  assert (Hcounter : AtCounter L (S n)).
  { unfold AtCounter. split; [exact (hf_pc Hfr)|].
    split; [exact (hf_halted Hfr)|].
    split; [exact (hf_len Hfr)|].
    split; [exact (hf_code Hfr)|].
    split; [exact (hf_r11 Hfr)| exact (hf_r13 Hfr)]. }
  destruct (loop_sub_jmp_succ L n Hnpos Hnlt Hcounter)
    as [Hrun2 [HpcT [HhaltT [Hr11T HmemT]]]].
  assert (Hcall : AtCall (TestState L)).
  { unfold AtCall. split; [exact HpcT|].
    split; [exact HhaltT|].
    split.
    - unfold TestState. rewrite lp_exec_reg_length.
      unfold SubState. rewrite lp_exec_reg_length.
      exact (hf_len Hfr).
    - apply (TestState_code L (S n) Hcounter). }
  assert (Hrun3 : lp_run 3 L = CallState (TestState L)).
  { change (lp_run (2 + 1) L = CallState (TestState L)).
    rewrite (lp_run_add 2 1 L).
    2: { rewrite Hrun2. exact HhaltT. }
    rewrite Hrun2. apply (loop_call_run (TestState L) Hcall). }
  assert (Hsi : StepInv (CallState (TestState L)) (a_state c) head).
  { unfold StepInv. repeat match goal with |- _ /\ _ => split end.
    - apply CallState_pc.
    - apply CallState_halted. exact Hcall.
    - unfold CallState. rewrite lp_exec_reg_length.
      exact (AtCall_length (TestState L) Hcall).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (hf_wf Hfr).
    - unfold CodeOKm. intros pc Hpc.
      rewrite CallState_mem, (TestState_mem L).
      apply HcodeL. exact Hpc.
    - apply CallState_regN15. exact Hcall.
    - unfold CallState. rewrite (lp_exec_call_regN_neq _ 36 0) by lia.
      unfold TestState. rewrite lp_exec_jmp_regN.
      unfold SubState.
      rewrite (lp_exec_sub_regN_neq L 11 11 13 0) by lia.
      exact (hf_r0 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (hf_p100 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (hf_p101 Hfr).
    - unfold CallState. rewrite lp_exec_call_mem, (TestState_mem L).
      exact (hf_p99 Hfr).
    - exact (hf_head_bound Hfr). }
  assert (Hne : word_payload
      (mem_get (lp_mem (CallState (TestState L))) 102) <> 0%N).
  { rewrite CallState_mem, (TestState_mem L). exact (hf_p102 Hfr). }
  assert (Hsp3 : lp_run 3 (CallState (TestState L)) =
      SP3 (CallState (TestState L))).
  { rewrite (lp_run_succ 2 (CallState (TestState L))
      (SI_halted (CallState (TestState L)) (a_state c) head Hsi)).
    rewrite (SP1_step (CallState (TestState L)) (a_state c) head Hsi).
    rewrite (lp_run_succ 1 (SP1 (CallState (TestState L)))
      (SP1_halted (CallState (TestState L)) (a_state c) head Hsi)).
    rewrite (SP2_step (CallState (TestState L)) (a_state c) head Hsi).
    rewrite (lp_run_succ 0 (SP2 (CallState (TestState L)))
      (SP2_halted (CallState (TestState L)) (a_state c) head Hsi)).
    apply (SP3_step (CallState (TestState L)) (a_state c) head Hsi). }
  assert (HretStep : lp_step (SP3 (CallState (TestState L))) =
      lp_exec (SP3 (CallState (TestState L))) pRET).
  { unfold lp_step.
    rewrite (SP3_pc_halt (CallState (TestState L)) (a_state c) head Hsi Hne).
    rewrite (SP3_code (CallState (TestState L)) (a_state c) head Hsi 78
      ltac:(lia)).
    rewrite fixture_prog_78_error. reflexivity. }
  assert (Hret : lp_run 1 (SP3 (CallState (TestState L))) =
      lp_exec (SP3 (CallState (TestState L))) pRET).
  { rewrite (lp_run_succ 0 (SP3 (CallState (TestState L)))
      (SP3_halted (CallState (TestState L)) (a_state c) head Hsi)).
    exact HretStep. }
  assert (Hrun6 : lp_run 6 L = SP3 (CallState (TestState L))).
  { change (lp_run (3 + 3) L = SP3 (CallState (TestState L))).
    rewrite (lp_run_add 3 3 L).
    2: { rewrite Hrun3. apply (CallState_halted (TestState L) Hcall). }
    rewrite Hrun3. exact Hsp3. }
  assert (Hrun7 : lp_run 7 L =
      lp_exec (SP3 (CallState (TestState L))) pRET).
  { change (lp_run (6 + 1) L =
      lp_exec (SP3 (CallState (TestState L))) pRET).
    rewrite (lp_run_add 6 1 L).
    2: { rewrite Hrun6.
         apply (SP3_halted (CallState (TestState L)) (a_state c) head Hsi). }
    rewrite Hrun6. exact Hret. }
  assert (Hr11SP3 : lget_regN
      (lp_reg (SP3 (CallState (TestState L)))) 11 = N.of_nat n).
  { unfold SP3, SP2, SP1.
    rewrite lp_exec_jmp_regN, lp_exec_cmp_regN,
      (lp_exec_ld_regN_neq _ 1 0 102 11) by lia.
    rewrite CallState_regN11. exact Hr11T. }
  assert (Hr13SP3 : lget_regN
      (lp_reg (SP3 (CallState (TestState L)))) 13 = 1%N).
  { unfold SP3, SP2, SP1.
    rewrite lp_exec_jmp_regN, lp_exec_cmp_regN,
      (lp_exec_ld_regN_neq _ 1 0 102 13) by lia.
    unfold CallState. rewrite (lp_exec_call_regN_neq _ 36 13) by lia.
    unfold TestState. rewrite lp_exec_jmp_regN.
    unfold SubState.
    rewrite (lp_exec_sub_regN_neq L 11 11 13 13) by lia.
    exact (hf_r13 Hfr). }
  exists 7, (lp_exec (SP3 (CallState (TestState L))) pRET).
  split; [exact Hrun7|].
  refine {| hf_pc := _;
            hf_halted := _;
            hf_len := _;
            hf_code := _;
            hf_wf := _;
            hf_r11 := _;
            hf_r13 := _;
            hf_r0 := _;
            hf_r15 := _;
            hf_head_eq := hf_head_eq Hfr;
            hf_p100 := _;
            hf_p101 := _;
            hf_p99 := _;
            hf_p102 := _;
            hf_head_bound := hf_head_bound Hfr |}.
  - rewrite lp_exec_ret_pc.
    apply (reg15_of_N (SP3 (CallState (TestState L))) 32
      (SP3_reg15 (CallState (TestState L)) (a_state c) head Hsi)).
  - rewrite lp_exec_ret_halted.
    apply (SP3_halted (CallState (TestState L)) (a_state c) head Hsi).
  - rewrite lp_exec_reg_length.
    apply (SP3_len (CallState (TestState L)) (a_state c) head Hsi).
  - unfold CodeOK. intros pc Hpc.
    rewrite lp_exec_ret_mem, SP3_mem.
    apply HcodeL. exact Hpc.
  - rewrite lp_exec_ret_mem, SP3_mem. exact (hf_wf Hfr).
  - change (lget_regN (lp_reg (SP3 (CallState (TestState L)))) 11 =
      N.of_nat n). exact Hr11SP3.
  - change (lget_regN (lp_reg (SP3 (CallState (TestState L)))) 13 = 1%N).
    exact Hr13SP3.
  - change (lget_regN (lp_reg (SP3 (CallState (TestState L)))) 0 = 0%N).
    apply (SP3_reg0 (CallState (TestState L)) (a_state c) head Hsi).
  - change (lget_regN (lp_reg (SP3 (CallState (TestState L)))) 15 =
      N.of_nat 32).
    apply (SP3_reg15 (CallState (TestState L)) (a_state c) head Hsi).
  - rewrite lp_exec_ret_mem, SP3_mem. exact (hf_p100 Hfr).
  - rewrite lp_exec_ret_mem, SP3_mem. exact (hf_p101 Hfr).
  - rewrite lp_exec_ret_mem, SP3_mem. exact (hf_p99 Hfr).
  - rewrite lp_exec_ret_mem, SP3_mem. exact (hf_p102 Hfr).
Qed.

Print Assumptions halted_iter_run.
