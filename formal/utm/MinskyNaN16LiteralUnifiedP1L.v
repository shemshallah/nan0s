(** * A left-moving source family halting by lookup failure

    The single-row program [p1l_rows] matches state [false] with a left
    move and transitions to state [true], which no row recognises.  On
    a blank tape and starting at head 0, the first source step moves the
    head to [-1] and the second step halts by lookup failure.  This
    holds for every right boundary [R].  The concrete [R = 0] instance
    has a verified 32-bit forward clock, yielding small-window,
    head-window and literal-image halting witnesses. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskySourceEncoding
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p1l_row : WideSourceRow :=
  {| wr_current := [false];
     wr_read := false;
     wr_next := [true];
     wr_write := false;
     wr_right := false |}.

Definition p1l_rows : list WideSourceRow := [p1l_row].

Lemma p1l_rows_wellformed :
  Forall (wide_row_wellformed 1) p1l_rows.
Proof.
  unfold p1l_rows, p1l_row, wide_row_wellformed.
  repeat constructor; cbn; split; reflexivity.
Qed.

Lemma p1l_rows_nonempty : p1l_rows <> [].
Proof. discriminate. Qed.

Definition p1l_start_R (R : nat) : LeftInfiniteConfig :=
  {| lic_state := [false];
     lic_head := 0%Z;
     lic_tape := fun _ : Z => false;
     lic_R := Z.of_nat R;
     lic_halted := false |}.

Definition p1l_start : LeftInfiniteConfig := p1l_start_R 0.

Lemma p1l_R_state_length :
  forall R, List.length (lic_state (p1l_start_R R)) = 1.
Proof. reflexivity. Qed.

Lemma p1l_R_left_infinite_ok :
  forall R, left_infinite_ok (p1l_start_R R).
Proof.
  intro R. unfold left_infinite_ok, p1l_start_R. cbn.
  pose proof (Nat2Z.is_nonneg R) as HR.
  split; [lia|].
  intros z Hz. reflexivity.
Qed.

Lemma p1l_R_step_halted :
  forall R,
    lic_halted (left_infinite_run 2 p1l_rows (p1l_start_R R)) = true.
Proof. intro R. vm_compute. reflexivity. Qed.

Theorem p1l_R_eventually_halts :
  forall R,
    left_infinite_eventually_halts p1l_rows (p1l_start_R R).
Proof.
  intro R. exists 2. apply p1l_R_step_halted.
Qed.

Definition p1l_R_clock (R : nat) : nat :=
  lic_forward_clock p1l_rows 2 (-7)%Z (p1l_start_R R).

Lemma p1l_R_native_halted_of_clock :
  forall R Kw,
    Kw = p1l_R_clock R ->
    2 <= Kw ->
    c_halted (run Kw
      (lic_native_init p1l_rows (p1l_start_R R) Kw)) = true.
Proof.
  intros R Kw HKw Hge.
  pose proof (lic_forward_clock_run 2 1
    (lic_head (p1l_start_R R) - Z.of_nat Kw - 2)%Z
    (p1l_start_R R) p1l_rows
    p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length R)
    (p1l_R_left_infinite_ok R)
    (lic_left_ok_window Kw 2 (p1l_start_R R) Hge
      (p1l_R_left_infinite_ok R))
    (p1l_R_step_halted R)) as Hrun.
  assert (Hclock : lic_forward_clock p1l_rows 2
      (lic_head (p1l_start_R R) - Z.of_nat Kw - 2)%Z
      (p1l_start_R R) = Kw).
  { rewrite (lic_forward_clock_lo_ind p1l_rows 2
      (lic_head (p1l_start_R R) - Z.of_nat Kw - 2)%Z (-7)%Z
      (p1l_start_R R)).
    symmetry. exact HKw. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1l_family :
  forall R Kw,
    Kw = p1l_R_clock R ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_small_window_halting p1l_rows (p1l_start_R R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1l_R_native_halted_of_clock; assumption.
Qed.

Theorem lic_head_window_halting_p1l_family :
  forall R Kw,
    Kw = p1l_R_clock R ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_head_window_halting p1l_rows (p1l_start_R R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - reflexivity.
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1l_R_native_halted_of_clock; assumption.
Qed.

(** ** Concrete [R = 0] instance *)

Definition p1l_native_m : nat := p1l_R_clock 0.

Lemma p1l_native_m_ge2 : 2 <= p1l_native_m.
Proof.
  unfold p1l_native_m, p1l_R_clock, p1l_start_R.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1l_native_m_lt : p1l_native_m < 2 ^ 32.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 20).
  - unfold p1l_native_m, p1l_R_clock, p1l_start_R.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p1l_native_halted :
  c_halted (run p1l_native_m
    (lic_native_init p1l_rows p1l_start p1l_native_m)) = true.
Proof.
  apply (p1l_R_native_halted_of_clock 0 p1l_native_m).
  - reflexivity.
  - exact p1l_native_m_ge2.
Qed.

Theorem lic_small_window_halting_p1l :
  lic_small_window_halting p1l_rows p1l_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p1l_native_m) (m := p1l_native_m).
  - pose proof p1l_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1l_native_m_lt.
  - exact p1l_native_halted.
Qed.

Theorem lic_head_window_halting_p1l :
  lic_head_window_halting p1l_rows p1l_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p1l_native_m) (m := p1l_native_m).
  - reflexivity.
  - pose proof p1l_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1l_native_m_lt.
  - exact p1l_native_halted.
Qed.

Theorem p1l_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1l_rows p1l_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1l_rows p1l_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 1 p1l_rows p1l_start
    p1l_native_m p1l_native_m
    p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length 0)
    (p1l_R_left_infinite_ok 0) eq_refl).
  - pose proof p1l_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1l_native_m_lt.
  - exact p1l_native_halted.
Qed.

Theorem p1l_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1l_rows p1l_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p1l_rows p1l_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1l_rows p1l_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 1 p1l_rows p1l_start
    p1l_native_m p1l_native_m
    p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length 0)
    (p1l_R_left_infinite_ok 0) eq_refl).
  - pose proof p1l_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p1l_native_m_lt.
  - exact p1l_native_halted.
Qed.

Theorem p1l_R_image_halting_of_clock :
  forall R Kw,
    Kw = p1l_R_clock R ->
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
            (embed_config (lic_native_init p1l_rows
              (p1l_start_R R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init p1l_rows
          (p1l_start_R R) Kw') 0)) = true.
Proof.
  intros R Kw HKw Hge Hlt.
  apply (image_halting_of_native_halt 1 p1l_rows (p1l_start_R R)
    Kw Kw p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length R) (p1l_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1l_R_native_halted_of_clock; assumption.
Qed.

Theorem p1l_R_head_window_image_halting_of_clock :
  forall R Kw,
    Kw = p1l_R_clock R ->
    2 <= Kw ->
    Kw < 2 ^ 32 ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init p1l_rows
              (p1l_start_R R) Kw') 0)
            Kw' m' Kw')
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m'
          (nan16_vm_of_addr Kw'
            (embed_config (lic_native_init p1l_rows
              (p1l_start_R R) Kw') 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init p1l_rows
          (p1l_start_R R) Kw') 0)) = true.
Proof.
  intros R Kw HKw Hge Hlt.
  apply (head_window_image_halting_of_native_halt 1 p1l_rows
    (p1l_start_R R) Kw Kw p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length R) (p1l_R_left_infinite_ok R) eq_refl).
  - pose proof Hge. lia.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1l_R_native_halted_of_clock; assumption.
Qed.

Print Assumptions p1l_R_step_halted.
Print Assumptions p1l_R_eventually_halts.
Print Assumptions p1l_R_native_halted_of_clock.
Print Assumptions lic_small_window_halting_p1l_family.
Print Assumptions lic_head_window_halting_p1l_family.
Print Assumptions p1l_R_image_halting_of_clock.
Print Assumptions p1l_R_head_window_image_halting_of_clock.
Print Assumptions p1l_native_m_ge2.
Print Assumptions p1l_native_m_lt.
Print Assumptions p1l_native_halted.
Print Assumptions lic_small_window_halting_p1l.
Print Assumptions lic_head_window_halting_p1l.
Print Assumptions p1l_image_halting.
Print Assumptions p1l_head_window_image_halting.
