(** * Tape-size-parameterized loop step against the zipper machine

    [body_iter_runN] advanced against [address_step_with find_entry].
    Composing with the certified zipper/address bisimulation gives the
    N analogue of [body_iter_run_zip]. *)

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
  MinskyNaN16LiteralExecN MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralLoopControlN
  MinskyNaN16LiteralLoopFrameN MinskyNaN16LiteralLoopFrame
  MinskyNaN16LiteralLoopStep.

Theorem body_iter_run_zipN :
  forall tn L c K n head e zip,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    config_bisim zip c ->
    find_entry (c_state zip) (read (c_tape zip)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) head ->
    BodyNewHead (e_move e) head + 1 < tn ->
    exists k X,
      lp_runN tn k L = X /\
      LoopFrameN tn X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head) /\
      config_bisim (step zip) (address_step_with find_entry c).
Proof.
  intros tn L c K n head e zip Hnpos Hnlt Hfr Hbisim Hfind Hhalt
    Hnhpos Hnhsucc.
  destruct Hbisim as [Hstate [Hhaltc Htape]].
  assert (Hread : read (c_tape zip) = a_tape c (a_head c)).
  { apply (tape_bisim_read (c_tape zip) (a_head c) (a_tape c) Htape). }
  assert (HfindA :
      find_entry (a_state c) (a_tape c (a_head c)) = Some e).
  { rewrite <- Hstate, <- Hread. exact Hfind. }
  destruct (body_iter_runN tn L c K n head e Hnpos Hnlt Hfr HfindA Hhalt
    Hnhpos Hnhsucc) as [k [X [Hrun Hfr']]].
  exists k, X. split; [exact Hrun|split; [exact Hfr'|]].
  apply (zipper_address_step_bisim zip c).
  split; [exact Hstate|split; [exact Hhaltc|exact Htape]].
Qed.

Theorem body_iter_run_zip_indexedN :
  forall tn L c K n head e zip,
    0 < n -> S n < 2 ^ 32 ->
    LoopFrameN tn L c K (S n) head ->
    config_bisim zip c ->
    find_entry (c_state zip) (read (c_tape zip)) = Some e ->
    e_halt e = false ->
    0 < BodyNewHead (e_move e) head ->
    BodyNewHead (e_move e) head + 1 < tn ->
    exists k X,
      lp_runN tn k L = X /\
      LoopFrameN tn X (address_step_with find_entry c) K n
        (BodyNewHead (e_move e) head) /\
      config_bisim (step zip) (address_step_indexed c).
Proof.
  intros tn L c K n head e zip Hnpos Hnlt Hfr Hbisim Hfind Hhalt
    Hnhpos Hnhsucc.
  destruct (body_iter_run_zipN tn L c K n head e zip
    Hnpos Hnlt Hfr Hbisim Hfind Hhalt Hnhpos Hnhsucc)
    as [k [X [Hrun [Hfr' Hbisim']]]].
  exists k, X. split; [exact Hrun|split; [exact Hfr'|]].
  unfold address_step_indexed. exact Hbisim'.
Qed.

Print Assumptions body_iter_run_zipN.
Print Assumptions body_iter_run_zip_indexedN.
