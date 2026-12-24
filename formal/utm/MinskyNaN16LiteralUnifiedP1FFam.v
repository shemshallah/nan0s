(** * Parameterized lookup-failure source family

    Keeping the source state [false] and tape bit [true] under the head
    makes [p1r_rows] fail to match regardless of the right boundary [R].
    Thus [p1f_shift_start R] halts on the first source step for every
    [R], and the generic clock-bound packaging yields small-window and
    head-window witnesses whenever the forward clock fits in 32 bits. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskySourceEncoding
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1R MinskyNaN16LiteralUnifiedP1F
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p1f_shift_start (R : nat) : LeftInfiniteConfig :=
  {| lic_state := [false];
     lic_head := 0%Z;
     lic_tape := fun z : Z => Z.eqb z 0;
     lic_R := Z.of_nat R;
     lic_halted := false |}.

Lemma p1f_shift_state_length :
  forall R, List.length (lic_state (p1f_shift_start R)) = 1.
Proof. reflexivity. Qed.

Lemma p1f_shift_left_infinite_ok :
  forall R, left_infinite_ok (p1f_shift_start R).
Proof.
  intro R. unfold left_infinite_ok, p1f_shift_start. cbn.
  pose proof (Nat2Z.is_nonneg R) as HR.
  split.
  - lia.
  - intros z Hz.
    destruct (Z.eqb z 0) eqn:E.
    + apply Z.eqb_eq in E. lia.
    + reflexivity.
Qed.

Lemma p1f_shift_lookup_none :
  wide_source_lookup p1r_rows [false] true = None.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_shift_step_halted :
  forall R,
    lic_halted (left_infinite_run 1 p1r_rows (p1f_shift_start R)) = true.
Proof.
  intro R. cbn [left_infinite_run].
  apply (left_infinite_step_lookup_none p1r_rows (p1f_shift_start R)).
  - reflexivity.
  - change (wide_source_lookup p1r_rows [false] true = None).
    exact p1f_shift_lookup_none.
Qed.

Theorem p1f_R_eventually_halts :
  forall R,
    left_infinite_eventually_halts p1r_rows (p1f_shift_start R).
Proof.
  intro R. exists 1. apply p1f_shift_step_halted.
Qed.

Definition p1f_R_clock (R : nat) : nat :=
  lic_forward_clock p1r_rows 1 (-7)%Z (p1f_shift_start R).

Lemma p1f_R_native_halted_of_clock :
  forall R Kw,
    Kw = p1f_R_clock R ->
    1 <= Kw ->
    c_halted (run Kw
      (lic_native_init p1r_rows (p1f_shift_start R) Kw)) = true.
Proof.
  intros R Kw HKw Hge.
  pose proof (lic_forward_clock_run 1 1
    (lic_head (p1f_shift_start R) - Z.of_nat Kw - 2)%Z
    (p1f_shift_start R) p1r_rows
    p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R)
    (p1f_shift_left_infinite_ok R)
    (lic_left_ok_window Kw 1 (p1f_shift_start R) Hge
      (p1f_shift_left_infinite_ok R))
    (p1f_shift_step_halted R)) as Hrun.
  assert (Hclock : lic_forward_clock p1r_rows 1
      (lic_head (p1f_shift_start R) - Z.of_nat Kw - 2)%Z
      (p1f_shift_start R) = Kw).
  { rewrite (lic_forward_clock_lo_ind p1r_rows 1
      (lic_head (p1f_shift_start R) - Z.of_nat Kw - 2)%Z (-7)%Z
      (p1f_shift_start R)).
    symmetry. exact HKw. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1f_family :
  forall R Kw,
    Kw = p1f_R_clock R ->
    1 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_small_window_halting p1r_rows (p1f_shift_start R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - exact Hge.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1f_R_native_halted_of_clock; assumption.
Qed.

Theorem lic_head_window_halting_p1f_family :
  forall R Kw,
    Kw = p1f_R_clock R ->
    1 <= Kw ->
    Kw < 2 ^ 32 ->
    lic_head_window_halting p1r_rows (p1f_shift_start R).
Proof.
  intros R Kw HKw Hge Hlt.
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := Kw).
  - reflexivity.
  - exact Hge.
  - apply Nat.le_refl.
  - exact Hlt.
  - apply p1f_R_native_halted_of_clock; assumption.
Qed.

Lemma p1f_R_clock_pos :
  forall R, 1 <= p1f_R_clock R.
Proof.
  intro R.
  apply Nat.leb_le.
  unfold p1f_R_clock, p1f_shift_start.
  vm_compute. reflexivity.
Qed.

Lemma p1f_R_clock_lt20 :
  forall R, p1f_R_clock R < 2 ^ 20.
Proof.
  intro R.
  apply Nat.ltb_lt.
  unfold p1f_R_clock, p1f_shift_start.
  vm_compute. reflexivity.
Qed.

Lemma p1f_R_clock_bound :
  forall R, p1f_R_clock R < 2 ^ 32.
Proof.
  intro R.
  eapply Nat.lt_le_trans.
  - apply p1f_R_clock_lt20.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Theorem lic_small_window_halting_p1f_all :
  forall R,
    lic_small_window_halting p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  apply lic_small_window_halting_p1f_family with (Kw := p1f_R_clock R).
  - reflexivity.
  - apply p1f_R_clock_pos.
  - apply p1f_R_clock_bound.
Qed.

Theorem lic_head_window_halting_p1f_all :
  forall R,
    lic_head_window_halting p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  apply lic_head_window_halting_p1f_family with (Kw := p1f_R_clock R).
  - reflexivity.
  - apply p1f_R_clock_pos.
  - apply p1f_R_clock_bound.
Qed.

Theorem p1f_R_image_halting :
  forall R,
    exists tn Kw m,
      (1 <= m)%nat /\
      (m <= Kw)%nat /\
      (Kw < 2 ^ 32)%nat /\
      (Kw + m + 1 < tn)%nat /\
      nan16_vm_halted
        (vm_run m
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init p1r_rows
              (p1f_shift_start R) Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init p1r_rows
          (p1f_shift_start R) Kw) 0)) = true.
Proof.
  intro R.
  apply (image_halting_of_native_halt 1 p1r_rows (p1f_shift_start R)
    (p1f_R_clock R) (p1f_R_clock R)
    p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R)
    (p1f_shift_left_infinite_ok R) eq_refl).
  - apply p1f_R_clock_pos.
  - apply Nat.le_refl.
  - apply p1f_R_clock_bound.
  - apply p1f_R_native_halted_of_clock; [reflexivity|apply p1f_R_clock_pos].
Qed.

Theorem p1f_R_head_window_image_halting :
  forall R,
    exists tn Kw m,
      (1 <= m)%nat /\
      (m <= Kw)%nat /\
      (Kw < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init p1r_rows
              (p1f_shift_start R) Kw) 0)
            Kw m Kw)
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m
          (nan16_vm_of_addr Kw
            (embed_config (lic_native_init p1r_rows
              (p1f_shift_start R) Kw) 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m address_step_indexed
        (embed_config (lic_native_init p1r_rows
          (p1f_shift_start R) Kw) 0)) = true.
Proof.
  intro R.
  apply (head_window_image_halting_of_native_halt 1 p1r_rows
    (p1f_shift_start R) (p1f_R_clock R) (p1f_R_clock R)
    p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R)
    (p1f_shift_left_infinite_ok R) eq_refl).
  - apply p1f_R_clock_pos.
  - apply Nat.le_refl.
  - apply p1f_R_clock_bound.
  - apply p1f_R_native_halted_of_clock; [reflexivity|apply p1f_R_clock_pos].
Qed.

Print Assumptions p1f_shift_step_halted.
Print Assumptions p1f_R_eventually_halts.
Print Assumptions p1f_R_native_halted_of_clock.
Print Assumptions lic_small_window_halting_p1f_family.
Print Assumptions lic_head_window_halting_p1f_family.
Print Assumptions p1f_R_clock_pos.
Print Assumptions p1f_R_clock_lt20.
Print Assumptions lic_small_window_halting_p1f_all.
Print Assumptions lic_head_window_halting_p1f_all.
Print Assumptions p1f_R_image_halting.
Print Assumptions p1f_R_head_window_image_halting.
