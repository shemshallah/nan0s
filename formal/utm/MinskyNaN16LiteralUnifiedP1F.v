(** * A fourth concrete source class: immediate lookup failure

    Reuses the two-row program [p1r_rows] with the source state set to
    [false] and the tape cell under the head set to [true].  No row
    matches, so [left_infinite_step] halts on the first source step via
    the lookup-failure branch.  The forward clock is bounded by [2^20],
    giving a small-window/head-window halting witness and the
    corresponding literal-image VM halting statements. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyNaN16Universality
  MinskyNaN16LiteralUnifiedN MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

Definition p1f_start : LeftInfiniteConfig :=
  {| lic_state := [false];
     lic_head := 0%Z;
     lic_tape := fun z => Z.eqb z 0;
     lic_R := 0%Z;
     lic_halted := false |}.

Definition p1f_native_m : nat :=
  lic_forward_clock p1r_rows 1 (-7)%Z p1f_start.

Lemma p1f_state_length : List.length (lic_state p1f_start) = 1.
Proof. reflexivity. Qed.

Lemma p1f_left_infinite_ok : left_infinite_ok p1f_start.
Proof.
  unfold left_infinite_ok, p1f_start. cbn.
  split; [lia|].
  intros z Hz.
  destruct (Z.eqb z 0) eqn:E.
  - apply Z.eqb_eq in E. lia.
  - reflexivity.
Qed.

Lemma p1f_step_halted :
  lic_halted (left_infinite_run 1 p1r_rows p1f_start) = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1f_native_m_ge1 : (1 <= p1f_native_m)%nat.
Proof.
  unfold p1f_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1f_native_m_lt : (p1f_native_m < 2 ^ 20)%nat.
Proof.
  unfold p1f_native_m.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1f_native_halted :
  c_halted (run p1f_native_m
    (lic_native_init p1r_rows p1f_start p1f_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 1 1
    (lic_head p1f_start - Z.of_nat p1f_native_m - 2)%Z
    p1f_start p1r_rows
    p1r_rows_wellformed p1r_rows_nonempty p1f_state_length
    p1f_left_infinite_ok
    (lic_left_ok_window p1f_native_m 1 p1f_start
      p1f_native_m_ge1 p1f_left_infinite_ok)
    p1f_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock p1r_rows 1
      (lic_head p1f_start - Z.of_nat p1f_native_m - 2)%Z p1f_start =
      p1f_native_m).
  { rewrite (lic_forward_clock_lo_ind p1r_rows 1
      (lic_head p1f_start - Z.of_nat p1f_native_m - 2)%Z (-7)%Z p1f_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1f :
  lic_small_window_halting p1r_rows p1f_start.
Proof.
  apply lic_small_window_halting_of_native_halt with
    (Kw := p1f_native_m) (m := p1f_native_m).
  - pose proof p1f_native_m_ge1. lia.
  - apply Nat.le_refl.
  - eapply Nat.lt_le_trans; [exact p1f_native_m_lt|].
    apply Nat.pow_le_mono_r; lia.
  - exact p1f_native_halted.
Qed.

Theorem lic_head_window_halting_p1f :
  lic_head_window_halting p1r_rows p1f_start.
Proof.
  apply lic_head_window_halting_of_native_halt with
    (Kw := p1f_native_m) (m := p1f_native_m).
  - reflexivity.
  - pose proof p1f_native_m_ge1. lia.
  - apply Nat.le_refl.
  - eapply Nat.lt_le_trans; [exact p1f_native_m_lt|].
    apply Nat.pow_le_mono_r; lia.
  - exact p1f_native_halted.
Qed.

Theorem p1f_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1r_rows p1f_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1r_rows p1f_start Kw) 0)) = true.
Proof.
  apply (image_halting_of_native_halt 1 p1r_rows p1f_start
    p1f_native_m p1f_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1f_state_length
    p1f_left_infinite_ok eq_refl).
  - pose proof p1f_native_m_ge1. lia.
  - apply Nat.le_refl.
  - eapply Nat.lt_le_trans; [exact p1f_native_m_lt|].
    apply Nat.pow_le_mono_r; lia.
  - exact p1f_native_halted.
Qed.

Theorem p1f_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init p1r_rows p1f_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init p1r_rows p1f_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init p1r_rows p1f_start Kw) 0)) = true.
Proof.
  apply (head_window_image_halting_of_native_halt 1 p1r_rows p1f_start
    p1f_native_m p1f_native_m
    p1r_rows_wellformed p1r_rows_nonempty p1f_state_length
    p1f_left_infinite_ok eq_refl).
  - pose proof p1f_native_m_ge1. lia.
  - apply Nat.le_refl.
  - eapply Nat.lt_le_trans; [exact p1f_native_m_lt|].
    apply Nat.pow_le_mono_r; lia.
  - exact p1f_native_halted.
Qed.

Print Assumptions p1f_native_m_ge1.
Print Assumptions p1f_native_m_lt.
Print Assumptions p1f_native_halted.
Print Assumptions lic_small_window_halting_p1f.
Print Assumptions lic_head_window_halting_p1f.
Print Assumptions p1f_image_halting.
Print Assumptions p1f_head_window_image_halting.
