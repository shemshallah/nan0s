(** * Generic main self-test from pc 7 to a FAIL/PASS exit

    Combines the prefix checks and the 73-cell comparison loop into a
    single safe literal run from pc 7 to pc 96 or pc 26, preserving the
    memory image (including the nonzero halt cell 102) and the main
    invariants.  The caller then invokes the two HALT epilogues proved in
    [MinskyNaN16LiteralX86MainHalt]. *)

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
  MinskyNaN16LiteralX86MainPrefix MinskyNaN16LiteralX86MainCompare
  MinskyNaN16LiteralX86MainArith
  MinskyNaN16Action MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem main_pc7_to_exitN :
  forall tn L,
    lp_pc L = 7 ->
    MainInvN tn L ->
    (word_payload (mem_getN tn (lp_mem L) action_halt_addr) <> 0%N) ->
    exists k Z,
      lp_runN tn k L = Z /\
      lp_run_safeN tn k L fixture_prog_full /\
      (lp_pc Z = 96 \/ lp_pc Z = 26) /\
      lp_mem Z = lp_mem L /\
      MainInvN tn Z /\
      (word_payload (mem_getN tn (lp_mem Z) action_halt_addr) <> 0%N).
Proof.
  intros tn L Hpc Hinv Hcell.
  destruct (main_prefix_pc7N tn L Hpc Hinv)
    as [k1 Y [Hrun1 [Hsafe1 [Hmem1 [Hinv1 Hout]]]]].
  destruct Hout as [Hpc96 | Hloop].
  - exists k1, Y.
    split; [exact Hrun1|].
    split; [exact Hsafe1|].
    split; [left; exact Hpc96|].
    split; [exact Hmem1|].
    split; [exact Hinv1|].
    rewrite Hmem1. exact Hcell.
  - destruct Hloop as (Hpc18 & Hr3 & Hr4 & Hr5).
    assert (HinvCell : CellInvN tn L 0 Y).
    { constructor.
      - exact Hpc18.
      - exact (minv_halted Hinv1).
      - exact Hmem1.
      - change (lget_regN (lp_reg Y) 3 = N.of_nat (4224 + 0)).
        exact Hr3.
      - change (lget_regN (lp_reg Y) 4 = N.of_nat (1576 + 0)).
        exact Hr4.
      - change (lget_regN (lp_reg Y) 5 = N.of_nat (73 - 0)).
        exact Hr5.
      - exact (minv_r0 Hinv1).
      - exact (minv_r13 Hinv1).
      - exact (minv_code Hinv1).
      - exact (minv_wf Hinv1).
      - exact (minv_len Hinv1). }
    destruct (main_cell_loop_pc7N tn L Y HinvCell)
      as [k2 Z [Hrun2 [Hsafe2 [HmemZ [HinvZ HpcZ]]]]].
    exists (k1 + k2), Z.
    split.
    + exact (lp_runN_append_eq tn k1 k2 L Y Z Hrun1
        (minv_halted Hinv1) Hrun2).
    + split.
      * exact (lp_run_safeN_append_eq tn k1 k2 L Y fixture_prog_full
          Hrun1 Hsafe1 Hsafe2).
      * split; [exact HpcZ|].
        split; [rewrite HmemZ; exact Hmem1|].
        split; [exact HinvZ|].
        rewrite HmemZ. exact Hcell.
Qed.

Print Assumptions main_pc7_to_exitN.
