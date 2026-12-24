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
  MinskyNaN16LiteralTapeFrame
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

Lemma MemP_wf_body_mem0N :
  forall tn L head j nh,
    MemP_wfN tn (lp_mem L) -> MemP_wfN tn (body_mem0N tn L head j nh).
Proof.
  intros tn L head j nh Hwf. unfold body_mem0N.
  apply MemP_wfN_mem_setN. apply MemP_wfN_mem_setN.
  apply MemP_wfN_mem_setN. exact Hwf.
Qed.

Lemma BodyMem_payload_otherN :
  forall tn L head j nh halted x,
    MemP_wfN tn (lp_mem L) -> head < tn -> x < image_len_of tn ->
    x <> 100 -> x <> 101 -> x <> 102 -> x <> tape_lo + head ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) x) =
    word_payload (mem_getN tn (lp_mem L) x).
Proof.
  intros tn L head j nh halted x Hwf Hhead Hx H100 H101 H102 Htape.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) x).
    + apply (body_mem0_payload_otherN L tn head j nh x Hwf Hhead Hx H100 H101 Htape).
    + apply MemP_wf_body_mem0N. exact Hwf.
    + exact Hx.
    + exact H102.
  - apply (body_mem0_payload_otherN L tn head j nh x Hwf Hhead Hx H100 H101 Htape).
Qed.

Lemma BodyMem_read_otherN :
  forall tn L head j nh halted x,
    MemP_wfN tn (lp_mem L) -> head < tn -> x < image_len_of tn ->
    x <> 100 -> x <> 101 -> x <> 102 -> x <> tape_lo + head ->
    mem_getN tn (BodyMemN tn L head j nh halted) x =
    mem_getN tn (lp_mem L) x.
Proof.
  intros tn L head j nh halted x Hwf Hhead Hx H100 H101 H102 Htape.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) x).
    + apply (body_mem0_read_otherN tn L head j nh x Hwf Hhead Hx H100 H101 Htape).
    + apply MemP_wf_body_mem0N. exact Hwf.
    + exact Hx.
    + exact H102.
  - apply (body_mem0_read_otherN tn L head j nh x Hwf Hhead Hx H100 H101 Htape).
Qed.

Lemma BodyMem_padN :
  forall tn L head j nh halted i,
    MemP_wfN tn (lp_mem L) -> head < tn -> i < 73 ->
    mem_getN tn (BodyMemN tn L head j nh halted) (1576 + i) =
    mem_getN tn (lp_mem L) (1576 + i).
Proof.
  intros tn L head j nh halted i Hwf Hhead Hi.
  apply (BodyMem_read_otherN tn L head j nh halted (1576 + i) Hwf Hhead).
  - unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
  - lia.
  - lia.
  - lia.
  - unfold tape_lo. lia.
Qed.

Lemma BodyMem_payload103N :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) 103) =
    word_payload (mem_getN tn (lp_mem L) 103).
Proof.
  intros tn L head j nh halted Hwf Hhead.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) 103).
    + rewrite (body_mem0_payload_otherN L tn head j nh 103 Hwf Hhead).
      * reflexivity.
      * unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
      * lia.
      * lia.
      * unfold tape_lo. lia.
    + apply MemP_wf_body_mem0N. exact Hwf.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
  - rewrite (body_mem0_payload_otherN L tn head j nh 103 Hwf Hhead).
    + reflexivity.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.

Lemma BodyMem_tableN :
  forall tn L head j nh halted i,
    MemP_wfN tn (lp_mem L) -> head < tn -> i < 184 ->
    TableRowInvN tn (lp_mem L) i ->
    TableRowInvN tn (BodyMemN tn L head j nh halted) i.
Proof.
  intros tn L head j nh halted i Hwf Hhead Hi Htable.
  assert (Ht0 : TableRowInvN tn (body_mem0N tn L head j nh) i).
  { unfold body_mem0N.
    apply TableRowInvN_mem_setN_low with (a := 100)
      (v := nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).
    - unfold fixture_table_base. lia.
    - exact Hi.
    - apply MemP_wfN_mem_setN. apply MemP_wfN_mem_setN. exact Hwf.
    - apply TableRowInvN_mem_setN_low with (a := 101)
        (v := nan_mkwordN (N.of_nat nh) 10).
      + unfold fixture_table_base. lia.
      + exact Hi.
      + apply MemP_wfN_mem_setN. exact Hwf.
      + apply (TableRowInvN_mem_setN_tape tn (lp_mem L) i head
          (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10)).
        * exact Hwf.
        * exact Hi.
        * exact Hhead.
        * exact Htable. }
  unfold BodyMemN. destruct halted.
  - apply TableRowInvN_mem_setN_low with (a := 102)
      (v := nan_mkwordN 1%N 10).
    + unfold fixture_table_base. lia.
    + exact Hi.
    + apply MemP_wf_body_mem0N. exact Hwf.
    + exact Ht0.
  - exact Ht0.
Qed.

Print Assumptions BodyMem_tableN.

Lemma MemP_wf_BodyMemN :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) ->
    MemP_wfN tn (BodyMemN tn L head j nh halted).
Proof.
  intros tn L head j nh halted Hwf.
  unfold BodyMemN. destruct halted.
  - apply MemP_wfN_mem_setN. apply MemP_wf_body_mem0N. exact Hwf.
  - apply MemP_wf_body_mem0N. exact Hwf.
Qed.

Lemma BodyMem_payload99N :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) 99) =
    word_payload (mem_getN tn (lp_mem L) 99).
Proof.
  intros tn L head j nh halted Hwf Hhead.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) 99).
    + rewrite (body_mem0_payload_otherN L tn head j nh 99 Hwf Hhead).
      * reflexivity.
      * unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
      * lia.
      * lia.
      * unfold tape_lo. lia.
    + apply MemP_wf_body_mem0N. exact Hwf.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
  - rewrite (body_mem0_payload_otherN L tn head j nh 99 Hwf Hhead).
    + reflexivity.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.

Lemma WindowTapeWN_same_tape :
  forall tn m c1 c2 K W,
    a_tape c1 = a_tape c2 ->
    WindowTapeWN tn m c1 K W -> WindowTapeWN tn m c2 K W.
Proof.
  intros tn m c1 c2 K W Ht Hwin i Hi.
  rewrite <- Ht. apply Hwin. exact Hi.
Qed.

Lemma body_halt_windowWN :
  forall tn m c K W,
    (W <= tn)%nat -> WindowTapeWN tn m c K W ->
    WindowTapeWN tn (mem_setN tn m 102 (nan_mkwordN 1%N 10)) c K W.
Proof.
  intros tn m c K W HW Hwin.
  eapply WindowTapeWN_mem_set_below;
    [exact HW | unfold tape_lo; lia | exact Hwin].
Qed.

Lemma BodyMem_windowWN :
  forall tn L c K W head j nh halted,
    (W <= tn)%nat ->
    MemP_wfN tn (lp_mem L) ->
    head < W ->
    (N.of_nat (nth 2 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    WindowTapeWN tn (lp_mem L) c K W ->
    WindowTapeWN tn (BodyMemN tn L head j nh halted)
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth j fixture_table []) 0);
         a_halted := a_halted c |} K W.
Proof.
  intros tn L c K W head j nh halted HW Hwf Hhead Hw Hah Hwin.
  unfold BodyMemN. destruct halted.
  - apply body_halt_windowWN.
    + exact HW.
    + apply (body_mem0_windowWN' L c tn K W head j nh HW Hwf Hhead Hw Hah Hwin).
  - apply (body_mem0_windowWN' L c tn K W head j nh HW Hwf Hhead Hw Hah Hwin).
Qed.

Lemma BodyMem_payload100N :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    (N.of_nat (nth 4 (nth j fixture_table []) 0%nat) < 2 ^ 32)%N ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) 100) =
    N.of_nat (nth 4 (nth j fixture_table []) 0%nat).
Proof.
  intros tn L head j nh halted Hwf Hhead Hw.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) 100).
    + apply body_mem0_payload100N; auto.
    + apply MemP_wf_body_mem0N. exact Hwf.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
  - apply body_mem0_payload100N; auto.
Qed.

Lemma BodyMem_payload101N :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    (N.of_nat nh < 2 ^ 32)%N ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) 101) =
    N.of_nat nh.
Proof.
  intros tn L head j nh halted Hwf Hhead Hw.
  unfold BodyMemN. destruct halted.
  - rewrite (halt_mem_read_otherN tn (body_mem0N tn L head j nh)
      (nan_mkwordN 1%N 10) 101).
    + apply body_mem0_payload101N; auto.
    + apply MemP_wf_body_mem0N. exact Hwf.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
  - apply body_mem0_payload101N; auto.
Qed.

Lemma BodyMem_payload102N :
  forall tn L head j nh halted,
    MemP_wfN tn (lp_mem L) -> head < tn ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    word_payload (mem_getN tn (BodyMemN tn L head j nh halted) 102) =
      (if halted then 1 else 0)%N.
Proof.
  intros tn L head j nh halted Hwf Hhead Hzero.
  unfold BodyMemN. destruct halted.
  - apply halt_mem_payload102N. apply MemP_wf_body_mem0N. exact Hwf.
  - rewrite (body_mem0_payload_otherN L tn head j nh 102 Hwf Hhead).
    + exact Hzero.
    + unfold image_len_of, str_lo_of, tape_hi_of, tape_lo. lia.
    + lia.
    + lia.
    + unfold tape_lo. lia.
Qed.

Theorem body_step_memoryN :
  forall tn L c K head e,
    tape_lo + tn <= 2 ^ 32 ->
    a_halted c = false ->
    find_entry (a_state c) (a_tape c (a_head c)) = Some e ->
    StepInvN tn L (a_state c) head ->
    a_state c < 23 ->
    a_tape c (a_head c) < 8 ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    lget_regN (lp_reg (SP11N tn L)) 4 =
      N.of_nat (a_tape c (a_head c)) ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    a_head c = (Z.of_nat head - Z.of_nat K)%Z ->
    0 < head -> head + 1 < tn ->
    WindowTapeWN tn (lp_mem L) c K tn ->
    (N.of_nat (BodyNewHead (e_move e) head) < 2 ^ 32)%N ->
    exists k X,
      lp_runN tn k L = X /\
      BodyPostN tn L X /\
      lp_mem X = BodyMemN tn L head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e) /\
      word_payload (mem_getN tn (lp_mem X) 100) =
        N.of_nat (a_state (address_step_with find_entry c)) /\
      word_payload (mem_getN tn (lp_mem X) 101) =
        N.of_nat (BodyNewHead (e_move e) head) /\
      word_payload (mem_getN tn (lp_mem X) 102) =
        (if a_halted (address_step_with find_entry c) then 1 else 0)%N /\
      WindowTapeWN tn (lp_mem X) (address_step_with find_entry c) K tn.
Proof.
  intros tn L c K head e Htn Hhalt Hfind Hstep Hst Hsym Hall Hload Hzero
    H13 Hah Hpos Hsucc Hwin Hnh.
  set (c' := address_step_with find_entry c).
  assert (Hc' : c' =
      {| a_state := e_to e;
         a_head := (a_head c + e_move e)%Z;
         a_tape := write_at (a_tape c) (a_head c) (e_write e);
         a_halted := e_halt e |}).
  { unfold c'. unfold address_step_with.
    rewrite Hhalt, Hfind. reflexivity. }
  destruct (body_run_genericN tn L (a_state c) head (a_tape c (a_head c)) e
    Hstep Hzero H13 Hst Hsym Hload Hall Htn Hfind Hpos Hsucc)
    as [k [X [Hrun [Hpost Hmem]]]].
  assert (Hwf : MemP_wfN tn (lp_mem L)) by exact (SIN_wf tn L _ _ Hstep).
  assert (Hhead : head < tn) by exact (SIN_head_bound tn L _ _ Hstep).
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
    rewrite (BodyMem_payload100N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hw4).
    rewrite (fixture_row_field4 (a_state c) (a_tape c (a_head c)) e
      Hst Hsym Hfind).
    rewrite Hc'. cbn. reflexivity.
  - rewrite Hmem.
    apply (BodyMem_payload101N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hnh).
  - rewrite Hmem.
    rewrite Hc'.
    apply (BodyMem_payload102N tn L head
      (8 * a_state c + a_tape c (a_head c))
      (BodyNewHead (e_move e) head) (e_halt e) Hwf Hhead Hzero).
  - rewrite Hmem.
    apply (WindowTapeWN_same_tape tn
      (BodyMemN tn L head (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e))
      {| a_state := a_state c;
         a_head := a_head c;
         a_tape := write_at (a_tape c) (a_head c)
                     (nth 2 (nth (8 * a_state c + a_tape c (a_head c))
                       fixture_table []) 0);
         a_halted := a_halted c |}
      c' K tn).
    + rewrite Hc'. cbn [a_tape].
      rewrite (fixture_row_field2 (a_state c) (a_tape c (a_head c)) e
        Hst Hsym Hfind).
      reflexivity.
    + apply (BodyMem_windowWN tn L c K tn head
        (8 * a_state c + a_tape c (a_head c))
        (BodyNewHead (e_move e) head) (e_halt e)).
      * lia.
      * exact Hwf.
      * exact Hhead.
      * exact Hw2.
      * exact Hah.
      * exact Hwin.
Qed.

Print Assumptions BodyMem_payload99N.
Print Assumptions BodyMem_windowWN.
Print Assumptions BodyMem_payload100N.
Print Assumptions BodyMem_payload101N.
Print Assumptions BodyMem_payload102N.
Print Assumptions body_step_memoryN.
