(** * Tape-size-parameterized one-step body safety

    [lp_run_safeN] mirrors of the body safety certificates in
    [MinskyNaN16LiteralBodySafe].  The body setup, scan search and move
    safety towers all carry the tape-size bound [tape_lo + tn <= 2 ^ 32]
    so the action's store address stays below [2 ^ 32]. *)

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
  MinskyChartEncoding MinskyNaN16Universality MinskyNaN16LiteralScan
  MinskyNaN16LiteralLoopControl MinskyNaN16LiteralActionPrelude
  MinskyNaN16LiteralActionPreludeN MinskyNaN16LiteralStepPrelude
  MinskyNaN16LiteralStepPreludeN MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepSafeN
  MinskyNaN16LiteralActionSafeN MinskyNaN16LiteralScanSafeN
  MinskyNaN16LiteralBody MinskyNaN16LiteralBodyN
  MinskyNaN16LiteralTableLink MinskyNaN16LiteralTapeWindow
  MinskyNaN16LiteralTapeFrame MinskyNaN16LiteralBodyStep
  MinskyNaN16LiteralBodyStepN MinskyNaN16LiteralBodySafe.

Lemma SP11_safe1N :
  forall tn L state head, StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lp_run_safeN tn 1 (SP11N tn L) fixture_prog_full.
Proof.
  intros tn L state head H Hf. eapply lp_run_safe_one_stepN.
  - apply (SP11_haltedN tn L state head H).
  - rewrite (SP11_pcN tn L state head H Hf).
    rewrite (SP11_codeN tn L state head H 47 ltac:(lia)). reflexivity.
  - rewrite (SP11_pcN tn L state head H Hf). reflexivity.
  - apply LPInstrSideN_cmp; lia.
Qed.

Lemma SP11_scan_safeN :
  forall tn L state head sym r7 r9 fuel,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11N tn L)) 7 ->
    r9 = lget_regN (lp_reg (SP11N tn L)) 9 ->
    0 < fuel ->
    lp_run_safeN tn fuel (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9)
      fixture_prog_full ->
    lp_run_safeN tn (1 + (fuel - 1)) (SP11N tn L) fixture_prog_full.
Proof.
  intros tn L state head sym r7 r9 fuel H Hf Hsym Hr7 Hr9 Hpos Hscan.
  assert (Hone : lp_runN tn 1 (SP11N tn L) =
      lp_stepN tn (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9)).
  { rewrite (lp_run_one_step_eqN tn (SP11N tn L)
      (SP11_haltedN tn L state head H)).
    rewrite (SP11_step_eq_ScanGN tn L state head sym r7 r9 H Hf Hsym Hr7 Hr9).
    reflexivity. }
  eapply lp_run_safe_appendN with (a := 1) (b := fuel - 1).
  - apply (SP11_safe1N tn L state head H Hf).
  - rewrite Hone.
    replace fuel with (S (fuel - 1)) in Hscan by lia.
    apply (lp_run_safe_tailN tn (fuel - 1)
      (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9) fixture_prog_full
      (ScanG_halted (zero_k (SP11N tn L)) state sym 0 r7 r9)) in Hscan.
    exact Hscan.
Qed.

Lemma body_move0_halt0_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    0 < head ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 25)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hpos Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  assert (Htn32 : tn < 2 ^ 32) by (unfold tape_lo in Htn; lia).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 25)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 25).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move0_halt0_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 25).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 25)
      with (1 + (9 * (8 * state) + 12 * sym + 25 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 25) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Print Assumptions body_move0_halt0_safeN.

Lemma body_move0_halt1_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    0 < head ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hpos Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  assert (Htn32 : tn < 2 ^ 32) by (unfold tape_lo in Htn; lia).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move0_halt1_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move1_halt0_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move1_halt0_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move1_halt1_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 29)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 29)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 29).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move1_halt1_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 29).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 29)
      with (1 + (9 * (8 * state) + 12 * sym + 29 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 29) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move2_halt0_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  assert (Htn32 : tn < 2 ^ 32) by (unfold tape_lo in Htn; lia).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move2_halt0_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Htn32 Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move2_halt1_safeN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safeN tn (11 + (9 * (8 * state) + 12 * sym + 29)) L
      fixture_prog_full.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  assert (Htn32 : tn < 2 ^ 32) by (unfold tape_lo in Htn; lia).
  destruct (body_setupN tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInvN tn B (8 * state + sym))
    by (apply (ScanGInv_of_allN tn B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_runN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safeN tn (9 * (8 * state) + 12 * sym + 29)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_appendN with
      (a := 9 * (8 * state) + 12 * sym) (b := 29).
    - apply (ScanG_search_row_safeN tn B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move2_halt1_safeN tn B state sym (8 * state + sym)
        r7' r9' head Hinvj HBframe Htn32 Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11N tn L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11N tn L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11N tn L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11N tn L) 9); reflexivity).
  eapply lp_run_safe_appendN with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 29).
  - apply (step_prelude_safeN tn L state head H Hf Htn).
  - rewrite (proj1 (step_prelude_runN tn L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 29)
      with (1 + (9 * (8 * state) + 12 * sym + 29 - 1)) by lia.
    apply (SP11_scan_safeN tn L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 29) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Print Assumptions body_move0_halt0_safeN.
Print Assumptions body_move0_halt1_safeN.
Print Assumptions body_move1_halt0_safeN.
Print Assumptions body_move1_halt1_safeN.
Print Assumptions body_move2_halt0_safeN.
Print Assumptions body_move2_halt1_safeN.

Theorem body_run_safe_genericN :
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
    exists k, lp_run_safeN tn k L fixture_prog_full.
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn Hfind Hpos Hright.
  assert (Hin : In e minsky_entries)
    by (eapply fixture_entry_in; eassumption).
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move0_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn Hpos).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 25)).
      apply (body_move0_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn Hpos).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 29)).
      apply (body_move1_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move1_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 29)).
      apply (body_move2_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move2_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
Qed.

Print Assumptions body_run_safe_genericN.

Theorem body_run_generic_fullN :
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
    exists X,
      lp_runN tn (body_fuel state sym e) L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head (8 * state + sym)
        (BodyNewHead (e_move e) head) (e_halt e) /\
      lp_run_safeN tn (body_fuel state sym e) L fixture_prog_full.
Proof.
  intros tn L state head sym e H Hf H13 Hst Hsym Hload Hall Htn
    Hfind Hpos Hright.
  assert (Hin : In e minsky_entries)
    by (eapply fixture_entry_in; eassumption).
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 =
      Z.to_nat (e_move e + 1))
    by (apply (fixture_row_field3 state sym e Hst Hsym Hfind)).
  assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 =
      (if e_halt e then 1 else 0))
    by (apply (fixture_row_field5 state sym e Hst Hsym Hfind)).
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move0_halt1_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn Hpos
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move0_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn Hpos
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
    + destruct (body_move0_halt0_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn Hpos
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move0_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn Hpos
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move1_halt1_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move1_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
    + destruct (body_move1_halt0_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move1_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move2_halt1_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move2_halt1_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
    + destruct (body_move2_halt0_runN tn L state head sym H Hf H13 Hst Hsym
        Hload Hall Htn
        ltac:(rewrite Hcode, Hm; reflexivity)
        ltac:(rewrite Hhalt; lia)) as [X [Hrun [Hpost Hmem]]].
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * unfold BodyMemN. rewrite Hm. exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move2_halt0_safeN tn L state head sym H Hf H13 Hst Hsym
          Hload Hall Htn
          ltac:(rewrite Hcode, Hm; reflexivity)
          ltac:(rewrite Hhalt; lia)).
Qed.

Print Assumptions body_run_generic_fullN.
