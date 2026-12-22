(** * Tape-size-parameterized body setup

    The [N] mirror of the setup half of [MinskyNaN16LiteralBody]: the
    eleven-step prelude at [N] is compared with the [ScanG] entry, and
    [ScanGInvN]/[PreludeFrameInvN] are established for the zeroed
    prelude state. *)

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
  MinskyNaN16LiteralActionPreludeN
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralScanGeneric
  MinskyNaN16LiteralExecN MinskyNaN16LiteralStepPreludeN
  MinskyNaN16LiteralScanGenericN MinskyNaN16LiteralBody.

Lemma zero_k_cmp_stepN :
  forall tn X Y,
    lp_pc X = 47 -> lp_pc Y = 47 ->
    lp_mem X = lp_mem Y -> lp_reg X = lp_reg Y ->
    lp_halted X = lp_halted Y -> lp_out X = lp_out Y ->
    decode_word_p (mem_getN tn (lp_mem Y) 47) = Some (pCMP 8 6) ->
    lp_stepN tn X = lp_stepN tn Y.
Proof.
  intros tn X Y Hxpc Hypc Hmem Hreg Hhalt Hout Hdec.
  unfold lp_stepN. rewrite Hxpc, Hypc, Hmem.
  rewrite Hdec.
  cbn [lp_execN].
  rewrite Hxpc, Hypc, Hmem, Hreg, Hhalt, Hout.
  reflexivity.
Qed.

Lemma SP11_reg_eq_ScanGN :
  forall tn L state head sym r7 r9,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11N tn L)) 7 ->
    r9 = lget_regN (lp_reg (SP11N tn L)) 9 ->
    lp_reg (SP11N tn L) =
      lp_reg (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9).
Proof.
  intros tn L state head sym r7 r9 H Hf Hsym H7 H9.
  assert (HlenB : List.length (lp_reg (zero_k (SP11N tn L))) = 16).
  { rewrite (zero_k_len (SP11N tn L)). apply (SP11_lenN tn L state head H). }
  apply reg_ext.
  - rewrite (SP11_lenN tn L state head H).
    rewrite (ScanG_length (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
    reflexivity.
  - intro i.
    destruct (Nat.eq_dec i 1) as [-> | Hi1].
    + rewrite (SP11_regN1N tn L state head H Hf).
      rewrite (ScanG_regN1_len (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
      reflexivity.
    + destruct (Nat.eq_dec i 4) as [-> | Hi4].
      * rewrite Hsym.
        rewrite (ScanG_regN4_len (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
        reflexivity.
      * destruct (Nat.eq_dec i 8) as [-> | Hi8].
        -- rewrite (SP11_regN8N tn L state head H Hf).
           rewrite (ScanG_regN8_len (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
           reflexivity.
        -- destruct (Nat.eq_dec i 7) as [-> | Hi7].
           ++ rewrite (ScanG_regN7_len (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
              symmetry. exact H7.
           ++ destruct (Nat.eq_dec i 9) as [-> | Hi9].
              ** rewrite (ScanG_regN9_len (zero_k (SP11N tn L)) state sym 0 r7 r9 HlenB).
                 symmetry. exact H9.
              ** rewrite (ScanG_regN_of_L (zero_k (SP11N tn L)) state sym 0 r7 r9 i
                   Hi1 Hi4 Hi8 Hi7 Hi9).
                 symmetry. apply zero_k_regN.
Qed.

Lemma SP11_step_eq_ScanGN :
  forall tn L state head sym r7 r9,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11N tn L)) 7 ->
    r9 = lget_regN (lp_reg (SP11N tn L)) 9 ->
    lp_stepN tn (SP11N tn L) =
      lp_stepN tn (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9).
Proof.
  intros tn L state head sym r7 r9 H Hf Hsym H7 H9.
  assert (Hdec : decode_word_p
      (mem_getN tn (lp_mem (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9)) 47) =
      Some (pCMP 8 6)).
  { rewrite (ScanG_mem (zero_k (SP11N tn L)) state sym 0 r7 r9).
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    rewrite (SIN_code tn L state head H 47 ltac:(lia)). reflexivity. }
  eapply zero_k_cmp_stepN.
  - apply (SP11_pcN tn L state head H Hf).
  - reflexivity.
  - rewrite (ScanG_mem (zero_k (SP11N tn L)) state sym 0 r7 r9).
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L). reflexivity.
  - apply (SP11_reg_eq_ScanGN tn L state head sym r7 r9 H Hf Hsym H7 H9).
  - rewrite (ScanG_halted (zero_k (SP11N tn L)) state sym 0 r7 r9).
    apply (SP11_haltedN tn L state head H).
  - rewrite (ScanG_out (zero_k (SP11N tn L)) state sym 0 r7 r9).
    rewrite (zero_k_out (SP11N tn L)), (SP11_outN tn L). reflexivity.
  - exact Hdec.
Qed.

Lemma lp_run_S_eq_of_stepN :
  forall tn n X Y,
    lp_halted X = false -> lp_halted Y = false ->
    lp_stepN tn X = lp_stepN tn Y -> lp_runN tn (S n) X = lp_runN tn (S n) Y.
Proof.
  intros tn n X Y Hx Hy Hs.
  rewrite (lp_run_succN tn n X Hx), (lp_run_succN tn n Y Hy), Hs.
  reflexivity.
Qed.

Lemma SP11_run_eq_ScanGN :
  forall tn n L state head sym r7 r9,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11N tn L)) 7 ->
    r9 = lget_regN (lp_reg (SP11N tn L)) 9 ->
    lp_runN tn (S n) (SP11N tn L) =
      lp_runN tn (S n) (ScanG (zero_k (SP11N tn L)) state sym 0 r7 r9).
Proof.
  intros. apply lp_run_S_eq_of_stepN.
  - apply (SP11_haltedN tn L state head H).
  - apply (ScanG_halted (zero_k (SP11N tn L)) state sym 0 r7 r9).
  - apply (SP11_step_eq_ScanGN tn L state head sym r7 r9 H H0 H1 H2 H3).
Qed.

Lemma tape_addr_lt_two32N :
  forall tn head, head < tn -> tape_lo + tn <= 2 ^ 32 -> tape_lo + head < 2 ^ 32.
Proof.
  intros tn head Hh Ht.
  apply Nat.lt_le_trans with (m := tape_lo + tn).
  - apply Nat.add_lt_mono_l. exact Hh.
  - exact Ht.
Qed.

Lemma SP11_regN3_tapeN :
  forall tn L state head,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    tape_lo + tn <= 2 ^ 32 ->
    lget_regN (lp_reg (SP11N tn L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. rewrite (SP11_regN3N tn L state head H H0).
  apply mod32N_add_nat. apply (tape_addr_lt_two32N tn).
  - apply (SIN_head_bound tn L state head H).
  - exact H1.
Qed.

Lemma SP11_prelude_frameN :
  forall tn L state head,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    tape_lo + tn <= 2 ^ 32 ->
    PreludeFrameInvN tn (zero_k (SP11N tn L)) head.
Proof.
  intros. unfold PreludeFrameInvN.
  split.
  - rewrite (zero_k_regN (SP11N tn L) 2). apply (SP11_regN2N tn L state head H H0).
  - split.
    + rewrite (zero_k_regN (SP11N tn L) 3). apply (SP11_regN3_tapeN tn L state head H H0 H1).
    + split.
      * rewrite (zero_k_regN (SP11N tn L) 0). rewrite (SP11_regN0_genN tn L).
        apply (SIN_reg0 tn L state head H).
      * split.
        -- rewrite (zero_k_regN (SP11N tn L) 15). rewrite (SP11_regN15_genN tn L).
           apply (SIN_reg15 tn L state head H).
        -- apply (SIN_head_bound tn L state head H).
Qed.

Lemma body_setupN :
  forall tn L state head sym,
    StepInvN tn L state head ->
    word_payload (mem_getN tn (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 ->
    sym < 8 ->
    lget_regN (lp_reg (SP11N tn L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInvN tn (lp_mem L) i) ->
    tape_lo + tn <= 2 ^ 32 ->
    ScanGInvN tn (zero_k (SP11N tn L)) 0 /\
    PreludeFrameInvN tn (zero_k (SP11N tn L)) head /\
    (forall i, i < 184 -> TableRowInvN tn (lp_mem (zero_k (SP11N tn L))) i).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn.
  assert (HlenB : List.length (lp_reg (zero_k (SP11N tn L))) = 16).
  { rewrite (zero_k_len (SP11N tn L)). apply (SP11_lenN tn L state head H). }
  split.
  - unfold ScanGInvN.
    split.
    + rewrite (zero_k_halted (SP11N tn L)). apply (SP11_haltedN tn L state head H).
    + split; [exact HlenB|].
      split.
      * rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
        apply (SIN_wf tn L state head H).
      * split.
        -- rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
           apply (SIN_code tn L state head H).
        -- split.
           ++ rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
              apply (Hall 0); lia.
           ++ split.
              ** rewrite (zero_k_regN (SP11N tn L) 5).
                 apply (SP11_regN5N tn L state head H Hf).
              ** split.
                 --- rewrite (zero_k_regN (SP11N tn L) 6).
                     apply (SP11_regN6N tn L state head H Hf).
                 --- split.
                     +++ rewrite (zero_k_regN (SP11N tn L) 13).
                         rewrite (SP11_regN13_genN tn L). exact H13.
                     +++ lia.
  - split.
    + apply (SP11_prelude_frameN tn L state head H Hf Htn).
    + intros i Hi. rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
      apply Hall. exact Hi.
Qed.

Lemma body_post_zero_kN :
  forall tn L X, BodyPostN tn (zero_k (SP11N tn L)) X -> BodyPostN tn L X.
Proof.
  intros tn L X Hpost. unfold BodyPostN in *.
  destruct Hpost as [Hpc [Hh [Hlen [Hcode [H11 [H13 [Hr0 Hr15]]]]]]].
  split; [exact Hpc|].
  split; [exact Hh|].
  split; [exact Hlen|].
  split; [exact Hcode|].
  split.
  - rewrite H11, (zero_k_regN (SP11N tn L) 11).
    rewrite (SP11_regN11_genN tn L). reflexivity.
  - split.
    + exact H13.
    + split; [exact Hr0|exact Hr15].
Qed.

Print Assumptions body_setupN.
Print Assumptions body_post_zero_kN.

Lemma body_move0_halt0_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 25)) L = X /\
      BodyPostN tn L X /\
      lp_mem X = body_mem0N tn L head (8 * state + sym) (head - 1).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hpos Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1)).
  { apply (SG_WriteInv_move0N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 25 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move0_halt0_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove Hhalt). }
  exists (W7N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 25) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 25) with
      (S (9 * (8 * state) + 12 * sym + 24)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 24)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 24))
        with (9 * (8 * state) + 12 * sym + 25) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 25
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (W7N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_postN tn B
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1) Hwrite).
    + apply (DL2_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DL2_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_fullN tn
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1) Hwrite).
    rewrite (DL2_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Print Assumptions body_move0_halt0_runN.

Lemma body_move0_halt1_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPostN tn L X /\
      lp_mem X =
        mem_setN tn (body_mem0N tn L head (8 * state + sym) (head - 1)) 102
          (nan_mkwordN 1%N 10).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hpos Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1)).
  { apply (SG_WriteInv_move0N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move0_halt1_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Htn32 Hmatchj Hsymj Hpos Hmove Hhalt). }
  exists (WH3N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (WH3N tn (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_postN tn B
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1) Hwrite).
    + apply (DL2_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DL2_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_fullN tn
      (DL2N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head - 1) Hwrite).
    rewrite (DL2_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Print Assumptions body_move0_halt1_runN.

Lemma body_move1_halt0_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPostN tn L X /\
      lp_mem X = body_mem0N tn L head (8 * state + sym) head.
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head).
  { apply (SG_WriteInv_move1N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move1_halt0_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (W7N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (W7N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_postN tn B
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head Hwrite).
    + apply (DM_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DM_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_fullN tn
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head Hwrite).
    rewrite (DM_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Print Assumptions body_move1_halt0_runN.

Lemma body_move1_halt1_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 29)) L = X /\
      BodyPostN tn L X /\
      lp_mem X =
        mem_setN tn (body_mem0N tn L head (8 * state + sym) head) 102
          (nan_mkwordN 1%N 10).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head).
  { apply (SG_WriteInv_move1N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 29 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move1_halt1_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (WH3N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 29) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 29) with
      (S (9 * (8 * state) + 12 * sym + 28)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 28)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 28))
        with (9 * (8 * state) + 12 * sym + 29) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 29
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (WH3N tn (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_postN tn B
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head Hwrite).
    + apply (DM_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DM_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_fullN tn
      (DMN tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) head Hwrite).
    rewrite (DM_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Print Assumptions body_move1_halt1_runN.

Lemma body_move2_halt0_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPostN tn L X /\
      lp_mem X = body_mem0N tn L head (8 * state + sym) (head + 1).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1)).
  { apply (SG_WriteInv_move2N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Htn32 Hmatchj Hsymj Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move2_halt0_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Htn32 Hmatchj Hsymj Hmove Hhalt). }
  exists (W7N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (W7N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_postN tn B
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1) Hwrite).
    + apply (DR4_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DR4_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_fullN tn
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1) Hwrite).
    rewrite (DR4_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Lemma body_move2_halt1_runN :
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
    exists X,
      lp_runN tn (11 + (9 * (8 * state) + 12 * sym + 29)) L = X /\
      BodyPostN tn L X /\
      lp_mem X =
        mem_setN tn (body_mem0N tn L head (8 * state + sym) (head + 1)) 102
          (nan_mkwordN 1%N 10).
Proof.
  intros tn L state head sym H Hf H13 Hst Hsym Hload Hall Htn Hmove Hhalt.
  set (B := zero_k (SP11N tn L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11N tn L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11N tn L))) 9).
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
  assert (Hwrite : WriteInvN tn
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1)).
  { apply (SG_WriteInv_move2N tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Htn32 Hmatchj Hsymj Hmove). }
  assert (HA : ActionInvN tn
      (SG3N tn B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInvN tn B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_runN tn 29 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move2_halt1_runN tn B state sym (8 * state + sym) r7' r9' head
      Hinvj HBframe Htn32 Hmatchj Hsymj Hmove Hhalt). }
  exists (WH3N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))).
  split; [|split].
  - assert (Hrun11 : lp_runN tn 11 L = SP11N tn L)
      by (apply (proj1 (step_prelude_runN tn L state head H Hf))).
    rewrite (lp_run_addN tn 11 (9 * (8 * state) + 12 * sym + 29) L).
    2: { rewrite Hrun11. apply (SP11_haltedN tn L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 29) with
      (S (9 * (8 * state) + 12 * sym + 28)) by lia.
    rewrite (SP11_run_eq_ScanGN tn (9 * (8 * state) + 12 * sym + 28)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 28))
        with (9 * (8 * state) + 12 * sym + 29) by lia.
      rewrite (lp_run_addN tn (9 * (8 * state) + 12 * sym) 29
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11N tn L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11N tn L) 9). reflexivity.
  - apply (body_post_zero_kN tn L
      (WH3N tn (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_postN tn B
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1) Hwrite).
    + apply (DR4_SG3_regN11N tn B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DR4_SG3_regN13N tn B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_fullN tn
      (DR4N tn (SG3N tn B state sym (8 * state + sym) r7' r9'))
      (8 * state + sym) (head + 1) Hwrite).
    rewrite (DR4_mem_fullN tn (SG3N tn B state sym (8 * state + sym) r7' r9')
      (8 * state + sym) head HA).
    rewrite (SG3_memN tn B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11N tn L)), (SP11_memN tn L).
    unfold body_mem0N. reflexivity.
Qed.

Print Assumptions body_move2_halt1_runN.
