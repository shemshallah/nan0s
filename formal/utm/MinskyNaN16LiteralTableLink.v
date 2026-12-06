(** * Literal table rows and the abstract 23x8 transition table

    The literal scan reads row [8 * state + symbol] of [fixture_table].
    This module identifies that row with the abstract [find_entry]
    result and exposes its six encoded fields. *)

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
  MinskyNaN16LiteralScanGeneric MinskyNaN16LiteralBody.

Definition minsky_rows_move_hi : bool :=
  forallb (fun e => Z.leb (e_move e) 1%Z) minsky_entries.

Lemma minsky_rows_move_hi_checked : minsky_rows_move_hi = true.
Proof. vm_compute. reflexivity. Qed.

Lemma minsky_rows_move_le_one :
  forall e, In e minsky_entries -> (e_move e <= 1)%Z.
Proof.
  intros e Hin.
  pose proof (MinskyTable.forallb_forall _ _ _
    minsky_rows_move_hi_checked e Hin) as H.
  now apply Z.leb_le in H.
Qed.

Lemma minsky_entry_move_cases :
  forall e, In e minsky_entries ->
    e_move e = (-1)%Z \/ e_move e = 0%Z \/ e_move e = 1%Z.
Proof.
  intros e Hin.
  pose proof (minsky_rows_move_safe e Hin) as Hlo.
  pose proof (minsky_rows_move_le_one e Hin) as Hhi.
  lia.
Qed.

Lemma minsky_entry_move_code_cases :
  forall e, In e minsky_entries ->
    Z.to_nat (e_move e + 1) = 0 \/
    Z.to_nat (e_move e + 1) = 1 \/
    Z.to_nat (e_move e + 1) = 2.
Proof.
  intros e Hin.
  destruct (minsky_entry_move_cases e Hin) as [-> | [-> | ->]]; vm_compute; auto.
Qed.

Lemma minsky_entry_move_of_code0 :
  forall e, In e minsky_entries ->
    Z.to_nat (e_move e + 1) = 0 -> e_move e = (-1)%Z.
Proof.
  intros e Hin Hcode.
  assert (Hnonneg : (0 <= e_move e + 1)%Z)
    by (pose proof (minsky_rows_move_safe e Hin); lia).
  apply (f_equal Z.of_nat) in Hcode.
  rewrite Z2Nat.id in Hcode by exact Hnonneg.
  cbn in Hcode. lia.
Qed.

Lemma minsky_entry_move_of_code1 :
  forall e, In e minsky_entries ->
    Z.to_nat (e_move e + 1) = 1 -> e_move e = 0%Z.
Proof.
  intros e Hin Hcode.
  assert (Hnonneg : (0 <= e_move e + 1)%Z)
    by (pose proof (minsky_rows_move_safe e Hin); lia).
  apply (f_equal Z.of_nat) in Hcode.
  rewrite Z2Nat.id in Hcode by exact Hnonneg.
  cbn in Hcode. lia.
Qed.

Lemma minsky_entry_move_of_code2 :
  forall e, In e minsky_entries ->
    Z.to_nat (e_move e + 1) = 2 -> e_move e = 1%Z.
Proof.
  intros e Hin Hcode.
  assert (Hnonneg : (0 <= e_move e + 1)%Z)
    by (pose proof (minsky_rows_move_safe e Hin); lia).
  apply (f_equal Z.of_nat) in Hcode.
  rewrite Z2Nat.id in Hcode by exact Hnonneg.
  cbn in Hcode. lia.
Qed.

Lemma nth_error_map_entry :
  forall (f : Entry -> list nat) l n,
    nth_error (map f l) n =
    match nth_error l n with Some x => Some (f x) | None => None end.
Proof.
  intros f l. induction l as [|a l IH]; intros [|n]; cbn; auto.
Qed.

Lemma fixture_row_entry :
  forall state sym, state < 23 -> sym < 8 ->
    exists e,
      find_entry state sym = Some e /\
      nth (8 * state + sym) fixture_table [] = encode_nan16_words e.
Proof.
  intros state sym Hst Hsym.
  destruct (minsky_table_complete state sym Hst Hsym) as [e He].
  exists e. split; [exact He|].
  assert (Hnth : nth_error minsky_entries (state * 8 + sym) = Some e).
  { unfold find_entry in He.
    assert (Hb1 : (state <? 23) = true) by (apply Nat.ltb_lt; exact Hst).
    assert (Hb2 : (sym <? 8) = true) by (apply Nat.ltb_lt; exact Hsym).
    rewrite Hb1, Hb2 in He. cbn in He. exact He. }
  rewrite fixture_table_is_word_image.
  replace (8 * state + sym) with (state * 8 + sym) by lia.
  rewrite (nth_eq_of_nth_error (list nat)
    (map encode_nan16_words minsky_entries) (state * 8 + sym) []
    (encode_nan16_words e)).
  - reflexivity.
  - rewrite nth_error_map_entry, Hnth. reflexivity.
Qed.

Lemma row_field0 : forall e, nth 0 (encode_nan16_words e) 0 = e_from e.
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma row_field1 : forall e, nth 1 (encode_nan16_words e) 0 = e_read e.
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma row_field2 : forall e, nth 2 (encode_nan16_words e) 0 = e_write e.
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma row_field3 :
  forall e, nth 3 (encode_nan16_words e) 0 = Z.to_nat (e_move e + 1).
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma row_field4 : forall e, nth 4 (encode_nan16_words e) 0 = e_to e.
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma row_field5 :
  forall e, nth 5 (encode_nan16_words e) 0 =
    if e_halt e then 1 else 0.
Proof. intros. unfold encode_nan16_words, encode_chart_row. cbn. reflexivity. Qed.

Lemma fixture_row_fields :
  forall state sym, state < 23 -> sym < 8 ->
    exists e,
      find_entry state sym = Some e /\
      nth 0 (nth (8 * state + sym) fixture_table []) 0 = e_from e /\
      nth 1 (nth (8 * state + sym) fixture_table []) 0 = e_read e /\
      nth 2 (nth (8 * state + sym) fixture_table []) 0 = e_write e /\
      nth 3 (nth (8 * state + sym) fixture_table []) 0 =
        Z.to_nat (e_move e + 1) /\
      nth 4 (nth (8 * state + sym) fixture_table []) 0 = e_to e /\
      nth 5 (nth (8 * state + sym) fixture_table []) 0 =
        (if e_halt e then 1 else 0).
Proof.
  intros state sym Hst Hsym.
  destruct (fixture_row_entry state sym Hst Hsym) as [e [Hfind Hrow]].
  exists e. repeat split; try assumption.
  - rewrite Hrow. apply row_field0.
  - rewrite Hrow. apply row_field1.
  - rewrite Hrow. apply row_field2.
  - rewrite Hrow. apply row_field3.
  - rewrite Hrow. apply row_field4.
  - rewrite Hrow. apply row_field5.
Qed.
