(** * One complete literal body-step safety certificate

    This module isolates the new safety composition from the large
    [MinskyNaN16LiteralBody] normalization proofs, so the debug lane can
    check it against the cached [Body.vo]. *)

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
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralBody MinskyNaN16LiteralTableLink
  MinskyNaN16LiteralTapeWindow MinskyNaN16LiteralBodyStep.

(** ** One complete body-step safety certificate

    [lp_run_safe_tail] strips the first step from a safety certificate.
    [SP11_scan_safe] then turns a scan certificate starting at row 0 into
    a certificate starting at the body prelude, and the branch lemmas
    below assemble the eleven-step prelude with the scan/action block. *)

Lemma lp_run_safe_tail :
  forall fuel L prog,
    lp_halted L = false ->
    lp_run_safe (S fuel) L prog ->
    lp_run_safe fuel (lp_step L) prog.
Proof.
  intros fuel L prog Hh H.
  cbn [lp_run_safe] in H. rewrite Hh in H.
  destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|] eqn:Ed.
  - cbn in H. destruct H as (_ & _ & Htail).
    unfold lp_step. rewrite Ed. exact Htail.
  - cbn in H. contradiction.
Qed.

Lemma SP11_safe1 :
  forall L state head, StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lp_run_safe 1 (SP11 L) fixture_prog_full.
Proof.
  intros L state head H Hf. eapply lp_run_safe_one_step.
  - apply (SP11_halted L state head H).
  - rewrite (SP11_pc L state head H Hf).
    rewrite (SP11_code L state head H 47 ltac:(lia)). reflexivity.
  - rewrite (SP11_pc L state head H Hf). reflexivity.
  - apply LPInstrSide_cmp; lia.
Qed.

Lemma SP11_scan_safe :
  forall L state head sym r7 r9 fuel,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11 L)) 7 ->
    r9 = lget_regN (lp_reg (SP11 L)) 9 ->
    0 < fuel ->
    lp_run_safe fuel (ScanG (zero_k (SP11 L)) state sym 0 r7 r9)
      fixture_prog_full ->
    lp_run_safe (1 + (fuel - 1)) (SP11 L) fixture_prog_full.
Proof.
  intros L state head sym r7 r9 fuel H Hf Hsym Hr7 Hr9 Hpos Hscan.
  assert (Hone : lp_run 1 (SP11 L) =
      lp_step (ScanG (zero_k (SP11 L)) state sym 0 r7 r9)).
  { rewrite (lp_run_one_step_eq (SP11 L) (SP11_halted L state head H)).
    rewrite (SP11_step_eq_ScanG L state head sym r7 r9 H Hf Hsym Hr7 Hr9).
    reflexivity. }
  eapply lp_run_safe_append with (a := 1) (b := fuel - 1).
  - apply (SP11_safe1 L state head H Hf).
  - rewrite Hone.
    replace fuel with (S (fuel - 1)) in Hscan by lia.
    apply (lp_run_safe_tail (fuel - 1)
      (ScanG (zero_k (SP11 L)) state sym 0 r7 r9) fixture_prog_full
      (ScanG_halted (zero_k (SP11 L)) state sym 0 r7 r9)) in Hscan.
    exact Hscan.
Qed.

Lemma body_move0_halt0_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    0 < head ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 25)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hpos Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 25)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 25).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move0_halt0_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hpos Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 25).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 25)
      with (1 + (9 * (8 * state) + 12 * sym + 25 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 25) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Print Assumptions body_move0_halt0_safe.

Lemma body_move0_halt1_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    0 < head ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hpos Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move0_halt1_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hpos Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move1_halt0_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move1_halt0_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move1_halt1_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 29)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 29)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 29).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move1_halt1_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 29).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 29)
      with (1 + (9 * (8 * state) + 12 * sym + 29 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 29) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move2_halt0_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 27)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 27)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 27).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move2_halt0_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 27).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 27)
      with (1 + (9 * (8 * state) + 12 * sym + 27 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 27) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Lemma body_move2_halt1_safe :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    lp_run_safe (11 + (9 * (8 * state) + 12 * sym + 29)) L
      fixture_prog_full.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg B) 7).
  set (r9 := lget_regN (lp_reg B) 9).
  destruct (body_setup L state head sym H Hf H13 Hst Hsym Hload Hall)
    as [HBinv [HBframe HBHall]].
  assert (Hj : 8 * state + sym < 184) by lia.
  assert (Hinvj : ScanGInv B (8 * state + sym))
    by (apply (ScanGInv_of_all B 0 (8 * state + sym));
        [exact HBinv|exact HBHall|exact Hj]).
  assert (Hmatchj : (8 * state + sym) / 8 = state)
    by (apply (div8_add state sym); exact Hsym).
  assert (Hsymj : (8 * state + sym) mod 8 = sym)
    by (apply (mod8_add state sym); exact Hsym).
  destruct (ScanG_search_row_run B state sym r7 r9 Hst Hsym Hj HBinv HBHall)
    as [r7' [r9' Hrow]].
  assert (Hscan : lp_run_safe (9 * (8 * state) + 12 * sym + 29)
      (ScanG B state sym 0 r7 r9) fixture_prog_full).
  { eapply lp_run_safe_append with
      (a := 9 * (8 * state) + 12 * sym) (b := 29).
    - apply (ScanG_search_row_safe B state sym r7 r9 Hst Hsym Hj HBinv HBHall).
    - rewrite Hrow.
      apply (ScanG_move2_halt1_safe B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  assert (Hr7 : r7 = lget_regN (lp_reg (SP11 L)) 7)
    by (unfold r7, B; rewrite (zero_k_regN (SP11 L) 7); reflexivity).
  assert (Hr9 : r9 = lget_regN (lp_reg (SP11 L)) 9)
    by (unfold r9, B; rewrite (zero_k_regN (SP11 L) 9); reflexivity).
  eapply lp_run_safe_append with
    (a := 11) (b := 9 * (8 * state) + 12 * sym + 29).
  - apply (step_prelude_safe L state head H Hf).
  - rewrite (proj1 (step_prelude_run L state head H Hf)).
    replace (9 * (8 * state) + 12 * sym + 29)
      with (1 + (9 * (8 * state) + 12 * sym + 29 - 1)) by lia.
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 29) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Print Assumptions body_move0_halt0_safe.
Print Assumptions body_move0_halt1_safe.
Print Assumptions body_move1_halt0_safe.
Print Assumptions body_move1_halt1_safe.
Print Assumptions body_move2_halt0_safe.
Print Assumptions body_move2_halt1_safe.


(** ** Generic one-step body safety

    The table entry selects one of the six direction/halt branches.  The
    field projections [fixture_row_field3] and [fixture_row_field5] turn
    the entry into the corresponding row fields consumed by the branch
    certificates. *)

Theorem body_run_safe_generic :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    0 < head -> head + 1 < 256 ->
    exists k, lp_run_safe k L fixture_prog_full.
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hpos Hright.
  assert (Hin : In e minsky_entries)
    by (eapply fixture_entry_in; eassumption).
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move0_halt1_safe L state head sym H Hf H13 Hst Hsym Hload Hall Hpos).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 25)).
      apply (body_move0_halt0_safe L state head sym H Hf H13 Hst Hsym Hload Hall Hpos).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 29)).
      apply (body_move1_halt1_safe L state head sym H Hf H13 Hst Hsym Hload Hall).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move1_halt0_safe L state head sym H Hf H13 Hst Hsym Hload Hall).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
  - destruct (e_halt e) eqn:Ehalt.
    + exists (11 + (9 * (8 * state) + 12 * sym + 29)).
      apply (body_move2_halt1_safe L state head sym H Hf H13 Hst Hsym Hload Hall).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
    + exists (11 + (9 * (8 * state) + 12 * sym + 27)).
      apply (body_move2_halt0_safe L state head sym H Hf H13 Hst Hsym Hload Hall).
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        lia.
Qed.

Print Assumptions body_run_safe_generic.

(** ** Deterministic body fuel

    The six branch fuels are packaged as one function of the selected
    table entry, so run and safety can be composed without an existential
    fuel mismatch. *)

Definition body_fuel (state sym : nat) (e : Entry) : nat :=
  11 + (9 * (8 * state) + 12 * sym +
    match e_move e with
    | (-1)%Z => if e_halt e then 27 else 25
    | 0%Z => if e_halt e then 29 else 27
    | _ => if e_halt e then 29 else 27
    end).

Theorem body_run_generic_full :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    0 < head -> head + 1 < 256 ->
    exists X,
      lp_run (body_fuel state sym e) L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head (8 * state + sym)
        (BodyNewHead (e_move e) head) (e_halt e) /\
      lp_run_safe (body_fuel state sym e) L fixture_prog_full.
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hpos Hright.
  assert (Hin : In e minsky_entries)
    by (eapply fixture_entry_in; eassumption).
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move0_halt1_run L state head sym H Hf H13 Hst Hsym
        Hload Hall Hpos) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move0_halt1_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall Hpos).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
    + destruct (body_move0_halt0_run L state head sym H Hf H13 Hst Hsym
        Hload Hall Hpos) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move0_halt0_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall Hpos).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move1_halt1_run L state head sym H Hf H13 Hst Hsym
        Hload Hall) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move1_halt1_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
    + destruct (body_move1_halt0_run L state head sym H Hf H13 Hst Hsym
        Hload Hall) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move1_halt0_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
  - destruct (e_halt e) eqn:Ehalt.
    + destruct (body_move2_halt1_run L state head sym H Hf H13 Hst Hsym
        Hload Hall) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move2_halt1_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
    + destruct (body_move2_halt0_run L state head sym H Hf H13 Hst Hsym
        Hload Hall) as [X [Hrun [Hpost Hmem]]].
      * rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
        reflexivity.
      * rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
        reflexivity.
      exists X. split; [|split; [|split]].
      * unfold body_fuel. rewrite Hm, Ehalt. exact Hrun.
      * exact Hpost.
      * exact Hmem.
      * unfold body_fuel. rewrite Hm, Ehalt.
        apply (body_move2_halt0_safe L state head sym H Hf H13 Hst Hsym
          Hload Hall).
        -- rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hm.
           reflexivity.
        -- rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
           reflexivity.
Qed.

Print Assumptions body_run_generic_full.
