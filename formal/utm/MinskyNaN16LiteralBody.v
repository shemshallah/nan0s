(** * Literal run100 body: pc 36 through the scan/action back to pc 32

    The prelude state [SP11 L] is the scan entry except that the dead
    flag register [lp_k] has not been zeroed.  [zero_k] fixes that, and
    the first instruction at pc 47 is a comparison, so the two frames
    step in lockstep.  The generic scan/action macros then run from the
    matching row to the writeback at pc 32. *)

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
  MinskyNaN16LiteralStepPrelude MinskyNaN16LiteralScanGeneric.

Definition zero_k (L : LPState) : LPState :=
  {| lp_pc := lp_pc L; lp_reg := lp_reg L; lp_mem := lp_mem L;
     lp_k := 0; lp_halted := lp_halted L; lp_out := lp_out L |}.

Lemma zero_k_mem : forall L, lp_mem (zero_k L) = lp_mem L.
Proof. intros. reflexivity. Qed.

Lemma zero_k_reg : forall L, lp_reg (zero_k L) = lp_reg L.
Proof. intros. reflexivity. Qed.

Lemma zero_k_pc : forall L, lp_pc (zero_k L) = lp_pc L.
Proof. intros. reflexivity. Qed.

Lemma zero_k_halted : forall L, lp_halted (zero_k L) = lp_halted L.
Proof. intros. reflexivity. Qed.

Lemma zero_k_out : forall L, lp_out (zero_k L) = lp_out L.
Proof. intros. reflexivity. Qed.

Lemma zero_k_len : forall L, List.length (lp_reg (zero_k L)) = List.length (lp_reg L).
Proof. intros. reflexivity. Qed.

Lemma zero_k_regN :
  forall L i, lget_regN (lp_reg (zero_k L)) i = lget_regN (lp_reg L) i.
Proof. intros. reflexivity. Qed.

Lemma zero_k_cmp_step :
  forall X Y,
    lp_pc X = 47 -> lp_pc Y = 47 ->
    lp_mem X = lp_mem Y -> lp_reg X = lp_reg Y ->
    lp_halted X = lp_halted Y -> lp_out X = lp_out Y ->
    decode_word_p (mem_get (lp_mem Y) 47) = Some (pCMP 8 6) ->
    lp_step X = lp_step Y.
Proof.
  intros X Y Hxpc Hypc Hmem Hreg Hhalt Hout Hdec.
  unfold lp_step. rewrite Hxpc, Hypc, Hmem.
  rewrite Hdec.
  cbn [lp_exec].
  rewrite Hxpc, Hypc, Hmem, Hreg, Hhalt, Hout.
  reflexivity.
Qed.

Lemma SP11_reg_eq_ScanG :
  forall L state head sym r7 r9,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11 L)) 7 ->
    r9 = lget_regN (lp_reg (SP11 L)) 9 ->
    lp_reg (SP11 L) =
      lp_reg (ScanG (zero_k (SP11 L)) state sym 0 r7 r9).
Proof.
  intros L state head sym r7 r9 H Hf Hsym H7 H9.
  assert (HlenB : List.length (lp_reg (zero_k (SP11 L))) = 16).
  { rewrite (zero_k_len (SP11 L)). apply (SP11_len L state head H). }
  apply reg_ext.
  - rewrite (SP11_len L state head H).
    rewrite (ScanG_length (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
    reflexivity.
  - intro i.
    destruct (Nat.eq_dec i 1) as [-> | Hi1].
    + rewrite (SP11_regN1 L state head H Hf).
      rewrite (ScanG_regN1_len (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
      reflexivity.
    + destruct (Nat.eq_dec i 4) as [-> | Hi4].
      * rewrite Hsym.
        rewrite (ScanG_regN4_len (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
        reflexivity.
      * destruct (Nat.eq_dec i 8) as [-> | Hi8].
        -- rewrite (SP11_regN8 L state head H Hf).
           rewrite (ScanG_regN8_len (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
           reflexivity.
        -- destruct (Nat.eq_dec i 7) as [-> | Hi7].
           ++ rewrite (ScanG_regN7_len (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
              symmetry. exact H7.
           ++ destruct (Nat.eq_dec i 9) as [-> | Hi9].
              ** rewrite (ScanG_regN9_len (zero_k (SP11 L)) state sym 0 r7 r9 HlenB).
                 symmetry. exact H9.
              ** rewrite (ScanG_regN_of_L (zero_k (SP11 L)) state sym 0 r7 r9 i
                   Hi1 Hi4 Hi8 Hi7 Hi9).
                 symmetry. apply zero_k_regN.
Qed.

Lemma SP11_step_eq_ScanG :
  forall L state head sym r7 r9,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11 L)) 7 ->
    r9 = lget_regN (lp_reg (SP11 L)) 9 ->
    lp_step (SP11 L) =
      lp_step (ScanG (zero_k (SP11 L)) state sym 0 r7 r9).
Proof.
  intros L state head sym r7 r9 H Hf Hsym H7 H9.
  assert (Hdec : decode_word_p
      (mem_get (lp_mem (ScanG (zero_k (SP11 L)) state sym 0 r7 r9)) 47) =
      Some (pCMP 8 6)).
  { rewrite (ScanG_mem (zero_k (SP11 L)) state sym 0 r7 r9).
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    rewrite (SI_code L state head H 47 ltac:(lia)). reflexivity. }
  eapply zero_k_cmp_step.
  - apply (SP11_pc L state head H Hf).
  - reflexivity.
  - rewrite (ScanG_mem (zero_k (SP11 L)) state sym 0 r7 r9).
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L). reflexivity.
  - apply (SP11_reg_eq_ScanG L state head sym r7 r9 H Hf Hsym H7 H9).
  - rewrite (ScanG_halted (zero_k (SP11 L)) state sym 0 r7 r9).
    apply (SP11_halted L state head H).
  - rewrite (ScanG_out (zero_k (SP11 L)) state sym 0 r7 r9).
    rewrite (zero_k_out (SP11 L)), (SP11_out L). reflexivity.
  - exact Hdec.
Qed.

Lemma lp_run_S_eq_of_step :
  forall n X Y,
    lp_halted X = false -> lp_halted Y = false ->
    lp_step X = lp_step Y -> lp_run (S n) X = lp_run (S n) Y.
Proof.
  intros n X Y Hx Hy Hs.
  rewrite (lp_run_succ n X Hx), (lp_run_succ n Y Hy), Hs.
  reflexivity.
Qed.

Lemma SP11_run_eq_ScanG :
  forall n L state head sym r7 r9,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    r7 = lget_regN (lp_reg (SP11 L)) 7 ->
    r9 = lget_regN (lp_reg (SP11 L)) 9 ->
    lp_run (S n) (SP11 L) =
      lp_run (S n) (ScanG (zero_k (SP11 L)) state sym 0 r7 r9).
Proof.
  intros. apply lp_run_S_eq_of_step.
  - apply (SP11_halted L state head H).
  - apply (ScanG_halted (zero_k (SP11 L)) state sym 0 r7 r9).
  - apply (SP11_step_eq_ScanG L state head sym r7 r9 H H0 H1 H2 H3).
Qed.

Lemma tape_addr_lt_two32 :
  forall head, head < 256 -> tape_lo + head < 2 ^ 32.
Proof.
  intros head Hh.
  apply Nat.lt_le_trans with (m := 4096 + 256).
  - unfold tape_lo. apply Nat.add_lt_mono_l. exact Hh.
  - apply Nat.le_trans with (m := 2 ^ 13).
    + apply Nat.leb_le. vm_compute. reflexivity.
    + apply Nat.pow_le_mono_r; lia.
Qed.

Lemma SP11_regN3_tape :
  forall L state head,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg (SP11 L)) 3 = N.of_nat (tape_lo + head).
Proof.
  intros. rewrite (SP11_regN3 L state head H H0).
  apply mod32N_add_nat. apply tape_addr_lt_two32.
  apply (SI_head_bound L state head H).
Qed.

Lemma SP11_prelude_frame :
  forall L state head,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    PreludeFrameInv (zero_k (SP11 L)) head.
Proof.
  intros. unfold PreludeFrameInv.
  split.
  - rewrite (zero_k_regN (SP11 L) 2). apply (SP11_regN2 L state head H H0).
  - split.
    + rewrite (zero_k_regN (SP11 L) 3). apply (SP11_regN3_tape L state head H H0).
    + split.
      * rewrite (zero_k_regN (SP11 L) 0). rewrite (SP11_regN0_gen L).
        apply (SI_reg0 L state head H).
      * split.
        -- rewrite (zero_k_regN (SP11 L) 15). rewrite (SP11_regN15_gen L).
           apply (SI_reg15 L state head H).
        -- apply (SI_head_bound L state head H).
Qed.

Lemma body_setup :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 ->
    sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    ScanGInv (zero_k (SP11 L)) 0 /\
    PreludeFrameInv (zero_k (SP11 L)) head /\
    (forall i, i < 184 -> TableRowInv (lp_mem (zero_k (SP11 L))) i).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall.
  assert (HlenB : List.length (lp_reg (zero_k (SP11 L))) = 16).
  { rewrite (zero_k_len (SP11 L)). apply (SP11_len L state head H). }
  split.
  - unfold ScanGInv.
    split.
    + rewrite (zero_k_halted (SP11 L)). apply (SP11_halted L state head H).
    + split; [exact HlenB|].
      split.
      * rewrite (zero_k_mem (SP11 L)), (SP11_mem L). apply (SI_wf L state head H).
      * split.
        -- rewrite (zero_k_mem (SP11 L)), (SP11_mem L). apply (SI_code L state head H).
        -- split.
           ++ rewrite (zero_k_mem (SP11 L)), (SP11_mem L). apply (Hall 0); lia.
           ++ split.
              ** rewrite (zero_k_regN (SP11 L) 5). apply (SP11_regN5 L state head H Hf).
              ** split.
                 --- rewrite (zero_k_regN (SP11 L) 6). apply (SP11_regN6 L state head H Hf).
                 --- split.
                     +++ rewrite (zero_k_regN (SP11 L) 13). rewrite (SP11_regN13_gen L). exact H13.
                     +++ lia.
  - split.
    + apply (SP11_prelude_frame L state head H Hf).
    + intros i Hi. rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
      apply Hall. exact Hi.
Qed.

Lemma body_post_zero_k :
  forall L X, BodyPost (zero_k (SP11 L)) X -> BodyPost L X.
Proof.
  intros L X Hpost. unfold BodyPost in *.
  destruct Hpost as [Hpc [Hh [Hlen [Hcode [H11 [H13 [Hr0 Hr15]]]]]]].
  split; [exact Hpc|].
  split; [exact Hh|].
  split; [exact Hlen|].
  split; [exact Hcode|].
  split.
  - rewrite H11, (zero_k_regN (SP11 L) 11). rewrite (SP11_regN11_gen L). reflexivity.
  - split.
    + exact H13.
    + split; [exact Hr0|exact Hr15].
Qed.

Definition body_mem0 (L : LPState) (head j nh : nat) : MemP :=
  mem_set
    (mem_set
      (mem_set (lp_mem L) (tape_lo + head)
        (nan_mkwordN (N.of_nat (nth 2 (nth j fixture_table []) 0)) 10))
      101 (nan_mkwordN (N.of_nat nh) 10))
    100 (nan_mkwordN (N.of_nat (nth 4 (nth j fixture_table []) 0)) 10).

Lemma body_move0_halt0_run :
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
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 25)) L = X /\
      BodyPost L X /\
      lp_mem X = body_mem0 L head (8 * state + sym) (head - 1).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hpos Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1)).
  { apply (SG_WriteInv_move0 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hpos Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 25 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7 (DL2 (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move0_halt0_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hpos Hmove Hhalt). }
  exists (W7 (DL2 (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 25) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 25) with
      (S (9 * (8 * state) + 12 * sym + 24)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 24)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 24))
        with (9 * (8 * state) + 12 * sym + 25) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 25
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (W7 (DL2 (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_post B (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1) Hwrite).
    + apply (DL2_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DL2_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_full (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1) Hwrite).
    rewrite (DL2_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Lemma body_move0_halt1_run :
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
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPost L X /\
      lp_mem X = mem_set (body_mem0 L head (8 * state + sym) (head - 1)) 102 (nan_mkwordN 1%N 10).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hpos Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1)).
  { apply (SG_WriteInv_move0 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hpos Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3 (DL2 (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move0_halt1_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hpos Hmove Hhalt). }
  exists (WH3 (DL2 (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (WH3 (DL2 (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_post B (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1) Hwrite).
    + apply (DL2_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DL2_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_full (DL2 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head - 1) Hwrite).
    rewrite (DL2_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Lemma body_move1_halt0_run :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPost L X /\
      lp_mem X = body_mem0 L head (8 * state + sym) head.
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head).
  { apply (SG_WriteInv_move1 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7 (DM (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move1_halt0_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (W7 (DM (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (W7 (DM (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_post B (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head Hwrite).
    + apply (DM_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DM_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_full (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head Hwrite).
    rewrite (DM_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Lemma body_move1_halt1_run :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 1 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 29)) L = X /\
      BodyPost L X /\
      lp_mem X = mem_set (body_mem0 L head (8 * state + sym) head) 102 (nan_mkwordN 1%N 10).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head).
  { apply (SG_WriteInv_move1 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 29 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3 (DM (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move1_halt1_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (WH3 (DM (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 29) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 29) with
      (S (9 * (8 * state) + 12 * sym + 28)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 28)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 28))
        with (9 * (8 * state) + 12 * sym + 29) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 29
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (WH3 (DM (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_post B (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head Hwrite).
    + apply (DM_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DM_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_full (DM (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) head Hwrite).
    rewrite (DM_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Lemma body_move2_halt0_run :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 = 0 ->
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 27)) L = X /\
      BodyPost L X /\
      lp_mem X = body_mem0 L head (8 * state + sym) (head + 1).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1)).
  { apply (SG_WriteInv_move2 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 27 (ScanG B state sym (8 * state + sym) r7' r9') =
      W7 (DR4 (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move2_halt0_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (W7 (DR4 (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 27) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 27) with
      (S (9 * (8 * state) + 12 * sym + 26)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 26)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 26))
        with (9 * (8 * state) + 12 * sym + 27) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 27
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (W7 (DR4 (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (W7_body_post B (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1) Hwrite).
    + apply (DR4_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DR4_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (W7_mem_full (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1) Hwrite).
    rewrite (DR4_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Lemma body_move2_halt1_run :
  forall L state head sym,
    StepInv L state head ->
    word_payload (mem_get (lp_mem L) 102) = 0%N ->
    lget_regN (lp_reg L) 13 = 1%N ->
    state < 23 -> sym < 8 ->
    lget_regN (lp_reg (SP11 L)) 4 = N.of_nat sym ->
    (forall i, i < 184 -> TableRowInv (lp_mem L) i) ->
    nth 3 (nth (8 * state + sym) fixture_table []) 0 = 2 ->
    nth 5 (nth (8 * state + sym) fixture_table []) 0 <> 0 ->
    exists X,
      lp_run (11 + (9 * (8 * state) + 12 * sym + 29)) L = X /\
      BodyPost L X /\
      lp_mem X = mem_set (body_mem0 L head (8 * state + sym) (head + 1)) 102 (nan_mkwordN 1%N 10).
Proof.
  intros L state head sym H Hf H13 Hst Hsym Hload Hall Hmove Hhalt.
  set (B := zero_k (SP11 L)).
  set (r7 := lget_regN (lp_reg (zero_k (SP11 L))) 7).
  set (r9 := lget_regN (lp_reg (zero_k (SP11 L))) 9).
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
  assert (Hwrite : WriteInv (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1)).
  { apply (SG_WriteInv_move2 B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj Hmove). }
  assert (HA : ActionInv (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head).
  { apply (SG3_ActionInv B state sym (8 * state + sym) r7' r9' head
        Hinvj HBframe Hmatchj Hsymj). }
  assert (Hmacro : lp_run 29 (ScanG B state sym (8 * state + sym) r7' r9') =
      WH3 (DR4 (SG3 B state sym (8 * state + sym) r7' r9'))).
  { apply (ScanG_move2_halt1_run B state sym (8 * state + sym) r7' r9' head Hinvj HBframe Hmatchj Hsymj Hmove Hhalt). }
  exists (WH3 (DR4 (SG3 B state sym (8 * state + sym) r7' r9'))). split; [|split].
  - assert (Hrun11 : lp_run 11 L = SP11 L)
      by (apply (proj1 (step_prelude_run L state head H Hf))).
    rewrite (lp_run_add 11 (9 * (8 * state) + 12 * sym + 29) L).
    2: { rewrite Hrun11. apply (SP11_halted L state head H). }
    rewrite Hrun11.
    replace (9 * (8 * state) + 12 * sym + 29) with
      (S (9 * (8 * state) + 12 * sym + 28)) by lia.
    rewrite (SP11_run_eq_ScanG (9 * (8 * state) + 12 * sym + 28)
      L state head sym r7 r9 H Hf Hload).
    + fold B.
      replace (S (9 * (8 * state) + 12 * sym + 28))
        with (9 * (8 * state) + 12 * sym + 29) by lia.
      rewrite (lp_run_add (9 * (8 * state) + 12 * sym) 29
        (ScanG B state sym 0 r7 r9)).
      2: { rewrite Hrow.
           apply (ScanG_halted B state sym (8 * state + sym) r7' r9'). }
      rewrite Hrow. exact Hmacro.
    + unfold r7. rewrite (zero_k_regN (SP11 L) 7). reflexivity.
    + unfold r9. rewrite (zero_k_regN (SP11 L) 9). reflexivity.
  - apply (body_post_zero_k L (WH3 (DR4 (SG3 B state sym (8 * state + sym) r7' r9')))).
    apply (WH3_body_post B (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1) Hwrite).
    + apply (DR4_SG3_regN11 B state sym (8 * state + sym) r7' r9' Hinvj).
    + apply (DR4_SG3_regN13 B state sym (8 * state + sym) r7' r9' Hinvj).
  - rewrite (WH3_mem_full (DR4 (SG3 B state sym (8 * state + sym) r7' r9')) (8 * state + sym) (head + 1) Hwrite).
    rewrite (DR4_mem_full (SG3 B state sym (8 * state + sym) r7' r9') (8 * state + sym) head HA).
    rewrite (SG3_mem B state sym (8 * state + sym) r7' r9').
    unfold B.
    rewrite (zero_k_mem (SP11 L)), (SP11_mem L).
    unfold body_mem0. reflexivity.
Qed.

Print Assumptions body_move0_halt0_run.
Print Assumptions body_move0_halt1_run.
Print Assumptions body_move1_halt0_run.
Print Assumptions body_move1_halt1_run.
Print Assumptions body_move2_halt0_run.
Print Assumptions body_move2_halt1_run.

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
    apply (SP11_scan_safe L state head sym r7 r9
      (9 * (8 * state) + 12 * sym + 25) H Hf Hload Hr7 Hr9 ltac:(lia) Hscan).
Qed.

Print Assumptions body_move0_halt0_safe.
