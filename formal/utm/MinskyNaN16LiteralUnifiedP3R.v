(** * A twelfth concrete source class: width-three repeated right moves

    A width-3 self-loop row [p3r_row] keeps state
    [[false; false; false]], writes [false], and moves right.  Starting
    at head 0 with right boundary [R = 2], it takes two legal running
    right moves (head 0 -> 1 -> 2) and then halts blocked at head 2 on
    the third source step.  This adds an independent state-width-three
    instance beyond the width-one and width-two boundary classes. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p3r_row : WideSourceRow :=
  {| wr_current := [false; false; false];
     wr_read := false;
     wr_next := [false; false; false];
     wr_write := false;
     wr_right := true |}.

Definition p3r_rows : list WideSourceRow := [p3r_row].

Lemma p3r_rows_wellformed :
  Forall (wide_row_wellformed 3) p3r_rows.
Proof.
  unfold p3r_rows, p3r_row, wide_row_wellformed.
  repeat constructor; cbn; split; reflexivity.
Qed.

Lemma p3r_rows_nonempty : p3r_rows <> [].
Proof. discriminate. Qed.

Definition p3r_start : LeftInfiniteConfig :=
  {| lic_state := [false; false; false];
     lic_head := 0%Z;
     lic_tape := fun _ : Z => false;
     lic_R := 2%Z;
     lic_halted := false |}.

Lemma p3r_state_length : List.length (lic_state p3r_start) = 3.
Proof. reflexivity. Qed.

Lemma p3r_left_infinite_ok : left_infinite_ok p3r_start.
Proof.
  unfold left_infinite_ok, p3r_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p3r_step_halted :
  lic_halted (left_infinite_run 3 p3r_rows p3r_start) = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p3r_source_halting :
  left_infinite_eventually_halts p3r_rows p3r_start.
Proof.
  exists 3. exact p3r_step_halted.
Qed.

Definition p3r_native_m : nat :=
  lic_forward_clock p3r_rows 3 (-7)%Z p3r_start.

Lemma p3r_native_m_ge3 : 3 <= p3r_native_m.
Proof.
  unfold p3r_native_m, p3r_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p3r_native_m_lt : p3r_native_m < 2 ^ 32.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 20).
  - unfold p3r_native_m, p3r_start.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p3r_native_halted :
  c_halted (run p3r_native_m
    (lic_native_init p3r_rows p3r_start p3r_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 3 3
    (lic_head p3r_start - Z.of_nat p3r_native_m - 2)%Z
    p3r_start p3r_rows
    p3r_rows_wellformed p3r_rows_nonempty
    p3r_state_length
    p3r_left_infinite_ok
    (lic_left_ok_window p3r_native_m 3 p3r_start
      p3r_native_m_ge3 p3r_left_infinite_ok)
    p3r_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock p3r_rows 3
      (lic_head p3r_start - Z.of_nat p3r_native_m - 2)%Z p3r_start =
      p3r_native_m).
  { rewrite (lic_forward_clock_lo_ind p3r_rows 3
      (lic_head p3r_start - Z.of_nat p3r_native_m - 2)%Z (-7)%Z p3r_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p3r :
  lic_small_window_halting p3r_rows p3r_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p3r_native_m) (m := p3r_native_m).
  - pose proof p3r_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p3r_native_m_lt.
  - exact p3r_native_halted.
Qed.

Theorem lic_head_window_halting_p3r :
  lic_head_window_halting p3r_rows p3r_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p3r_native_m) (m := p3r_native_m).
  - reflexivity.
  - pose proof p3r_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p3r_native_m_lt.
  - exact p3r_native_halted.
Qed.

Theorem p3r_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p3r_rows p3r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p3r_rows p3r_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 3 p3r_rows p3r_start
    p3r_native_m p3r_native_m
    p3r_rows_wellformed p3r_rows_nonempty
    p3r_state_length
    p3r_left_infinite_ok eq_refl).
  - pose proof p3r_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p3r_native_m_lt.
  - exact p3r_native_halted.
Qed.

Theorem p3r_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p3r_rows p3r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p3r_rows p3r_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p3r_rows p3r_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 3 p3r_rows p3r_start
    p3r_native_m p3r_native_m
    p3r_rows_wellformed p3r_rows_nonempty
    p3r_state_length
    p3r_left_infinite_ok eq_refl).
  - pose proof p3r_native_m_ge3. lia.
  - apply Nat.le_refl.
  - exact p3r_native_m_lt.
  - exact p3r_native_halted.
Qed.

Print Assumptions p3r_rows_wellformed.
Print Assumptions p3r_step_halted.
Print Assumptions p3r_source_halting.
Print Assumptions p3r_native_m_ge3.
Print Assumptions p3r_native_m_lt.
Print Assumptions p3r_native_halted.
Print Assumptions lic_small_window_halting_p3r.
Print Assumptions lic_head_window_halting_p3r.
Print Assumptions p3r_image_halting.
Print Assumptions p3r_head_window_image_halting.
