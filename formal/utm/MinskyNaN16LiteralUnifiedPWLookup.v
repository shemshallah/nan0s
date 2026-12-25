(** * Arbitrary-width one-step right move then lookup-failure halt

    Generalizes the width-two class [p2s_start] to an arbitrary source
    state width [p >= 1].  The row [pwl_row p] starts from the all-false
    state of length [p], moves right and changes its next state to the
    marked word [pwl_next_word p] (leading [true], remaining bits
    false).  Starting at head 0 with boundary [R = 1], the first source
    step is a legal running right move; the second step looks up the
    marked state, misses, and halts by lookup failure.  The concrete
    width-two [p2s_start] is the [p = 2] instance. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskySourceEncoding
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteLookupFull MinskyLeftInfiniteClockRun
  MinskyNaN16Universality MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralUnifiedP1 MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2S MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition pwl_next_word (p : nat) : list bool :=
  match p with
  | 0 => []
  | S k => true :: repeat false k
  end.

Definition pwl_row (p : nat) : WideSourceRow :=
  {| wr_current := repeat false p;
     wr_read := false;
     wr_next := pwl_next_word p;
     wr_write := false;
     wr_right := true |}.

Definition pwl_rows (p : nat) : list WideSourceRow := [pwl_row p].

Lemma pwl_next_word_length :
  forall p, 1 <= p -> List.length (pwl_next_word p) = p.
Proof.
  intros p Hp. destruct p as [|k]; [lia|].
  cbn [pwl_next_word List.length]. rewrite pwr_repeat_length. reflexivity.
Qed.

Lemma pwl_rows_wellformed :
  forall p, 1 <= p -> Forall (wide_row_wellformed p) (pwl_rows p).
Proof.
  intros p Hp. unfold pwl_rows, pwl_row, wide_row_wellformed.
  constructor.
  - cbn [wr_current wr_next]. split.
    + apply pwr_repeat_length.
    + apply pwl_next_word_length. exact Hp.
  - constructor.
Qed.

Lemma pwl_rows_nonempty : forall p, pwl_rows p <> [].
Proof. intro p. discriminate. Qed.

Lemma pwl_row_match_false :
  forall p,
    wide_row_matches (pwl_row p) (repeat false p) false = true.
Proof.
  intro p. unfold wide_row_matches, pwl_row. cbn [wr_current wr_read].
  destruct (list_eq_dec Bool.bool_dec (repeat false p) (repeat false p))
    as [Heq|Hneq].
  - reflexivity.
  - exfalso. exact (Hneq eq_refl).
Qed.

Lemma pwl_lookup_false :
  forall p,
    wide_source_lookup (pwl_rows p) (repeat false p) false =
    Some (pwl_row p).
Proof.
  intro p.
  unfold wide_source_lookup, pwl_rows. cbn [find].
  rewrite pwl_row_match_false. reflexivity.
Qed.

Lemma pwl_lookup_marked_none :
  forall p, 1 <= p ->
    wide_source_lookup (pwl_rows p) (pwl_next_word p) false = None.
Proof.
  intros p Hp.
  assert (Hmatch : wide_row_matches (pwl_row p) (pwl_next_word p) false = false).
  { unfold wide_row_matches, pwl_row. cbn [wr_current wr_read].
    destruct p as [|k]; [lia|].
    destruct (list_eq_dec Bool.bool_dec (repeat false (S k))
      (pwl_next_word (S k))) as [Heq|Hneq].
    - exfalso. cbn [pwl_next_word repeat] in Heq. discriminate Heq.
    - reflexivity. }
  unfold wide_source_lookup, pwl_rows. cbn [find].
  rewrite Hmatch. reflexivity.
Qed.

Definition pwl_start (p : nat) : LeftInfiniteConfig :=
  {| lic_state := repeat false p;
     lic_head := 0%Z;
     lic_tape := fun _ : Z => false;
     lic_R := 1%Z;
     lic_halted := false |}.

Lemma pwl_start_state_length :
  forall p, List.length (lic_state (pwl_start p)) = p.
Proof.
  intro p. unfold pwl_start. cbn [lic_state]. apply pwr_repeat_length.
Qed.

Lemma pwl_start_left_infinite_ok :
  forall p, left_infinite_ok (pwl_start p).
Proof.
  intro p. unfold left_infinite_ok, pwl_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma pwl_first_lookup :
  forall p,
    wide_source_lookup (pwl_rows p)
      (lic_state (pwl_start p))
      (lic_tape (pwl_start p) (lic_head (pwl_start p))) =
    Some (pwl_row p).
Proof.
  intro p. unfold pwl_start. cbn. apply pwl_lookup_false.
Qed.

Lemma pwl_first_not_blocked :
  forall p,
    left_infinite_right_blocked (pwl_start p) (pwl_row p) = false.
Proof.
  intro p. unfold left_infinite_right_blocked, pwl_start, pwl_row.
  cbn. reflexivity.
Qed.

Lemma pwl_after_first_tape_false :
  forall p,
    lic_tape (left_infinite_step (pwl_rows p) (pwl_start p))
      (lic_head (left_infinite_step (pwl_rows p) (pwl_start p))) = false.
Proof.
  intro p.
  pose proof (left_infinite_step_running_fields (pwl_rows p)
    (pwl_start p) (pwl_row p)
    eq_refl (pwl_first_lookup p) (pwl_first_not_blocked p))
    as [Hs [Hh [Ht [HR Hhalt]]]].
  rewrite Ht, Hh.
  unfold pwl_start, pwl_row, source_write_at. cbn. reflexivity.
Qed.

Lemma pwl_step_halted :
  forall p, 1 <= p ->
    lic_halted (left_infinite_run 2 (pwl_rows p) (pwl_start p)) = true.
Proof.
  intros p Hp.
  change (lic_halted
    (left_infinite_step (pwl_rows p)
      (left_infinite_step (pwl_rows p) (pwl_start p))) = true).
  pose proof (left_infinite_step_running_fields (pwl_rows p)
    (pwl_start p) (pwl_row p)
    eq_refl (pwl_first_lookup p) (pwl_first_not_blocked p))
    as [Hs [Hh [Ht [HR Hhalt]]]].
  assert (Hstate1 : lic_state
      (left_infinite_step (pwl_rows p) (pwl_start p)) = pwl_next_word p).
  { rewrite Hs. reflexivity. }
  assert (Hhalt1 : lic_halted
      (left_infinite_step (pwl_rows p) (pwl_start p)) = false)
    by exact Hhalt.
  assert (Hlookup1 : wide_source_lookup (pwl_rows p)
      (lic_state (left_infinite_step (pwl_rows p) (pwl_start p)))
      (lic_tape (left_infinite_step (pwl_rows p) (pwl_start p))
        (lic_head (left_infinite_step (pwl_rows p) (pwl_start p))))) = None).
  { rewrite Hstate1, pwl_after_first_tape_false.
    apply pwl_lookup_marked_none. exact Hp. }
  destruct (left_infinite_step_lookup_none_fields (pwl_rows p)
    (left_infinite_step (pwl_rows p) (pwl_start p)) Hhalt1 Hlookup1)
    as [_ [_ [_ [_ Hhalt2]]]].
  exact Hhalt2.
Qed.

Theorem pwl_source_halting :
  forall p, 1 <= p ->
    left_infinite_eventually_halts (pwl_rows p) (pwl_start p).
Proof.
  intros p Hp. exists 2. apply pwl_step_halted. exact Hp.
Qed.

Lemma pwl_rows_2_eq : pwl_rows 2 = p2_rows.
Proof. reflexivity. Qed.

Lemma pwl_start_2_eq : pwl_start 2 = p2s_start.
Proof. reflexivity. Qed.

Definition pwl_clock (p : nat) : nat :=
  lic_forward_clock (pwl_rows p) 2 (-7)%Z (pwl_start p).

Lemma pwl_native_halted_of_clock :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    c_halted (run Kw
      (lic_native_init (pwl_rows p) (pwl_start p) Kw)) = true.
Proof.
  intros p Kw Hp HKw Hge.
  pose proof (lic_forward_clock_run 2 p
    (lic_head (pwl_start p) - Z.of_nat Kw - 2)%Z
    (pwl_start p) (pwl_rows p)
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p)
    (pwl_start_left_infinite_ok p)
    (lic_left_ok_window Kw 2 (pwl_start p) Hge
      (pwl_start_left_infinite_ok p))
    (pwl_step_halted p Hp)) as Hrun.
  assert (Hclock : lic_forward_clock (pwl_rows p) 2
      (lic_head (pwl_start p) - Z.of_nat Kw - 2)%Z
      (pwl_start p) = Kw).
  { rewrite (lic_forward_clock_lo_ind (pwl_rows p) 2
      (lic_head (pwl_start p) - Z.of_nat Kw - 2)%Z (-7)%Z
      (pwl_start p)).
    symmetry. exact HKw. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_pwl_family :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_small_window_halting (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge Hlt.
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwl_native_halted_of_clock; assumption.
Qed.

Theorem lic_head_window_halting_pwl_family :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_head_window_halting (pwl_rows p) (pwl_start p).
Proof.
  intros p Kw Hp HKw Hge Hlt.
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - reflexivity.
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwl_native_halted_of_clock; assumption.
Qed.

Theorem pwl_image_halting_of_clock :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (m' <= Kw')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      (Kw' + m' + 1 < tn)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init (pwl_rows p)
              (pwl_start p) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init (pwl_rows p)
          (pwl_start p) Kw') 0)) = true.
Proof.
  intros p Kw Hp HKw Hge Hlt.
  apply (image_halting_of_native_halt p (pwl_rows p) (pwl_start p)
    Kw Kw (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p)
    (pwl_start_left_infinite_ok p) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwl_native_halted_of_clock; assumption.
Qed.

Theorem pwl_head_window_image_halting_of_clock :
  forall p Kw,
    1 <= p ->
    Kw = pwl_clock p ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init (pwl_rows p)
              (pwl_start p) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m'
          (nan16_vm_of_addr Kw'
            (embed_config (lic_native_init (pwl_rows p)
              (pwl_start p) Kw') 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init (pwl_rows p)
          (pwl_start p) Kw') 0)) = true.
Proof.
  intros p Kw Hp HKw Hge Hlt.
  apply (head_window_image_halting_of_native_halt p (pwl_rows p)
    (pwl_start p) Kw Kw (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p)
    (pwl_start_left_infinite_ok p) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply pwl_native_halted_of_clock; assumption.
Qed.

Print Assumptions pwl_next_word_length.
Print Assumptions pwl_rows_wellformed.
Print Assumptions pwl_row_match_false.
Print Assumptions pwl_lookup_false.
Print Assumptions pwl_lookup_marked_none.
Print Assumptions pwl_start_state_length.
Print Assumptions pwl_start_left_infinite_ok.
Print Assumptions pwl_after_first_tape_false.
Print Assumptions pwl_step_halted.
Print Assumptions pwl_source_halting.
Print Assumptions pwl_rows_2_eq.
Print Assumptions pwl_start_2_eq.
Print Assumptions pwl_native_halted_of_clock.
Print Assumptions lic_small_window_halting_pwl_family.
Print Assumptions lic_head_window_halting_pwl_family.
Print Assumptions pwl_image_halting_of_clock.
Print Assumptions pwl_head_window_image_halting_of_clock.
