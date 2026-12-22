(** * Tape-size-parameterized body step

    [BodyMemN] is the memory after one body branch at tape size [tn],
    and [body_run_leftN]/[body_run_sameN]/[body_run_rightN] select the
    matching body move run from the table entry.  The head bound is
    [head + 1 < tn] and the tape-size bound [tape_lo + tn <= 2 ^ 32]. *)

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
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralBodyStep.

Definition BodyMemN
    (tn : nat) (L : LPState) (head j nh : nat) (halted : bool) : MemP :=
  if halted
  then mem_setN tn (body_mem0N tn L head j nh) 102 (nan_mkwordN 1%N 10)
  else body_mem0N tn L head j nh.

Lemma body_run_leftN :
  forall tn L state head sym e,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    find_entry state sym = Some e ->
    e_move e = (-1)%Z ->
    0 < head ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head (8 * state + sym) (head - 1) (e_halt e).
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn Hfind Hmove Hpos.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move0_halt1_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hpos Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move0_halt0_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hpos Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 25)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
Qed.

Lemma body_run_sameN :
  forall tn L state head sym e,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    find_entry state sym = Some e ->
    e_move e = 0%Z ->
    0 < head ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head (8 * state + sym) head (e_halt e).
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn Hfind Hmove Hpos.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move1_halt1_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 29)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move1_halt0_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
Qed.

Lemma body_run_rightN :
  forall tn L state head sym e,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    find_entry state sym = Some e ->
    e_move e = 1%Z ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head (8 * state + sym) (head + 1) (e_halt e).
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn Hfind Hmove.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move2_halt1_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 29)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move2_halt0_runN tn L state head sym H Hf H13 Hst Hsym
      Hload Hall Htn Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMemN. exact Hmem.
Qed.

Theorem body_run_genericN :
  forall tn L state head sym e,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    find_entry state sym = Some e ->
    0 < head -> head + 1 < tn ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X =
        BodyMemN tn L head (8 * state + sym)
          (BodyNewHead (e_move e) head) (e_halt e).
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn Hfind Hpos Hright.
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in; eassumption. }
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_leftN; eassumption.
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_sameN; eassumption.
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_rightN; eassumption.
Qed.

Print Assumptions body_run_genericN.
