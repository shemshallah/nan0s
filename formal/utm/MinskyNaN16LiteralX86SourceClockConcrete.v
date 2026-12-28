(** * Concrete x86 source-clock certificates

    Instantiates the x86 source-clock theorem at the common [2^20]
    source budget for the concrete base classes and the shifted
    lookup-failure family. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceBounded
  MinskyNaN16LiteralX64SourceBoundedConcrete
  MinskyNaN16LiteralX64SourceBoundedP1F
  MinskyNaN16LiteralX86SourceClock
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R3
  MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyWideSource.

Open Scope nat_scope.

Lemma x86_clock_reference_of_bounded_2pow20 :
  forall (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_source_bounded_halting rows c (2 ^ 20) ->
    X86ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok Hhalt0 Hsrc.
  destruct (lic_source_bounded_halting_clock_window rows c (2 ^ 20)
    tape_lo_2pow20_source_budget Hsrc) as [k Hk].
  exact (X86ClockReferenceHaltedRunN_of_source_clock_window p rows c k
    Hwf Hne Hlen Hok Hhalt0 Hk).
Qed.

Theorem p1_x86_clock_reference :
  X86ClockReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 1 [p1_row] p1_start
    p1_rows_wellformed p1_rows_nonempty p1_state_length
    p1_left_infinite_ok eq_refl p1_source_bounded_2pow20).
Qed.

Theorem p1_x86_clock_reference_iff :
  left_infinite_eventually_halts [p1_row] p1_start <->
  X86ClockReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  split.
  - intros _H. exact p1_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 1 [p1_row]
      p1_start p1_rows_wellformed p1_rows_nonempty p1_state_length
      p1_left_infinite_ok Hx).
Qed.

Theorem p1rf_x86_clock_reference :
  X86ClockReferenceHaltedRunN 1 [p1_row] p1rf_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 1 [p1_row] p1rf_start
    p1_rows_wellformed p1_rows_nonempty (p1rf_R_state_length 1)
    (p1rf_R_left_infinite_ok 1) eq_refl p1rf_source_bounded_2pow20).
Qed.

Theorem p1rf_x86_clock_reference_iff :
  left_infinite_eventually_halts [p1_row] p1rf_start <->
  X86ClockReferenceHaltedRunN 1 [p1_row] p1rf_start.
Proof.
  split.
  - intros _H. exact p1rf_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 1 [p1_row]
      p1rf_start p1_rows_wellformed p1_rows_nonempty
      (p1rf_R_state_length 1) (p1rf_R_left_infinite_ok 1) Hx).
Qed.

Theorem p2_x86_clock_reference :
  X86ClockReferenceHaltedRunN 2 p2_rows p2_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 2 p2_rows p2_start
    p2_rows_wellformed p2_rows_nonempty p2_state_length
    p2_left_infinite_ok eq_refl p2_source_bounded_2pow20).
Qed.

Theorem p2_x86_clock_reference_iff :
  left_infinite_eventually_halts p2_rows p2_start <->
  X86ClockReferenceHaltedRunN 2 p2_rows p2_start.
Proof.
  split.
  - intros _H. exact p2_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 2 p2_rows
      p2_start p2_rows_wellformed p2_rows_nonempty p2_state_length
      p2_left_infinite_ok Hx).
Qed.

Theorem p2s_x86_clock_reference :
  X86ClockReferenceHaltedRunN 2 p2_rows p2s_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 2 p2_rows p2s_start
    p2_rows_wellformed p2_rows_nonempty p2s_state_length
    p2s_left_infinite_ok eq_refl p2s_source_bounded_2pow20).
Qed.

Theorem p2s_x86_clock_reference_iff :
  left_infinite_eventually_halts p2_rows p2s_start <->
  X86ClockReferenceHaltedRunN 2 p2_rows p2s_start.
Proof.
  split.
  - intros _H. exact p2s_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 2 p2_rows
      p2s_start p2_rows_wellformed p2_rows_nonempty p2s_state_length
      p2s_left_infinite_ok Hx).
Qed.

Theorem p2r_x86_clock_reference :
  X86ClockReferenceHaltedRunN 2 p2r_rows p2r_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 2 p2r_rows p2r_start
    p2r_rows_wellformed p2r_rows_nonempty p2r_state_length
    p2r_left_infinite_ok eq_refl p2r_source_bounded_2pow20).
Qed.

Theorem p2r_x86_clock_reference_iff :
  left_infinite_eventually_halts p2r_rows p2r_start <->
  X86ClockReferenceHaltedRunN 2 p2r_rows p2r_start.
Proof.
  split.
  - intros _H. exact p2r_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 2 p2r_rows
      p2r_start p2r_rows_wellformed p2r_rows_nonempty p2r_state_length
      p2r_left_infinite_ok Hx).
Qed.

Theorem p3r_x86_clock_reference :
  X86ClockReferenceHaltedRunN 3 p3r_rows p3r_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 3 p3r_rows p3r_start
    p3r_rows_wellformed p3r_rows_nonempty p3r_state_length
    p3r_left_infinite_ok eq_refl p3r_source_bounded_2pow20).
Qed.

Theorem p3r_x86_clock_reference_iff :
  left_infinite_eventually_halts p3r_rows p3r_start <->
  X86ClockReferenceHaltedRunN 3 p3r_rows p3r_start.
Proof.
  split.
  - intros _H. exact p3r_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 3 p3r_rows
      p3r_start p3r_rows_wellformed p3r_rows_nonempty p3r_state_length
      p3r_left_infinite_ok Hx).
Qed.

Theorem p1l_x86_clock_reference :
  X86ClockReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 1 p1l_rows p1l_start
    p1l_rows_wellformed p1l_rows_nonempty (p1l_R_state_length 0)
    (p1l_R_left_infinite_ok 0) eq_refl p1l_source_bounded_2pow20).
Qed.

Theorem p1l_x86_clock_reference_iff :
  left_infinite_eventually_halts p1l_rows p1l_start <->
  X86ClockReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  split.
  - intros _H. exact p1l_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 1 p1l_rows
      p1l_start p1l_rows_wellformed p1l_rows_nonempty
      (p1l_R_state_length 0) (p1l_R_left_infinite_ok 0) Hx).
Qed.

Theorem p1r3_x86_clock_reference :
  X86ClockReferenceHaltedRunN 1 p1r_rows p1r3_start.
Proof.
  exact (x86_clock_reference_of_bounded_2pow20 1 p1r_rows p1r3_start
    p1r_rows_wellformed p1r_rows_nonempty p1r3_state_length
    p1r3_left_infinite_ok eq_refl p1r3_source_bounded_2pow20).
Qed.

Theorem p1r3_x86_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows p1r3_start <->
  X86ClockReferenceHaltedRunN 1 p1r_rows p1r3_start.
Proof.
  split.
  - intros _H. exact p1r3_x86_clock_reference.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 1 p1r_rows
      p1r3_start p1r_rows_wellformed p1r_rows_nonempty
      p1r3_state_length p1r3_left_infinite_ok Hx).
Qed.

Theorem p1f_R_x86_clock_reference_row :
  forall R,
    X86ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R.
  exact (x86_clock_reference_of_bounded_2pow20 1 p1r_rows
    (p1f_shift_start R) p1r_rows_wellformed p1r_rows_nonempty
    (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) eq_refl
    (p1f_R_source_bounded_2pow20 R)).
Qed.

Theorem p1f_R_x86_clock_reference_row_iff :
  forall R,
    left_infinite_eventually_halts p1r_rows (p1f_shift_start R) <->
    X86ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intro R. split.
  - intros _H. exact (p1f_R_x86_clock_reference_row R).
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt 1 p1r_rows
      (p1f_shift_start R) p1r_rows_wellformed p1r_rows_nonempty
      (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R) Hx).
Qed.

Print Assumptions x86_clock_reference_of_bounded_2pow20.
Print Assumptions p1_x86_clock_reference_iff.
Print Assumptions p1l_x86_clock_reference_iff.
Print Assumptions p1f_R_x86_clock_reference_row_iff.
