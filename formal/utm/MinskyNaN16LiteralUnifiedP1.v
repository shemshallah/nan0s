(** * A second concrete source class: immediate right-boundary halting

    The concrete `p = 1` start state [p1_start] with row [p1_row]
    immediately hits the right boundary.  The forward-clock simulation
    [lic_forward_clock_run] therefore gives a native halt at the
    concrete clock [p1_native_m] with window parameter
    [Kw = p1_native_m].  This certifies [lic_small_window_halting] and
    [lic_head_window_halting] for a source class distinct from
    `always_right`, and yields both the literal-image small-window
    iff witness and the head-window VM/address halting witness. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyTable MinskyWideSource MinskyLeftInfinite
  MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteLeftDepth MinskyLeftInfiniteUniversality
  MinskyLeftInfiniteClockRun MinskyLeftInfiniteSentinel
  MinskyNaN16Universality MinskyNaN16LiteralUnifiedN
  MinskyNaN16Run MinskyNaN16RunConcrete MinskyAddressRefinement.

Open Scope nat_scope.

(** ** The concrete immediate-boundary instance *)

Lemma p1_rows_wellformed :
  Forall (wide_row_wellformed 1) [p1_row].
Proof.
  constructor.
  - unfold p1_row, wide_row_wellformed. cbn. split; reflexivity.
  - constructor.
Qed.

Lemma p1_rows_nonempty : [p1_row] <> [].
Proof. discriminate. Qed.

Lemma p1_state_length : List.length (lic_state p1_start) = 1.
Proof. reflexivity. Qed.

Lemma p1_left_infinite_ok : left_infinite_ok p1_start.
Proof.
  unfold left_infinite_ok, p1_start. cbn.
  split; [lia|]. intros z Hz. reflexivity.
Qed.

Lemma p1_step_halted :
  lic_halted (left_infinite_run 1 [p1_row] p1_start) = true.
Proof.
  assert (Hlookup : wide_source_lookup [p1_row]
      (lic_state p1_start)
      (lic_tape p1_start (lic_head p1_start)) = Some p1_row).
  { vm_compute. reflexivity. }
  assert (Hblocked : left_infinite_right_blocked p1_start p1_row = true).
  { vm_compute. reflexivity. }
  destruct (left_infinite_step_blocked_fields [p1_row] p1_start p1_row
    eq_refl Hlookup Hblocked) as [_ [_ [_ [_ Hhalted]]]].
  cbn [left_infinite_run]. exact Hhalted.
Qed.

Theorem p1_source_halting :
  left_infinite_eventually_halts [p1_row] p1_start.
Proof.
  exists 1. exact p1_step_halted.
Qed.

(** ** Concrete forward clock and small-window witness *)

Definition p1_native_m : nat :=
  lic_forward_clock [p1_row] 1 (-3)%Z p1_start.

Lemma p1_native_m_pos : (1 <= p1_native_m)%nat.
Proof.
  unfold p1_native_m.
  apply Nat.leb_le. vm_compute. reflexivity.
Qed.

Lemma p1_native_m_lt : (p1_native_m < 2 ^ 32)%nat.
Proof.
  eapply Nat.lt_le_trans with (m := 2 ^ 16).
  - unfold p1_native_m.
    apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p1_native_halted :
  c_halted (run p1_native_m
    (lic_native_init [p1_row] p1_start p1_native_m)) = true.
Proof.
  pose proof (lic_forward_clock_run 1 1
    (lic_head p1_start - Z.of_nat p1_native_m - 2)%Z
    p1_start [p1_row]
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok
    (lic_left_ok_window p1_native_m 1 p1_start
      p1_native_m_pos p1_left_infinite_ok)
    p1_step_halted) as Hrun.
  assert (Hclock : lic_forward_clock [p1_row] 1
      (lic_head p1_start - Z.of_nat p1_native_m - 2)%Z p1_start =
      p1_native_m).
  { rewrite (lic_forward_clock_lo_ind [p1_row] 1
      (lic_head p1_start - Z.of_nat p1_native_m - 2)%Z (-3)%Z p1_start).
    reflexivity. }
  rewrite Hclock in Hrun.
  unfold lic_native_init. exact Hrun.
Qed.

Theorem lic_small_window_halting_p1 :
  lic_small_window_halting [p1_row] p1_start.
Proof.
  exists p1_native_m, p1_native_m.
  split; [exact p1_native_m_pos|].
  split; [apply Nat.le_refl|].
  split; [exact p1_native_m_lt|].
  exact p1_native_halted.
Qed.

Theorem lic_head_window_halting_p1 :
  lic_head_window_halting [p1_row] p1_start.
Proof.
  apply lic_small_window_halting_head_window.
  - reflexivity.
  - exact lic_small_window_halting_p1.
Qed.

Theorem p1_source_halting_from_small_window :
  left_infinite_eventually_halts [p1_row] p1_start.
Proof.
  apply (lic_small_window_halting_source 1 [p1_row] p1_start
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl lic_small_window_halting_p1).
Qed.

(** ** Literal-image and canonical VM halting witnesses *)

Theorem p1_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    (Kw < 2 ^ 32)%nat /\
    (Kw + m + 1 < tn)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init [p1_row] p1_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init [p1_row] p1_start Kw) 0)) = true.
Proof.
  apply (proj1 (nan0s_unified_image_small_window_iffN 1
    [p1_row] p1_start
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl) lic_small_window_halting_p1).
Qed.

Theorem p1_head_window_image_halting :
  exists tn Kw m,
    (1 <= m)%nat /\
    (Kw < 2 ^ 32)%nat /\
    nan16_vm_halted
      (vm_run m
        (literal_vm_of_imageN tn
          (embed_config (lic_native_init [p1_row] p1_start Kw) 0)
          Kw m Kw)
        fixture_table fixture_table_base) /\
    nan16_vm_halted
      (vm_run m
        (nan16_vm_of_addr Kw
          (embed_config (lic_native_init [p1_row] p1_start Kw) 0))
        fixture_table fixture_table_base) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init [p1_row] p1_start Kw) 0)) = true.
Proof.
  apply (nan0s_unified_image_universality_head_windowN 1
    [p1_row] p1_start
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl lic_head_window_halting_p1).
Qed.

Print Assumptions p1_source_halting.

(** ** Generic packaging of a concrete native halt

    Any config with a native halt at [m <= Kw], [Kw < 2^32] and a
    positive step count yields the small-window and head-window source
    predicates, and hence the literal-image witnesses.  The concrete
    instances below (and in [MinskyNaN16LiteralUnifiedP1R]) only have to
    supply the halt equation and the clock bound. *)

Lemma lic_small_window_halting_of_native_halt :
  forall rows c Kw m,
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    lic_small_window_halting rows c.
Proof.
  intros rows c Kw m Hmpos HmKw HKw Hhalt.
  exists Kw, m. repeat split; assumption.
Qed.

Lemma lic_head_window_halting_of_native_halt :
  forall rows c Kw m,
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    lic_head_window_halting rows c.
Proof.
  intros rows c Kw m Hhalt0 Hmpos HmKw HKw Hhalt.
  apply lic_small_window_halting_head_window; [exact Hhalt0|].
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := m);
    assumption.
Qed.

Lemma image_halting_of_native_halt :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
         Kw m,
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (m' <= Kw')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      (Kw' + m' + 1 < tn)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init rows c Kw') 0) Kw' m' Kw')
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init rows c Kw') 0)) = true.
Proof.
  intros p rows c Kw m Hwf Hne Hlen Hok Hhalt0 Hmpos HmKw HKw Hhalt.
  apply (proj1 (nan0s_unified_image_small_window_iffN p rows c
    Hwf Hne Hlen Hok Hhalt0)).
  apply lic_small_window_halting_of_native_halt with (Kw := Kw) (m := m);
    assumption.
Qed.

Lemma head_window_image_halting_of_native_halt :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig)
         Kw m,
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    (Kw < 2 ^ 32)%nat ->
    c_halted (run m (lic_native_init rows c Kw)) = true ->
    exists tn Kw' m',
      (1 <= m')%nat /\
      (Kw' < 2 ^ 32)%nat /\
      nan16_vm_halted
        (vm_run m'
          (literal_vm_of_imageN tn
            (embed_config (lic_native_init rows c Kw') 0) Kw' m' Kw')
          fixture_table fixture_table_base) /\
      nan16_vm_halted
        (vm_run m'
          (nan16_vm_of_addr Kw'
            (embed_config (lic_native_init rows c Kw') 0))
          fixture_table fixture_table_base) /\
      a_halted (address_run m' address_step_indexed
        (embed_config (lic_native_init rows c Kw') 0)) = true.
Proof.
  intros p rows c Kw m Hwf Hne Hlen Hok Hhalt0 Hmpos HmKw HKw Hhalt.
  apply (nan0s_unified_image_universality_head_windowN p rows c
    Hwf Hne Hlen Hok Hhalt0).
  apply lic_head_window_halting_of_native_halt with (Kw := Kw) (m := m);
    assumption.
Qed.

Print Assumptions lic_small_window_halting_of_native_halt.
Print Assumptions lic_head_window_halting_of_native_halt.
Print Assumptions image_halting_of_native_halt.
Print Assumptions head_window_image_halting_of_native_halt.

Print Assumptions p1_native_m_pos.
Print Assumptions p1_native_m_lt.
Print Assumptions p1_native_halted.
Print Assumptions lic_small_window_halting_p1.
Print Assumptions lic_head_window_halting_p1.
Print Assumptions p1_source_halting_from_small_window.
Print Assumptions p1_image_halting.
Print Assumptions p1_head_window_image_halting.
