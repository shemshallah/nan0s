(** * A third concrete source class: a running right hit

    The `p = 1` two-row program [p1r_rows] from
    [MinskyLeftInfiniteEncode] starts at [p1r_start] with the head left
    of the right boundary [R = 2].  Two running right steps bring the
    head to [R], where the matching row is right blocked and the source
    machine halts.  The forward clock at [Kw = p1r_native_m] is bounded
    by [2^20], so [lic_small_window_halting] and
    [lic_head_window_halting] follow, together with the literal-image
    and head-window VM witnesses. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p1r_native_m : nat :=
  lic_forward_clock p1r_rows 5 (-7)%Z p1r_start.

Lemma p1r_rows_wellformed :
  Forall (wide_row_wellformed 1) p1r_rows.
Proof.
  unfold p1r_rows, p1r_r1, p1r_r2, wide_row_wellformed.
  repeat constructor; cbn; split; reflexivity.
Qed.

Lemma p1r_rows_nonempty : p1r_rows <> [].
Proof. discriminate. Qed.

Lemma p1r_state_length : List.length (lic_state p1r_start) = 1.
Proof. reflexivity. Qed.

Lemma p1r_left_infinite_ok : left_infinite_ok p1r_start.
Proof.
  unfold left_infinite_ok, p1r_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p1r_step_halted :
  lic_halted (left_infinite_run 5 p1r_rows p1r_start) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1r_native_m_ge5 : (5 <= p1r_native_m)%nat.
Proof.
  unfold p1r_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1r_native_m_lt : (p1r_native_m < 2 ^ 32)%nat.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 20).
  - unfold p1r_native_m.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p1r_native_halted :
  c_halted (run p1r_native_m
    (lic_native_init p1r_rows p1r_start p1r_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 5 1
    (lic_head p1r_start - Z.of_nat p1r_native_m - 2)%Z
    p1r_start p1r_rows
    p1r_rows_wellformed p1r_rows_nonempty p1r_state_length
    p1r_left_infinite_ok
    (lic_left_ok_window p1r_native_m 5 p1r_start
      p1r_native_m_ge5 p1r_left_infinite_ok)
    p1r_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock p1r_rows 5
      (lic_head p1r_start - Z.of_nat p1r_native_m - 2)%Z p1r_start =
      p1r_native_m).
  { rewrite (lic_forward_clock_lo_ind p1r_rows 5
      (lic_head p1r_start - Z.of_nat p1r_native_m - 2)%Z (-7)%Z p1r_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1r :
  lic_small_window_halting p1r_rows p1r_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p1r_native_m) (m := p1r_native_m).
  - pose proof p1r_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r_native_m_lt.
  - exact p1r_native_halted.
Qed.

Theorem lic_head_window_halting_p1r :
  lic_head_window_halting p1r_rows p1r_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p1r_native_m) (m := p1r_native_m).
  - reflexivity.
  - pose proof p1r_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r_native_m_lt.
  - exact p1r_native_halted.
Qed.

Theorem p1r_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1r_rows p1r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1r_rows p1r_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 1 p1r_rows p1r_start
    p1r_native_m p1r_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1r_state_length
    p1r_left_infinite_ok eq_refl).
  - pose proof p1r_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r_native_m_lt.
  - exact p1r_native_halted.
Qed.

Theorem p1r_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1r_rows p1r_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p1r_rows p1r_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1r_rows p1r_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 1 p1r_rows p1r_start
    p1r_native_m p1r_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1r_state_length
    p1r_left_infinite_ok eq_refl).
  - pose proof p1r_native_m_ge5. lia.
  - apply Nat.le_refl.
  - exact p1r_native_m_lt.
  - exact p1r_native_halted.
Qed.

Print Assumptions p1r_step_halted.
Print Assumptions p1r_native_m_ge5.
Print Assumptions p1r_native_m_lt.
Print Assumptions p1r_native_halted.
Print Assumptions lic_small_window_halting_p1r.
Print Assumptions lic_head_window_halting_p1r.
Print Assumptions p1r_image_halting.
Print Assumptions p1r_head_window_image_halting.
