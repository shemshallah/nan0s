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
  MinskyNaN16LiteralX64SourceClockFamilies
  MinskyNaN16LiteralX64SourceClockFamily
  MinskyNaN16LiteralX86SourceClock
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam
  MinskyNaN16LiteralUnifiedP2RFam
  MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16LiteralUnifiedPWLookup
  MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R3
  MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyWideSource
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun.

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

Theorem p1r_R_x86_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p1r_fam_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    1 p1r_rows (p1r_fam_start R) T
    (p1r_rows_wellformed) (p1r_rows_nonempty) (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p1r_R_run_halted R)|].
  rewrite (p1r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p1r_R_x86_clock_reference_bounded_iff :
  forall R T,
    (S R <= T)%nat ->
    (p1r_fam_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p1r_rows (p1r_fam_start R) <->
     X86ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    1 p1r_rows (p1r_fam_start R) T
    (p1r_rows_wellformed) (p1r_rows_nonempty) (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p1r_R_run_halted R)|].
  rewrite (p1r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p1w_R_x86_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p1w_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    1 [p1w_row] (p1w_start_R R) T
    (p1w_rows_wellformed) (p1w_rows_nonempty) (p1w_R_state_length R) (p1w_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p1w_R_run_halted R)|].
  rewrite (p1w_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p1w_R_x86_clock_reference_bounded_iff :
  forall R T,
    (S R <= T)%nat ->
    (p1w_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts [p1w_row] (p1w_start_R R) <->
     X86ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    1 [p1w_row] (p1w_start_R R) T
    (p1w_rows_wellformed) (p1w_rows_nonempty) (p1w_R_state_length R) (p1w_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p1w_R_run_halted R)|].
  rewrite (p1w_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p2r_R_x86_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p2r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    2 p2r_rows (p2r_start_R R) T
    (p2r_rows_wellformed) (p2r_rows_nonempty) (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p2r_start_R_run_halted R)|].
  rewrite (p2r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p2r_R_x86_clock_reference_bounded_iff :
  forall R T,
    (S R <= T)%nat ->
    (p2r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p2r_rows (p2r_start_R R) <->
     X86ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    2 p2r_rows (p2r_start_R R) T
    (p2r_rows_wellformed) (p2r_rows_nonempty) (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p2r_start_R_run_halted R)|].
  rewrite (p2r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p3r_R_x86_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p3r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    3 p3r_rows (p3r_start_R R) T
    (p3r_rows_wellformed) (p3r_rows_nonempty) (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p3r_start_R_run_halted R)|].
  rewrite (p3r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p3r_R_x86_clock_reference_bounded_iff :
  forall R T,
    (S R <= T)%nat ->
    (p3r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p3r_rows (p3r_start_R R) <->
     X86ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    3 p3r_rows (p3r_start_R R) T
    (p3r_rows_wellformed) (p3r_rows_nonempty) (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (p3r_start_R_run_halted R)|].
  rewrite (p3r_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem pwr_R_x86_clock_reference_bounded :
  forall p R T,
    (S R <= T)%nat ->
    (pwr_R_clock p R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    p (pwr_rows p) (pwr_start_R p R) T
    (pwr_rows_wellformed p) (pwr_rows_nonempty p) (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (pwr_start_R_run_halted p R)|].
  rewrite (pwr_R_source_forward_clock_eq p R). exact Hclk.
Qed.

Theorem pwr_R_x86_clock_reference_bounded_iff :
  forall p R T,
    (S R <= T)%nat ->
    (pwr_R_clock p R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts (pwr_rows p) (pwr_start_R p R) <->
     X86ClockReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R)).
Proof.
  intros p R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    p (pwr_rows p) (pwr_start_R p R) T
    (pwr_rows_wellformed p) (pwr_rows_nonempty p) (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl Hbound).
  exists (S R). split; [exact Hk|].
  split; [exact (pwr_start_R_run_halted p R)|].
  rewrite (pwr_R_source_forward_clock_eq p R). exact Hclk.
Qed.

Theorem pwl_x86_clock_reference_bounded :
  forall p T,
    (1 <= p)%nat ->
    (2 <= T)%nat ->
    (pwl_clock p <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p T Hp Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    p (pwl_rows p) (pwl_start p) T
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p) (pwl_start_state_length p) (pwl_start_left_infinite_ok p)
    eq_refl Hbound).
  exists 2%nat. split; [exact Hk|].
  split; [exact (pwl_step_halted p Hp)|].
  rewrite (pwl_source_forward_clock_eq p). exact Hclk.
Qed.

Theorem pwl_x86_clock_reference_bounded_iff :
  forall p T,
    (1 <= p)%nat ->
    (2 <= T)%nat ->
    (pwl_clock p <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts (pwl_rows p) (pwl_start p) <->
     X86ClockReferenceHaltedRunN p (pwl_rows p) (pwl_start p)).
Proof.
  intros p T Hp Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    p (pwl_rows p) (pwl_start p) T
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p) (pwl_start_state_length p) (pwl_start_left_infinite_ok p)
    eq_refl Hbound).
  exists 2%nat. split; [exact Hk|].
  split; [exact (pwl_step_halted p Hp)|].
  rewrite (pwl_source_forward_clock_eq p). exact Hclk.
Qed.

Theorem p1f_R_x86_clock_reference_bounded :
  forall R T,
    (1 <= T)%nat ->
    (p1f_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference
    1 p1r_rows (p1f_shift_start R) T
    (p1r_rows_wellformed) (p1r_rows_nonempty) (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R)
    eq_refl Hbound).
  exists 1%nat. split; [exact Hk|].
  split; [exact (p1f_shift_step_halted R)|].
  rewrite (p1f_R_source_forward_clock_eq). exact Hclk.
Qed.

Theorem p1f_R_x86_clock_reference_bounded_iff :
  forall R T,
    (1 <= T)%nat ->
    (p1f_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p1r_rows (p1f_shift_start R) <->
     X86ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x86_source_bounded_reference_iff
    1 p1r_rows (p1f_shift_start R) T
    (p1r_rows_wellformed) (p1r_rows_nonempty) (p1f_shift_state_length R) (p1f_shift_left_infinite_ok R)
    eq_refl Hbound).
  exists 1%nat. split; [exact Hk|].
  split; [exact (p1f_shift_step_halted R)|].
  rewrite (p1f_R_source_forward_clock_eq). exact Hclk.
Qed.

Print Assumptions x86_clock_reference_of_bounded_2pow20.
Print Assumptions p1_x86_clock_reference_iff.
Print Assumptions p1l_x86_clock_reference_iff.
Print Assumptions p1f_R_x86_clock_reference_row_iff.
Print Assumptions p1r_R_x86_clock_reference_bounded.
Print Assumptions p1r_R_x86_clock_reference_bounded_iff.
Print Assumptions p1w_R_x86_clock_reference_bounded.
Print Assumptions p1w_R_x86_clock_reference_bounded_iff.
Print Assumptions p2r_R_x86_clock_reference_bounded.
Print Assumptions p2r_R_x86_clock_reference_bounded_iff.
Print Assumptions p3r_R_x86_clock_reference_bounded.
Print Assumptions p3r_R_x86_clock_reference_bounded_iff.
Print Assumptions pwr_R_x86_clock_reference_bounded.
Print Assumptions pwr_R_x86_clock_reference_bounded_iff.
Print Assumptions pwl_x86_clock_reference_bounded.
Print Assumptions pwl_x86_clock_reference_bounded_iff.
Print Assumptions p1f_R_x86_clock_reference_bounded.
Print Assumptions p1f_R_x86_clock_reference_bounded_iff.
