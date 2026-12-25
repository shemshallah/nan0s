(** * Arbitrary-width repeated-right boundary family

    Generalizes the width-two and width-three self-loop boundary
    classes to an arbitrary source-state width [p].  The row
    [pwr_row p] has all-false current and next states of length [p],
    writes [false], and moves right.  Starting at head 0 with boundary
    [R], [pwr_start_R p R] takes [R] legal right moves and halts
    blocked at head [R] on the next step.  The all-false tape invariant
    is uniform in [p], so every width and every right boundary admits a
    conditional clocked small-window/head-window/literal-image
    certificate. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskySourceEncoding
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteLookupFull MinskyLeftInfiniteClockRun
  MinskyNaN16Universality MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition pwr_row (p : nat) : WideSourceRow :=
  {| wr_current := repeat false p;
     wr_read := false;
     wr_next := repeat false p;
     wr_write := false;
     wr_right := true |}.

Definition pwr_rows (p : nat) : list WideSourceRow := [pwr_row p].

Lemma pwr_repeat_length :
  forall p, List.length (repeat false p) = p.
Proof.
  intro p. induction p as [|p IH]; simpl; [reflexivity|].
  rewrite IH. reflexivity.
Qed.

Lemma pwr_rows_wellformed :
  forall p, Forall (wide_row_wellformed p) (pwr_rows p).
Proof.
  intro p. unfold pwr_rows, pwr_row, wide_row_wellformed.
  constructor.
  - cbn [wr_current wr_next]. split; apply pwr_repeat_length.
  - constructor.
Qed.

Lemma pwr_rows_nonempty : forall p, pwr_rows p <> [].
Proof. intro p. discriminate. Qed.

Lemma pwr_row_match_false :
  forall p,
    wide_row_matches (pwr_row p) (repeat false p) false = true.
Proof.
  intro p. unfold wide_row_matches, pwr_row. cbn [wr_current wr_read].
  destruct (list_eq_dec Bool.bool_dec (repeat false p) (repeat false p))
    as [Heq|Hneq].
  - reflexivity.
  - exfalso. exact (Hneq eq_refl).
Qed.

Lemma pwr_lookup_false :
  forall p,
    wide_source_lookup (pwr_rows p) (repeat false p) false =
    Some (pwr_row p).
Proof.
  intro p.
  unfold wide_source_lookup, pwr_rows. cbn [find].
  rewrite pwr_row_match_false. reflexivity.
Qed.

Definition pwr_shift_cfg (p h R : nat) : LeftInfiniteConfig :=
  {| lic_state := repeat false p;
     lic_head := Z.of_nat h;
     lic_tape := fun _ : Z => false;
     lic_R := Z.of_nat R;
     lic_halted := false |}.

Definition pwr_start_R (p R : nat) : LeftInfiniteConfig :=
  pwr_shift_cfg p 0 R.

Definition pwr_cfg_rel (p h R : nat) (c : LeftInfiniteConfig) : Prop :=
  lic_state c = repeat false p /\
  lic_head c = Z.of_nat h /\
  lic_R c = Z.of_nat R /\
  lic_halted c = false /\
  forall z, lic_tape c z = false.

Lemma pwr_rel_lookup :
  forall p h R c,
    pwr_cfg_rel p h R c ->
    wide_source_lookup (pwr_rows p) (lic_state c) (lic_tape c (lic_head c)) =
    Some (pwr_row p).
Proof.
  intros p h R c [Hs [Hh [HR [Hhalt Ht]]]].
  rewrite Hs, (Ht (lic_head c)). apply pwr_lookup_false.
Qed.

Lemma pwr_rel_step_lt :
  forall p h R c,
    h < R ->
    pwr_cfg_rel p h R c ->
    pwr_cfg_rel p (S h) R (left_infinite_step (pwr_rows p) c).
Proof.
  intros p h R c Hlt Hrel.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hs [Hh [HR [Hhalt Ht]]]].
  pose proof (pwr_rel_lookup p h R c HrelKeep) as Hlook.
  assert (Hblocked : left_infinite_right_blocked c (pwr_row p) = false).
  { unfold left_infinite_right_blocked. cbn [wr_right pwr_row].
    rewrite Hh, HR.
    assert (HZ : (Z.of_nat h < Z.of_nat R)%Z) by
      (apply Nat2Z.inj_lt; exact Hlt).
    assert (Hneq : (Z.of_nat h <> Z.of_nat R)%Z) by lia.
    apply Z.eqb_neq in Hneq. rewrite Hneq. reflexivity. }
  destruct (left_infinite_step_running_fields (pwr_rows p) c (pwr_row p)
    Hhalt Hlook Hblocked) as [Hs' [Hh' [Ht' [HR' Hhalt']]]].
  split; [exact Hs'|].
  split.
  - rewrite Hh', Hh. cbn [wr_right pwr_row].
    rewrite Nat2Z.inj_succ. reflexivity.
  - split.
    + rewrite HR'. exact HR.
    + split; [exact Hhalt'|].
      intros z. rewrite Ht'. cbn [wr_write pwr_row].
      unfold source_write_at. rewrite (Ht z).
      destruct (Z.eqb z (lic_head c)); reflexivity.
Qed.

Lemma pwr_rel_step_end :
  forall p h c,
    pwr_cfg_rel p h h c ->
    lic_halted (left_infinite_step (pwr_rows p) c) = true.
Proof.
  intros p h c Hrel.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hs [Hh [HR [Hhalt Ht]]]].
  pose proof (pwr_rel_lookup p h h c HrelKeep) as Hlook.
  apply (left_infinite_step_right_blocked_halts (pwr_rows p) c (pwr_row p)
    Hhalt Hlook).
  - reflexivity.
  - rewrite Hh, HR. reflexivity.
Qed.

Lemma pwr_rel_run_halted :
  forall p d h R c,
    h + d = R ->
    pwr_cfg_rel p h R c ->
    lic_halted (left_infinite_run (S d) (pwr_rows p) c) = true.
Proof.
  intros p d. induction d as [|d IH]; intros h R c Heq Hrel.
  - assert (HhR : R = h) by lia.
    rewrite HhR in Hrel.
    cbn [left_infinite_run].
    apply (pwr_rel_step_end p h c). exact Hrel.
  - assert (Hlt : h < R) by lia.
    cbn [left_infinite_run].
    eapply IH with (h := S h) (R := R).
    + lia.
    + apply pwr_rel_step_lt; assumption.
Qed.

Lemma pwr_start_R_state_length :
  forall p R, List.length (lic_state (pwr_start_R p R)) = p.
Proof.
  intros p R. unfold pwr_start_R, pwr_shift_cfg. cbn [lic_state].
  apply pwr_repeat_length.
Qed.

Lemma pwr_start_R_left_infinite_ok :
  forall p R, left_infinite_ok (pwr_start_R p R).
Proof.
  intros p R. unfold left_infinite_ok, pwr_start_R, pwr_shift_cfg. cbn.
  pose proof (Nat2Z.is_nonneg R) as HR.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma pwr_start_R_rel :
  forall p R, pwr_cfg_rel p 0 R (pwr_start_R p R).
Proof.
  intros p R. unfold pwr_cfg_rel, pwr_start_R, pwr_shift_cfg.
  repeat split; try reflexivity.
Qed.

Lemma pwr_start_R_run_halted :
  forall p R,
    lic_halted (left_infinite_run (S R) (pwr_rows p) (pwr_start_R p R)) = true.
Proof.
  intros p R.
  apply (pwr_rel_run_halted p R 0 R (pwr_start_R p R)).
  - lia.
  - apply pwr_start_R_rel.
Qed.

Theorem pwr_R_eventually_halts :
  forall p R,
    left_infinite_eventually_halts (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R. exists (S R). apply pwr_start_R_run_halted.
Qed.

Lemma pwr_start_R_2_3_eq :
  p2r_start = pwr_start_R 2 3.
Proof. reflexivity. Qed.

Lemma pwr_start_R_3_2_eq :
  p3r_start = pwr_start_R 3 2.
Proof. reflexivity. Qed.

Definition pwr_R_clock (p R : nat) : nat :=
  lic_forward_clock (pwr_rows p) (S R) (-7)%Z (pwr_start_R p R).

Lemma pwr_R_native_halted_of_clock :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    c_halted (run Kw
      (lic_native_init (pwr_rows p) (pwr_start_R p R) Kw)) = true.
Proof.
  intros p R Kw HKw Hge.
  pose proof (lic_forward_clock_run (S R) p
    (lic_head (pwr_start_R p R) - Z.of_nat Kw - 2)%Z
    (pwr_start_R p R) (pwr_rows p)
    (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R)
    (pwr_start_R_left_infinite_ok p R)
    (lic_left_ok_window Kw (S R) (pwr_start_R p R) Hge
      (pwr_start_R_left_infinite_ok p R))
    (pwr_start_R_run_halted p R)) as Hrun.
  assert (Hclock : lic_forward_clock (pwr_rows p) (S R)
      (lic_head (pwr_start_R p R) - Z.of_nat Kw - 2)%Z
      (pwr_start_R p R) = Kw).
  { rewrite (lic_forward_clock_lo_ind (pwr_rows p) (S R)
      (lic_head (pwr_start_R p R) - Z.of_nat Kw - 2)%Z (-7)%Z
      (pwr_start_R p R)).
    symmetry. exact HKw. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_pwr_family :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    lic_small_window_halting (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge Hlt.
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwr_R_native_halted_of_clock; assumption.
Qed.

Theorem lic_head_window_halting_pwr_family :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    lic_head_window_halting (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R Kw HKw Hge Hlt.
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - reflexivity.
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwr_R_native_halted_of_clock; assumption.
Qed.

Theorem pwr_R_image_halting_of_clock :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (m' <= Kw')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      (Kw' + m' + 1 < tn)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init (pwr_rows p)
              (pwr_start_R p R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init (pwr_rows p)
          (pwr_start_R p R) Kw') 0)) = true.
Proof.
  intros p R Kw HKw Hge Hlt.
  apply (image_halting_of_native_halt p (pwr_rows p) (pwr_start_R p R)
    Kw Kw (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R)
    (pwr_start_R_left_infinite_ok p R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwr_R_native_halted_of_clock; assumption.
Qed.

Theorem pwr_R_head_window_image_halting_of_clock :
  forall p R Kw,
    Kw = pwr_R_clock p R ->
    S R <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init (pwr_rows p)
              (pwr_start_R p R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m'
          (nan16_vm_of_addr Kw'
            (embed_config (lic_native_init (pwr_rows p)
              (pwr_start_R p R) Kw') 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init (pwr_rows p)
          (pwr_start_R p R) Kw') 0)) = true.
Proof.
  intros p R Kw HKw Hge Hlt.
  apply (head_window_image_halting_of_native_halt p (pwr_rows p)
    (pwr_start_R p R) Kw Kw (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R)
    (pwr_start_R_left_infinite_ok p R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwr_R_native_halted_of_clock; assumption.
Qed.

Print Assumptions pwr_repeat_length.
Print Assumptions pwr_rows_wellformed.
Print Assumptions pwr_row_match_false.
Print Assumptions pwr_lookup_false.
Print Assumptions pwr_rel_lookup.
Print Assumptions pwr_rel_step_lt.
Print Assumptions pwr_rel_step_end.
Print Assumptions pwr_rel_run_halted.
Print Assumptions pwr_start_R_state_length.
Print Assumptions pwr_start_R_left_infinite_ok.
Print Assumptions pwr_start_R_rel.
Print Assumptions pwr_start_R_run_halted.
Print Assumptions pwr_R_eventually_halts.
Print Assumptions pwr_start_R_2_3_eq.
Print Assumptions pwr_start_R_3_2_eq.
Print Assumptions pwr_R_native_halted_of_clock.
Print Assumptions lic_small_window_halting_pwr_family.
Print Assumptions lic_head_window_halting_pwr_family.
Print Assumptions pwr_R_image_halting_of_clock.
Print Assumptions pwr_R_head_window_image_halting_of_clock.
