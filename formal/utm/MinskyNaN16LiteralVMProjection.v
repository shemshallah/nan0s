(** * Final canonical-VM projections for the concrete fixture

    Projects the final VM PC, halted flag, register [r1], link register,
    and control/data cells from [fixture_lp_run_refines] together with
    [literal_full_run_pass]. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralRun
  MinskyNaN16LiteralPuts MinskyNaN16Action.

Open Scope nat_scope.

Lemma Rlp_literal_final_projections :
  forall vm,
    Rlp literal_final vm ->
    vm_pc vm = 28 /\
    vm_halted vm = true /\
    vm_reg vm 1 = 4357 /\
    vm_link vm = N.to_nat (lget_regN (lp_reg literal_final) 15) /\
    vm_mem vm action_state_addr = 2 /\
    vm_mem vm action_head_addr = 166 /\
    vm_mem vm action_halt_addr = 0.
Proof.
  intros vm HRlp.
  pose proof HRlp as HRlpKeep.
  destruct literal_full_run_pass as
    (HhaltL & HpcL & HstateL & HheadL & HhaltCellL & _ & Hr1L & _).
  destruct HRlp as
    (Hpc & _ & _ & Hlink & Hmem & _ & _ & _ & HhaltVM & Hbound).
  split.
  { rewrite Hpc. exact HpcL. }
  split.
  { rewrite HhaltVM. exact HhaltL. }
  split.
  { rewrite (R_reg_eq (lp_to_LState literal_final) vm 1
      HRlpKeep ltac:(lia)).
    exact Hr1L. }
  split; [exact Hlink|].
  split.
  { rewrite (Hmem action_state_addr). exact HstateL. }
  split.
  { rewrite (Hmem action_head_addr). exact HheadL. }
  { rewrite (Hmem action_halt_addr). exact HhaltCellL. }
Qed.

Theorem fixture_vm_final_state :
  exists vm,
    Rlp literal_final vm /\
    vm_pc vm = 28 /\
    vm_halted vm = true /\
    vm_reg vm 1 = 4357 /\
    vm_link vm = N.to_nat (lget_regN (lp_reg literal_final) 15) /\
    vm_mem vm action_state_addr = 2 /\
    vm_mem vm action_head_addr = 166 /\
    vm_mem vm action_halt_addr = 0.
Proof.
  destruct fixture_lp_run_refines as (HRlp & _ & _).
  eexists. split; [exact HRlp|].
  exact (Rlp_literal_final_projections _ HRlp).
Qed.

Print Assumptions Rlp_literal_final_projections.
Print Assumptions fixture_vm_final_state.
