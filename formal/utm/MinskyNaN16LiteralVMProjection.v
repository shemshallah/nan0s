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

Definition fixture_vm_final : VM :=
  vm_run_p 21025 fixture_prog_full (vm_of_lp lp_reset).

Lemma fixture_vm_final_rlp :
  Rlp literal_final fixture_vm_final.
Proof.
  exact (proj1 fixture_lp_run_refines).
Qed.

Theorem fixture_vm_final_state :
  vm_pc fixture_vm_final = 28 /\
  vm_halted fixture_vm_final = true /\
  vm_reg fixture_vm_final 1 = 4357 /\
  vm_link fixture_vm_final =
    N.to_nat (lget_regN (lp_reg literal_final) 15) /\
  vm_mem fixture_vm_final action_state_addr = 2 /\
  vm_mem fixture_vm_final action_head_addr = 166 /\
  vm_mem fixture_vm_final action_halt_addr = 0 /\
  Rlp literal_final fixture_vm_final.
Proof.
  unfold fixture_vm_final.
  destruct fixture_lp_run_refines as (HRlp & _ & _).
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
  { rewrite (R_reg_eq (lp_to_LState literal_final) fixture_vm_final 1
      HRlpKeep ltac:(lia)).
    exact Hr1L. }
  split; [exact Hlink|].
  split.
  { rewrite (Hmem action_state_addr). exact HstateL. }
  split.
  { rewrite (Hmem action_head_addr). exact HheadL. }
  split.
  { rewrite (Hmem action_halt_addr). exact HhaltCellL. }
  exact HRlpKeep.
Qed.

Print Assumptions fixture_vm_final_rlp.
Print Assumptions fixture_vm_final_state.
