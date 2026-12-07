(** * One literal body branch as a semantic update

    This module packages the six concrete body-run lemmas behind a single
    generic statement over the current table entry.  The result is the
    exact memory after one simulated Minsky step:

      [body_mem0] writes the tape cell, the new head and the next state;
      a halting entry additionally writes 1 to the halt cell 102.

    The [BodyMem] wrapper keeps the two cases together.  All claims are
    about the literal memory, so the remaining loop lift can read the new
    state, head, halt flag and tape window without unfolding the scan or
    the action macros again. *)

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
  MinskyNaN16LiteralTapeFrame.

(** ** The selected row and its fields *)

Lemma fixture_row_encode_of_find :
  forall state sym e,
    state < 23 -> sym < 8 ->
    find_entry state sym = Some e ->
    nth (8 * state + sym) fixture_table [] = encode_nan16_words e.
Proof.
  intros state sym e Hst Hsym Hfind.
  destruct (fixture_row_entry state sym Hst Hsym) as [e' [Hfind' Hrow]].
  assert (Heq : e = e').
  { rewrite Hfind in Hfind'. injection Hfind' as Heq. exact Heq. }
  rewrite <- Heq in Hrow. exact Hrow.
Qed.

Lemma fixture_row_field2 :
  forall state sym e,
    state < 23 -> sym < 8 -> find_entry state sym = Some e ->
    nth 2 (nth (8 * state + sym) fixture_table []) 0 = e_write e.
Proof.
  intros.
  rewrite (fixture_row_encode_of_find state sym e H H0 H1).
  apply row_field2.
Qed.

Lemma fixture_row_field3 :
  forall state sym e,
    state < 23 -> sym < 8 -> find_entry state sym = Some e ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 =
      Z.to_nat (e_move e + 1).
Proof.
  intros.
  rewrite (fixture_row_encode_of_find state sym e H H0 H1).
  apply row_field3.
Qed.

Lemma fixture_row_field4 :
  forall state sym e,
    state < 23 -> sym < 8 -> find_entry state sym = Some e ->
    nth 4 (nth (8 * state + sym) fixture_table []) 0 = e_to e.
Proof.
  intros.
  rewrite (fixture_row_encode_of_find state sym e H H0 H1).
  apply row_field4.
Qed.

Lemma fixture_row_field5 :
  forall state sym e,
    state < 23 -> sym < 8 -> find_entry state sym = Some e ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 =
      (if e_halt e then 1 else 0).
Proof.
  intros.
  rewrite (fixture_row_encode_of_find state sym e H H0 H1).
  apply row_field5.
Qed.

(** ** The memory after one body branch *)

Definition BodyMem
    (L : LPState) (head j nh : nat) (halted : bool) : MemP :=
  if halted
  then mem_set (body_mem0 L head j nh) 102 (nan_mkwordN 1%N 10)
  else body_mem0 L head j nh.

Lemma MemP_wf_body_mem0 :
  forall L head j nh,
    MemP_wf (lp_mem L) -> MemP_wf (body_mem0 L head j nh).
Proof.
  intros L head j nh Hwf. unfold body_mem0.
  apply MemP_wf_mem_set. apply MemP_wf_mem_set.
  apply MemP_wf_mem_set. exact Hwf.
Qed.

(** The head move is encoded as a [Z]; the table only uses -1/0/+1. *)

Definition BodyNewHead (m : Z) (head : nat) : nat :=
  match m with
  | (-1)%Z => head - 1
  | 0%Z => head
  | _ => head + 1
  end.

(** ** The three direction branches *)

Lemma body_run_left :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    e_move e = (-1)%Z ->
    0 < head ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head (8 * state + sym) (head - 1) (e_halt e).
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hmove Hpos.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 0).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move0_halt1_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hpos Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move0_halt0_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hpos Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 25)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
Qed.

Lemma body_run_same :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    e_move e = 0%Z ->
    0 < head ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head (8 * state + sym) head (e_halt e).
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hmove Hpos.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move1_halt1_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 29)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move1_halt0_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
Qed.

Lemma body_run_right :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    e_move e = 1%Z ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head (8 * state + sym) (head + 1) (e_halt e).
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hmove.
  assert (Hcode : nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2).
  { rewrite (fixture_row_field3 state sym e Hst Hsym Hfind), Hmove.
    reflexivity. }
  destruct (e_halt e) eqn:Ehalt.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      discriminate. }
    destruct (body_move2_halt1_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 29)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
  - assert (Hhalt : nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0).
    { rewrite (fixture_row_field5 state sym e Hst Hsym Hfind), Ehalt.
      reflexivity. }
    destruct (body_move2_halt0_run L state head sym H Hf H13 Hst Hsym
      Hload Hall Hcode Hhalt) as [X [Hrun [Hpost Hmem]]].
    exists (11 + (9 * (8 * state) + 12 * sym + 27)), X.
    split; [exact Hrun|split; [exact Hpost|]].
    unfold BodyMem. exact Hmem.
Qed.

(** ** One generic body statement *)

Theorem body_run_generic :
  forall L state head sym e,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    find_entry state sym = Some e ->
    0 < head -> head + 1 < 256 ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X =
        BodyMem L head (8 * state + sym)
          (BodyNewHead (e_move e) head) (e_halt e).
Proof.
  intros L state head sym e H Hf H13 Hst Hsym Hload Hall Hfind Hpos Hright.
  assert (Hin : In e minsky_entries).
  { eapply fixture_entry_in; eassumption. }
  destruct (minsky_entry_move_cases e Hin) as [Hm | [Hm | Hm]].
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_left; eassumption.
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_same; eassumption.
  - rewrite Hm. cbn [BodyNewHead].
    eapply body_run_right; eassumption.
Qed.

(** ** Reading the result *)

Lemma MemP_wf_BodyMem :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> MemP_wf (BodyMem L head j nh halted).
Proof.
  intros L head j nh halted Hwf. unfold BodyMem. destruct halted.
  - apply MemP_wf_mem_set. apply MemP_wf_body_mem0. exact Hwf.
  - apply MemP_wf_body_mem0. exact Hwf.
Qed.

Lemma BodyMem_payload_other :
  forall L head j nh halted x,
    MemP_wf (lp_mem L) -> head < 256 -> x < 4366 ->
    x <> 100 -> x <> 101 -> x <> 102 -> x <> tape_lo + head ->
    word_payload (mem_get (BodyMem L head j nh halted) x) =
    word_payload (mem_get (lp_mem L) x).
Proof.
  intros L head j nh halted x Hwf Hhead Hx H100 H101 H102 Htape.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) x).
    + apply (body_mem0_payload_other L head j nh x Hwf Hhead Hx H100 H101 Htape).
    + apply MemP_wf_body_mem0. exact Hwf.
    + exact Hx.
    + exact H102.
  - apply (body_mem0_payload_other L head j nh x Hwf Hhead Hx H100 H101 Htape).
Qed.

Lemma BodyMem_read_other :
  forall L head j nh halted x,
    MemP_wf (lp_mem L) -> head < 256 -> x < 4366 ->
    x <> 100 -> x <> 101 -> x <> 102 -> x <> tape_lo + head ->
    mem_get (BodyMem L head j nh halted) x = mem_get (lp_mem L) x.
Proof.
  intros L head j nh halted x Hwf Hhead Hx H100 H101 H102 Htape.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) x).
    + apply (body_mem0_read_other L head j nh x Hwf Hhead Hx H100 H101 Htape).
    + apply MemP_wf_body_mem0. exact Hwf.
    + exact Hx.
    + exact H102.
  - apply (body_mem0_read_other L head j nh x Hwf Hhead Hx H100 H101 Htape).
Qed.

Lemma BodyMem_pad :
  forall L head j nh halted i,
    MemP_wf (lp_mem L) -> head < 256 -> i < 73 ->
    mem_get (BodyMem L head j nh halted) (1576 + i) =
    mem_get (lp_mem L) (1576 + i).
Proof.
  intros L head j nh halted i Hwf Hhead Hi.
  apply (BodyMem_read_other L head j nh halted (1576 + i) Hwf Hhead).
  - lia.
  - lia.
  - lia.
  - lia.
  - unfold tape_lo. lia.
Qed.

Lemma BodyMem_payload103 :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> head < 256 ->
    word_payload (mem_get (BodyMem L head j nh halted) 103) =
    word_payload (mem_get (lp_mem L) 103).
Proof.
  intros L head j nh halted Hwf Hhead.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) 103).
    + rewrite (body_mem0_payload_other L head j nh 103 Hwf Hhead).
      * reflexivity.
      * lia.
      * lia.
      * lia.
      * unfold tape_lo. lia.
    + apply MemP_wf_body_mem0. exact Hwf.
    + lia.
    + lia.
  - rewrite (body_mem0_payload_other L head j nh 103 Hwf Hhead).
    + reflexivity.
    + lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.

Lemma BodyMem_table :
  forall L head j nh halted i,
    MemP_wf (lp_mem L) -> head < 256 -> i < 184 ->
    TableRowInv (lp_mem L) i ->
    TableRowInv (BodyMem L head j nh halted) i.
Proof.
  intros L head j nh halted i Hwf Hhead Hi Htable.
  assert (Ht0 : TableRowInv (body_mem0 L head j nh) i).
  { unfold body_mem0.
    apply TableRowInv_mem_set_low with (a := 100)
      (v := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - apply MemP_wf_mem_set. apply MemP_wf_mem_set. exact Hwf.
    - apply TableRowInv_mem_set_low with (a := 101)
        (v := nan_mkwordN (N.of_nat nh) 10).
      + unfold fixture_table_base. lia.
      + exact Hi.
      + apply MemP_wf_mem_set. exact Hwf.
      + apply (TableRowInv_mem_set_tape (lp_mem L) i head
          (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10)).
        * exact Hwf.
        * exact Hi.
        * exact Hhead.
        * exact Htable. }
  unfold BodyMem. destruct halted.
  - apply TableRowInv_mem_set_low with (a := 102)
      (v := nan_mkwordN 1%N 10).
    + unfold fixture_table_base. lia.
    + exact Hi.
    + apply MemP_wf_body_mem0. exact Hwf.
    + exact Ht0.
  - exact Ht0.
Qed.

Lemma BodyMem_payload99 :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> head < 256 ->
    word_payload (mem_get (BodyMem L head j nh halted) 99) =
    word_payload (mem_get (lp_mem L) 99).
Proof.
  intros L head j nh halted Hwf Hhead.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) 99).
    + rewrite (body_mem0_payload_other L head j nh 99 Hwf Hhead).
      * reflexivity.
      * lia.
      * lia.
      * lia.
      * unfold tape_lo. lia.
    + apply MemP_wf_body_mem0. exact Hwf.
    + lia.
    + lia.
  - rewrite (body_mem0_payload_other L head j nh 99 Hwf Hhead).
    + reflexivity.
    + lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.

Lemma BodyMem_window :
  forall L c K head j nh halted,
    MemP_wf (lp_mem L) ->
    head < 256 ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTape (lp_mem L) c K ->
    WindowTape (BodyMem L head j nh halted)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K.
Proof.
  intros L c K head j nh halted Hwf Hhead Hw Hah Hwin.
  unfold BodyMem. destruct halted.
  - apply body_halt_window.
    + apply MemP_wf_body_mem0. exact Hwf.
    + apply body_mem0_window; auto.
  - apply body_mem0_window; auto.
Qed.

Lemma BodyMem_payload100 :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> head < 256 ->
    (N.of_nat (nth 4 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload (mem_get (BodyMem L head j nh halted) 100) =
    N.of_nat (nth 4 (nth j fixture_table []) 0%nat).
Proof.
  intros L head j nh halted Hwf Hhead Hw.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) 100).
    + apply body_mem0_payload100; auto.
    + apply MemP_wf_body_mem0. exact Hwf.
    + lia.
    + lia.
  - apply body_mem0_payload100; auto.
Qed.

Lemma BodyMem_payload101 :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> head < 256 ->
    (N.of_nat nh < 2 ^ 32)%N ->
    word_payload (mem_get (BodyMem L head j nh halted) 101) = N.of_nat nh.
Proof.
  intros L head j nh halted Hwf Hhead Hw.
  unfold BodyMem. destruct halted.
  - rewrite (halt_mem_read_other (body_mem0 L head j nh)
      (nan_mkwordN 1%N 10) 101).
    + apply body_mem0_payload101; auto.
    + apply MemP_wf_body_mem0. exact Hwf.
    + lia.
    + lia.
  - apply body_mem0_payload101; auto.
Qed.

Lemma BodyMem_payload102 :
  forall L head j nh halted,
    MemP_wf (lp_mem L) -> head < 256 ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    word_payload (mem_get (BodyMem L head j nh halted) 102) =
      (if halted then 1 else 0)%N.
Proof.
  intros L head j nh halted Hwf Hhead Hzero.
  unfold BodyMem. destruct halted.
  - apply halt_mem_payload102. apply MemP_wf_body_mem0. exact Hwf.
  - rewrite (body_mem0_payload_other L head j nh 102 Hwf Hhead).
    + exact Hzero.
    + lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.


(** ** The same body as an address-model step *)

Theorem body_step_memory :
  forall L c K head e,
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    StepInv L (a_state c) head ->
    a_state c < 23 ->
    a_tape c (a_head c) < 8 ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat (a_tape c (a_head c)) ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < 256 ->
    WindowTape (lp_mem L) c K ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N ->
    exists k X,
      lp_run k L = X /\
      BodyPost L X /\
      lp_mem X = BodyMem L head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) /\
      word_payload (mem_get (lp_mem X) 100) =
        N.of_nat (a_state (address_step_with find_entry c)) /\
      word_payload (mem_get (lp_mem X) 101) =
        N.of_nat (BodyNewHead (e_move e) head) /\
      word_payload (mem_get (lp_mem X) 102) =
        (if a_halted (address_step_with find_entry c) then 1 else 0)%N /\
      WindowTape (lp_mem X) (address_step_with find_entry c) K.
Proof.
  intros L c K head e Hhalt Hfind Hstep Hst Hsym Hall Hload Hzero H13
    Hah Hpos Hsucc Hwin Hnh.
  set (c' := address_step_with find_entry c).
  assert (Hc' : c' =
      {| a_state := e_to e;
         a_head := (a_head c + e_move e)%Z;
         a_tape := write_at (a_tape c) (a_head c) (e_write e);
         a_halted := e_halt e |}).
  { unfold c'. unfold address_step_with.
    rewrite Hhalt, Hfind. reflexivity. }
  destruct (body_run_generic L (a_state c) head (a_tape c (a_head c)) e
    Hstep Hzero H13 Hst Hsym Hload Hall Hfind Hpos Hsucc)
    as [k [X [Hrun [Hpost Hmem]]]].
  assert (Hwf : MemP_wf (lp_mem L)) by exact (SI_wf L _ _ Hstep).
  assert (Hhead : head < 256) by exact (SI_head_bound L _ _ Hstep).
  assert (Hw4 : (N.of_nat (nth 4
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 23.
    - apply (fixture_to_lt23 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  assert (Hw2 : (N.of_nat (nth 2
      (nth (8 * a_state c + a_tape c (a_head c)) fixture_table [])
      0%nat) < 2 ^ 32)%N).
  { apply nat_lt_two32_N.
    apply Nat.lt_trans with 8.
    - apply (fixture_write_lt8 (a_state c) (a_tape c (a_head c)) Hst Hsym).
    - apply Nat.lt_trans with 256; [lia|exact two32_gt_256]. }
  exists k, X. split; [exact Hrun|split; [exact Hpost|split; [exact Hmem|]]].
  repeat split.
  - rewrite Hmem.
    rewrite (BodyMem_payload100 L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hw4).
    rewrite (fixture_row_field4 (a_state c) (a_tape c (a_head c)) e
      Hst Hsym Hfind).
    rewrite Hc'. cbn. reflexivity.
  - rewrite Hmem.
    apply BodyMem_payload101; auto.
  - rewrite Hmem.
    rewrite Hc'.
    apply BodyMem_payload102; auto.
  - rewrite Hmem.
    apply (WindowTape_same_tape
      (BodyMem L head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth (8 * a_state c + a_tape c (a_head c))
                       fixture_table []) 0);
         a_halted := a_halted c |}
      c' K).
    + rewrite Hc'. cbn [a_tape].
      rewrite (fixture_row_field2 (a_state c) (a_tape c (a_head c)) e
        Hst Hsym Hfind).
      reflexivity.
    + apply BodyMem_window; auto.
Qed.

Print Assumptions body_run_generic.
Print Assumptions BodyMem_window.
Print Assumptions BodyMem_payload100.
Print Assumptions BodyMem_payload101.
Print Assumptions BodyMem_payload102.
Print Assumptions body_step_memory.
