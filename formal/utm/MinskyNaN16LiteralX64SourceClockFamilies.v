(** * Parameterized source clock certificates for the remaining families

    Each family has a concrete source halting step and canonical
    forward clock.  Under an explicit physical horizon [T] covering
    both the source step and the clock, the source clock-window
    theorem produces a byte-level clock-window reference certificate
    for every family parameter.  The accompanying equivalences follow
    from the generic reflection theorem. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2RFam
  MinskyNaN16LiteralUnifiedP3R
  MinskyNaN16LiteralUnifiedP3RFam
  MinskyNaN16LiteralUnifiedPWRight
  MinskyNaN16LiteralUnifiedPWLookup
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Lemma X64ClockReferenceHaltedRunN_iff_of_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X64ClockReferenceHaltedRunN p rows c ->
    (left_infinite_eventually_halts rows c <->
     X64ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c Hwf Hne Hlen Hok Href.
  split.
  - intros _Halt. exact Href.
  - intro Hx64.
    exact (X64ClockReferenceHaltedRunN_to_source_halt p rows c
      Hwf Hne Hlen Hok Hx64).
Qed.

(** ** Right-moving lookup-family [p1r] *)

Lemma p1r_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock p1r_rows (p1r_fam_start R) (S R)
    = p1r_fam_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p1r_fam_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p1r_R_source_x64_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p1r_fam_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 1 p1r_rows
    (p1r_fam_start R) (S R) T p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R) eq_refl
    (p1r_R_run_halted R) Hk).
  - rewrite p1r_R_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem p1r_R_source_x64_clock_reference_halt_iff_of_bounds :
  forall R T,
    (S R <= T)%nat ->
    (p1r_fam_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p1r_rows (p1r_fam_start R) <->
     X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference 1 p1r_rows
    (p1r_fam_start R) p1r_rows_wellformed p1r_rows_nonempty
    (p1r_fam_state_length R) (p1r_fam_left_infinite_ok R)).
  exact (p1r_R_source_x64_clock_reference_bounded R T Hk Hclk Hbound).
Qed.

(** ** Right-moving write-family [p1w] *)

Lemma p1w_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock [p1w_row] (p1w_start_R R) (S R)
    = p1w_R_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p1w_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p1w_R_source_x64_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p1w_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 1 [p1w_row]
    (p1w_start_R R) (S R) T p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R) eq_refl
    (p1w_R_run_halted R) Hk).
  - rewrite p1w_R_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem p1w_R_source_x64_clock_reference_halt_iff_of_bounds :
  forall R T,
    (S R <= T)%nat ->
    (p1w_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts [p1w_row] (p1w_start_R R) <->
     X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference 1 [p1w_row]
    (p1w_start_R R) p1w_rows_wellformed p1w_rows_nonempty
    (p1w_R_state_length R) (p1w_R_left_infinite_ok R)).
  exact (p1w_R_source_x64_clock_reference_bounded R T Hk Hclk Hbound).
Qed.

(** ** Two-row lookup family [p2r] *)

Lemma p2r_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock p2r_rows (p2r_start_R R) (S R)
    = p2r_R_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p2r_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p2r_R_source_x64_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p2r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 2 p2r_rows
    (p2r_start_R R) (S R) T p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R)
    eq_refl (p2r_start_R_run_halted R) Hk).
  - rewrite p2r_R_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem p2r_R_source_x64_clock_reference_halt_iff_of_bounds :
  forall R T,
    (S R <= T)%nat ->
    (p2r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p2r_rows (p2r_start_R R) <->
     X64ClockReferenceHaltedRunN 2 p2r_rows (p2r_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference 2 p2r_rows
    (p2r_start_R R) p2r_rows_wellformed p2r_rows_nonempty
    (p2r_start_R_state_length R) (p2r_start_R_left_infinite_ok R)).
  exact (p2r_R_source_x64_clock_reference_bounded R T Hk Hclk Hbound).
Qed.

(** ** Three-row lookup family [p3r] *)

Lemma p3r_R_source_forward_clock_eq :
  forall R,
    lic_source_forward_clock p3r_rows (p3r_start_R R) (S R)
    = p3r_R_clock R.
Proof.
  intro R.
  unfold lic_source_forward_clock, p3r_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem p3r_R_source_x64_clock_reference_bounded :
  forall R T,
    (S R <= T)%nat ->
    (p3r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R R).
Proof.
  intros R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded 3 p3r_rows
    (p3r_start_R R) (S R) T p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R)
    eq_refl (p3r_start_R_run_halted R) Hk).
  - rewrite p3r_R_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem p3r_R_source_x64_clock_reference_halt_iff_of_bounds :
  forall R T,
    (S R <= T)%nat ->
    (p3r_R_clock R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts p3r_rows (p3r_start_R R) <->
     X64ClockReferenceHaltedRunN 3 p3r_rows (p3r_start_R R)).
Proof.
  intros R T Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference 3 p3r_rows
    (p3r_start_R R) p3r_rows_wellformed p3r_rows_nonempty
    (p3r_start_R_state_length R) (p3r_start_R_left_infinite_ok R)).
  exact (p3r_R_source_x64_clock_reference_bounded R T Hk Hclk Hbound).
Qed.

(** ** Width-parameterized right family [pwr] *)

Lemma pwr_R_source_forward_clock_eq :
  forall p R,
    lic_source_forward_clock (pwr_rows p) (pwr_start_R p R) (S R)
    = pwr_R_clock p R.
Proof.
  intros p R.
  unfold lic_source_forward_clock, pwr_R_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem pwr_R_source_x64_clock_reference_bounded :
  forall p R T,
    (S R <= T)%nat ->
    (pwr_R_clock p R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R).
Proof.
  intros p R T Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded p
    (pwr_rows p) (pwr_start_R p R) (S R) T
    (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)
    eq_refl (pwr_start_R_run_halted p R) Hk).
  - rewrite pwr_R_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem pwr_R_source_x64_clock_reference_halt_iff_of_bounds :
  forall p R T,
    (S R <= T)%nat ->
    (pwr_R_clock p R <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts (pwr_rows p) (pwr_start_R p R) <->
     X64ClockReferenceHaltedRunN p (pwr_rows p) (pwr_start_R p R)).
Proof.
  intros p R T Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference p (pwr_rows p)
    (pwr_start_R p R) (pwr_rows_wellformed p) (pwr_rows_nonempty p)
    (pwr_start_R_state_length p R) (pwr_start_R_left_infinite_ok p R)).
  exact (pwr_R_source_x64_clock_reference_bounded p R T Hk Hclk Hbound).
Qed.

(** ** Width-parameterized lookup family [pwl] *)

Lemma pwl_source_forward_clock_eq :
  forall p,
    lic_source_forward_clock (pwl_rows p) (pwl_start p) 2
    = pwl_clock p.
Proof.
  intro p.
  unfold lic_source_forward_clock, pwl_clock.
  apply lic_forward_clock_lo_ind.
Qed.

Theorem pwl_source_x64_clock_reference_bounded :
  forall p T,
    1 <= p ->
    2 <= T ->
    (pwl_clock p <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN p (pwl_rows p) (pwl_start p).
Proof.
  intros p T Hp Hk Hclk Hbound.
  apply (nan0s_unified_image_x64_source_clock_window_bounded p
    (pwl_rows p) (pwl_start p) 2 T
    (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p)
    eq_refl (pwl_step_halted p Hp) Hk).
  - rewrite pwl_source_forward_clock_eq. exact Hclk.
  - exact Hbound.
Qed.

Theorem pwl_source_x64_clock_reference_halt_iff_of_bounds :
  forall p T,
    1 <= p ->
    2 <= T ->
    (pwl_clock p <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts (pwl_rows p) (pwl_start p) <->
     X64ClockReferenceHaltedRunN p (pwl_rows p) (pwl_start p)).
Proof.
  intros p T Hp Hk Hclk Hbound.
  apply (X64ClockReferenceHaltedRunN_iff_of_reference p (pwl_rows p)
    (pwl_start p) (pwl_rows_wellformed p Hp) (pwl_rows_nonempty p)
    (pwl_start_state_length p) (pwl_start_left_infinite_ok p)).
  exact (pwl_source_x64_clock_reference_bounded p T Hp Hk Hclk Hbound).
Qed.

Print Assumptions p1r_R_source_x64_clock_reference_bounded.
Print Assumptions p1w_R_source_x64_clock_reference_bounded.
Print Assumptions p2r_R_source_x64_clock_reference_bounded.
Print Assumptions p3r_R_source_x64_clock_reference_bounded.
Print Assumptions pwr_R_source_x64_clock_reference_bounded.
Print Assumptions pwl_source_x64_clock_reference_bounded.
Print Assumptions p1r_R_source_x64_clock_reference_halt_iff_of_bounds.
Print Assumptions p1w_R_source_x64_clock_reference_halt_iff_of_bounds.
Print Assumptions p2r_R_source_x64_clock_reference_halt_iff_of_bounds.
Print Assumptions p3r_R_source_x64_clock_reference_halt_iff_of_bounds.
Print Assumptions pwr_R_source_x64_clock_reference_halt_iff_of_bounds.
Print Assumptions pwl_source_x64_clock_reference_halt_iff_of_bounds.
