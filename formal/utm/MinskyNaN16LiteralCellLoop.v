(** * Composition of the 73-cell self-test loop

    This module isolates the arithmetic induction of the pc18 loop.
    The caller supplies the two concrete one-iteration certificates:
    a normal iteration (k < 72) and the final iteration (k = 72). *)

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
  MinskyNaN16LiteralReturn MinskyNaN16LiteralSelfTest
  MinskyNaN16LiteralCellCheck.

Record CellInv (Y : LPState) (k : nat) (L : LPState) : Prop := {
  ci_pc : lp_pc L = 18;
  ci_halted : lp_halted L = false;
  ci_mem : lp_mem L = lp_mem Y;
  ci_r3 : lget_regN (lp_reg L) 3 = N.of_nat (4224 + k);
  ci_r4 : lget_regN (lp_reg L) 4 = N.of_nat (1576 + k);
  ci_r5 : lget_regN (lp_reg L) 5 = N.of_nat (73 - k);
  ci_r0 : lget_regN (lp_reg L) 0 = 0%N;
  ci_r13 : lget_regN (lp_reg L) 13 = 1%N;
  ci_r15 : lget_regN (lp_reg L) 15 = N.of_nat 7;
  ci_code : CodeOKm (lp_mem L);
  ci_len : List.length (lp_reg L) = 16
}.

Arguments ci_pc {Y k L} _.
Arguments ci_halted {Y k L} _.
Arguments ci_mem {Y k L} _.
Arguments ci_r3 {Y k L} _.
Arguments ci_r4 {Y k L} _.
Arguments ci_r5 {Y k L} _.
Arguments ci_r0 {Y k L} _.
Arguments ci_r13 {Y k L} _.
Arguments ci_r15 {Y k L} _.
Arguments ci_code {Y k L} _.
Arguments ci_len {Y k L} _.

Definition cell_eq (Y : LPState) (k : nat) : Prop :=
  word_payload (mem_get (lp_mem Y) (4224 + k)) =
  word_payload (mem_get (lp_mem Y) (1576 + k)).

Lemma cell_loop_aux :
  forall Y,
    (forall k, k < 73 -> cell_eq Y k) ->
    (forall k L, k < 72 -> CellInv Y k L -> cell_eq Y k ->
      exists L', lp_run 8 L = L' /\ CellInv Y (k + 1) L') ->
    (forall L, CellInv Y 72 L -> cell_eq Y 72 ->
      exists L', lp_run 8 L = L' /\
        lp_pc L' = 26 /\ lp_halted L' = false /\
        lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
        List.length (lp_reg L') = 16) ->
    forall n k L,
      k + n = 72 ->
      CellInv Y k L ->
      exists L',
        lp_run (8 * (n + 1)) L = L' /\
        lp_pc L' = 26 /\ lp_halted L' = false /\
        lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
        List.length (lp_reg L') = 16.
Proof.
  intros Y Hcell Hstep Hlast n.
  induction n as [|n IH]; intros k L Hkn Hinv.
  - assert (Hk : k = 72) by lia. subst k.
    apply (Hlast L Hinv (Hcell 72 ltac:(lia))).
  - assert (Hk : k < 72) by lia.
    destruct (Hstep k L Hk Hinv (Hcell k ltac:(lia)))
      as [L1 [Hrun1 Hinv1]].
    assert (Hkn1 : k + 1 + n = 72) by lia.
    destruct (IH (k + 1) L1 Hkn1 Hinv1)
      as [L2 [Hrun2 [Hpc [Hhalt [Hmem [Hcode Hlen]]]]]].
    exists L2. split.
    + rewrite (lp_run_add 8 (8 * (n + 1)) L).
      2: { rewrite Hrun1. exact (ci_halted Hinv1). }
      rewrite Hrun1. rewrite Hrun2.
      replace (8 + 8 * (n + 1)) with (8 * (S n + 1)) by lia.
      reflexivity.
    + split; [exact Hpc|].
      split; [exact Hhalt|].
      split; [exact Hmem|].
      split; [exact Hcode|exact Hlen].
Qed.

Theorem cell_loop :
  forall Y,
    (forall k, k < 73 -> cell_eq Y k) ->
    (forall k L, k < 72 -> CellInv Y k L -> cell_eq Y k ->
      exists L', lp_run 8 L = L' /\ CellInv Y (k + 1) L') ->
    (forall L, CellInv Y 72 L -> cell_eq Y 72 ->
      exists L', lp_run 8 L = L' /\
        lp_pc L' = 26 /\ lp_halted L' = false /\
        lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
        List.length (lp_reg L') = 16) ->
    forall L,
      CellInv Y 0 L ->
      exists L',
        lp_run (8 * 73) L = L' /\
        lp_pc L' = 26 /\ lp_halted L' = false /\
        lp_mem L' = lp_mem Y /\ CodeOKm (lp_mem L') /\
        List.length (lp_reg L') = 16.
Proof.
  intros Y Hcell Hstep Hlast L Hinv.
  destruct (cell_loop_aux Y Hcell Hstep Hlast 72 0 L ltac:(lia) Hinv)
    as [L' [Hrun [Hpc [Hhalt [Hmem [Hcode Hlen]]]]]].
  exists L'. split; [|split; [exact Hpc|]].
  - replace (8 * 73) with (8 * (72 + 1)) by lia. exact Hrun.
  - split; [exact Hhalt|].
    split; [exact Hmem|].
    split; [exact Hcode|exact Hlen].
Qed.

Print Assumptions cell_loop.
