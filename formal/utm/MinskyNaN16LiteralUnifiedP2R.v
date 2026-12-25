(** * An eleventh concrete source class: repeated running right moves

    A width-2 row [p2r_row] with state [false; false] and self-loop
    writes nothing and moves right on every match.  Starting at head 0
    with right boundary [R = 3], it takes three legal running right
    moves (head 0 -> 1 -> 2 -> 3) and then hits the boundary at head 3
    to halt on the fourth source step.  This is distinct from the
    immediate-boundary class [p2] and the one-step-then-lookup-failure
    class [p2s]: it exercises repeated same-row transitions and a
    boundary halt at state width two. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p2r_row : WideSourceRow :=
  {| wr_current := [false; false];
     wr_read := false;
     wr_next := [false; false];
     wr_write := false;
     wr_right := true |}.

Definition p2r_rows : list WideSourceRow := [p2r_row].

Lemma p2r_rows_wellformed :
  Forall (wide_row_wellformed 2) p2r_rows.
Proof.
  unfold p2r_rows, p2r_row, wide_row_wellformed.
  repeat constructor; cbn; split; reflexivity.
Qed.

Lemma p2r_rows_nonempty : p2r_rows <> [].
Proof. discriminate. Qed.

Definition p2r_start : LeftInfiniteConfig :=
  {| lic_state := [false; false];
     lic_head := 0%Z;
     lic_tape := fun _ : Z => false;
     lic_R := 3%Z;
     lic_halted := false |}.

Lemma p2r_state_length : List.length (lic_state p2r_start) = 2.
Proof. reflexivity. Qed.

Lemma p2r_left_infinite_ok : left_infinite_ok p2r_start.
Proof.
  unfold left_infinite_ok, p2r_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p2r_step_halted :
  lic_halted (left_infinite_run 4 p2r_rows p2r_start) = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2r_source_halting :
  left_infinite_eventually_halts p2r_rows p2r_start.
Proof.
  exists 4. exact p2r_step_halted.
Qed.

Definition p2r_native_m : nat :=
  lic_forward_clock p2r_rows 4 (-7)%Z p2r_start.

Lemma p2r_native_m_ge4 : 4 <= p2r_native_m.
Proof.
  unfold p2r_native_m, p2r_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2r_native_m_lt : p2r_native_m < 2 ^ 32.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 20).
  - unfold p2r_native_m, p2r_start.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p2r_native_halted :
  c_halted (run p2r_native_m
    (lic_native_init p2r_rows p2r_start p2r_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 4 2
    (lic_head p2r_start - Z.of_nat p2r_native_m - 2)%Z
    p2r_start p2r_rows
    p2r_rows_wellformed p2r_rows_nonempty
    p2r_state_length
    p2r_left_infinite_ok
    (lic_left_ok_window p2r_native_m 4 p2r_start
      p2r_native_m_ge4 p2r_left_infinite_ok)
    p2r_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock p2r_rows 4
      (lic_head p2r_start - Z.of_nat p2r_native_m - 2)%Z p2r_start =
      p2r_native_m).
  { rewrite (lic_forward_clock_lo_ind p2r_rows 4
      (lic_head p2r_start - Z.of_nat p2r_native_m - 2)%Z (-7)%Z p2r_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p2r :
  lic_small_window_halting p2r_rows p2r_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p2r_native_m) (m := p2r_native_m).
  - pose proof p2r_native_m_ge4. lia.
  - apply Nat.le_refl.
  - exact p2r_native_m_lt.
  - exact p2r_native_halted.
Qed.

Theorem lic_head_window_halting_p2r :
  lic_head_window_halting p2r_rows p2r_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p2r_native_m) (m := p2r_native_m).
  - reflexivity.
  - pose proof p2r_native_m_ge4. lia.
  - apply Nat.le_refl.
  - exact p2r_native_m_lt.
  - exact p2r_native_halted.
Qed.

Theorem p2r_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p2r_rows p2r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p2r_rows p2r_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 2 p2r_rows p2r_start
    p2r_native_m p2r_native_m
    p2r_rows_wellformed p2r_rows_nonempty
    p2r_state_length
    p2r_left_infinite_ok eq_refl).
  - pose proof p2r_native_m_ge4. lia.
  - apply Nat.le_refl.
  - exact p2r_native_m_lt.
  - exact p2r_native_halted.
Qed.

Theorem p2r_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p2r_rows p2r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p2r_rows p2r_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p2r_rows p2r_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 2 p2r_rows p2r_start
    p2r_native_m p2r_native_m
    p2r_rows_wellformed p2r_rows_nonempty
    p2r_state_length
    p2r_left_infinite_ok eq_refl).
  - pose proof p2r_native_m_ge4. lia.
  - apply Nat.le_refl.
  - exact p2r_native_m_lt.
  - exact p2r_native_halted.
Qed.

Print Assumptions p2r_rows_wellformed.
Print Assumptions p2r_step_halted.
Print Assumptions p2r_source_halting.
Print Assumptions p2r_native_m_ge4.
Print Assumptions p2r_native_m_lt.
Print Assumptions p2r_native_halted.
Print Assumptions lic_small_window_halting_p2r.
Print Assumptions lic_head_window_halting_p2r.
Print Assumptions p2r_image_halting.
Print Assumptions p2r_head_window_image_halting.
