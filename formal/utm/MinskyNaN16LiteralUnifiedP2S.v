(** * A tenth concrete source class: width-two running step then lookup halt

    A width-2 row [p2_row] starting at head 0 with right boundary [R = 1]
    first performs a legal right move (head 0 -> 1, state becomes
    [true; false]), then fails lookup on the next step and halts.  This
    gives a multi-step width-two witness beyond the immediate-boundary
    class [p2].  The forward clock is bounded by [2^20], yielding
    small-window, head-window and literal-image halting witnesses. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP2
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p2s_start : LeftInfiniteConfig :=
  {| lic_state := [false; false];
     lic_head := 0%Z;
     lic_tape := fun _ : Z => false;
     lic_R := 1%Z;
     lic_halted := false |}.

Lemma p2s_state_length : List.length (lic_state p2s_start) = 2.
Proof. reflexivity. Qed.

Lemma p2s_left_infinite_ok : left_infinite_ok p2s_start.
Proof.
  unfold left_infinite_ok, p2s_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p2s_step_halted :
  lic_halted (left_infinite_run 2 p2_rows p2s_start) = true.
Proof. vm_compute. reflexivity. Qed.

Theorem p2s_source_halting :
  left_infinite_eventually_halts p2_rows p2s_start.
Proof.
  exists 2. exact p2s_step_halted.
Qed.

Definition p2s_native_m : nat :=
  lic_forward_clock p2_rows 2 (-7)%Z p2s_start.

Lemma p2s_native_m_ge2 : 2 <= p2s_native_m.
Proof.
  unfold p2s_native_m, p2s_start.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p2s_native_m_lt : p2s_native_m < 2 ^ 32.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 20).
  - unfold p2s_native_m, p2s_start.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p2s_native_halted :
  c_halted (run p2s_native_m
    (lic_native_init p2_rows p2s_start p2s_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 2 2
    (lic_head p2s_start - Z.of_nat p2s_native_m - 2)%Z
    p2s_start p2_rows
    p2_rows_wellformed p2_rows_nonempty
    p2s_state_length
    p2s_left_infinite_ok
    (lic_left_ok_window p2s_native_m 2 p2s_start
      p2s_native_m_ge2 p2s_left_infinite_ok)
    p2s_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock p2_rows 2
      (lic_head p2s_start - Z.of_nat p2s_native_m - 2)%Z p2s_start =
      p2s_native_m).
  { rewrite (lic_forward_clock_lo_ind p2_rows 2
      (lic_head p2s_start - Z.of_nat p2s_native_m - 2)%Z (-7)%Z p2s_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p2s :
  lic_small_window_halting p2_rows p2s_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p2s_native_m) (m := p2s_native_m).
  - pose proof p2s_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p2s_native_m_lt.
  - exact p2s_native_halted.
Qed.

Theorem lic_head_window_halting_p2s :
  lic_head_window_halting p2_rows p2s_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p2s_native_m) (m := p2s_native_m).
  - reflexivity.
  - pose proof p2s_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p2s_native_m_lt.
  - exact p2s_native_halted.
Qed.

Theorem p2s_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p2_rows p2s_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p2_rows p2s_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 2 p2_rows p2s_start
    p2s_native_m p2s_native_m
    p2_rows_wellformed p2_rows_nonempty
    p2s_state_length
    p2s_left_infinite_ok eq_refl).
  - pose proof p2s_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p2s_native_m_lt.
  - exact p2s_native_halted.
Qed.

Theorem p2s_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p2_rows p2s_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p2_rows p2s_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p2_rows p2s_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 2 p2_rows p2s_start
    p2s_native_m p2s_native_m
    p2_rows_wellformed p2_rows_nonempty
    p2s_state_length
    p2s_left_infinite_ok eq_refl).
  - pose proof p2s_native_m_ge2. lia.
  - apply Nat.le_refl.
  - exact p2s_native_m_lt.
  - exact p2s_native_halted.
Qed.

Print Assumptions p2s_step_halted.
Print Assumptions p2s_source_halting.
Print Assumptions p2s_native_m_ge2.
Print Assumptions p2s_native_m_lt.
Print Assumptions p2s_native_halted.
Print Assumptions lic_small_window_halting_p2s.
Print Assumptions lic_head_window_halting_p2s.
Print Assumptions p2s_image_halting.
Print Assumptions p2s_head_window_image_halting.
