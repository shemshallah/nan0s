(** * N = 256 capstone

    [fixture_bridge_and_finalN] restates the concrete capstone with the
    tape-size-parameterized executor, using [lp_runN_256] to identify it
    with the concrete run. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralRun
  MinskyNaN16LiteralPuts MinskyNaN16Action MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralCompatExecN MinskyNaN16LiteralCapstone.

Theorem fixture_bridge_and_finalN :
  Rlp (lp_runN 256 21025 lp_reset)
      (vm_run_p 21025 fixture_prog_full (vm_of_lp lp_reset)) /\
  lp_halted (lp_runN 256 21025 lp_reset) = true /\
  lp_pc (lp_runN 256 21025 lp_reset) = 28 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_state_addr) = 2 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_head_addr) = 166 /\
  payload_word (mem_get (lp_mem (lp_runN 256 21025 lp_reset))
    action_halt_addr) = 0 /\
  lget_reg (lp_reg (lp_runN 256 21025 lp_reset)) 1 = 4357.
Proof.
  destruct fixture_bridge_and_final as
    (HR & Hh & Hpc & Hs & Hhd & Hht & Hr1).
  rewrite lp_runN_256.
  split; [exact HR|].
  split; [exact Hh|].
  split; [exact Hpc|].
  split; [exact Hs|].
  split; [exact Hhd|].
  split; [exact Hht|exact Hr1].
Qed.

Print Assumptions fixture_bridge_and_finalN.
