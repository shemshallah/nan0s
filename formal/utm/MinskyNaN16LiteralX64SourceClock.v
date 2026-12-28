(** * Source-level bounded clock windows and x86-64 reference halting

    [lic_source_clock_window] packages a concrete source halting step
    [k] together with an explicit physical budget for the canonical
    forward clock and the left tape window.  It is the source-level
    sufficient condition corresponding to the old 32-bit window bound,
    but using the canonical clock rather than an arbitrary native
    halting time.

    The main theorem turns such a source window directly into an
    x86-64 reference certificate, without asking for a pre-existing
    embedded loop witness. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralX64ReferenceWindow
  MinskyNaN16LiteralX64Unconditional
  MinskyNaN16LiteralX64HeadWindow
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralWanderN MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralUnifiedP1F MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteEncoding MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteLeftDepth
  MinskyLeftInfiniteBounded MinskyLeftInfiniteLiftBackward
  MinskyLeftInfiniteClockRun MinskyLeftInfiniteUniversality
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition lic_source_forward_clock
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) (k : nat) : nat :=
  lic_forward_clock rows k (lic_head c0 - Z.of_nat k - 2)%Z c0.

Definition lic_source_clock_window
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) (k : nat) : Prop :=
  lic_halted (left_infinite_run k rows c0) = true /\
  (tape_lo + Nat.max k (lic_source_forward_clock rows c0 k)
    + lic_source_forward_clock rows c0 k + 2 <= 2 ^ 32)%nat.

Theorem lic_x64_clock_window_of_source_clock_window :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_source_clock_window rows c0 k ->
    lic_x64_clock_window_halting rows c0.
Proof.
  intros p rows c0 k Hwf Hne Hlen Hok Hhalt0 [Hhaltk Hbound].
  set (t := lic_source_forward_clock rows c0 k).
  set (K := Nat.max k t).
  assert (HKk : (K >= k)%nat) by (apply Nat.le_max_l).
  assert (HKt : (K >= t)%nat) by (apply Nat.le_max_r).
  assert (Hsum : (tape_lo + K + t + 2 <= 2 ^ 32)%nat).
  { unfold K, t. exact Hbound. }
  set (loK := (lic_head c0 - Z.of_nat K - 2)%Z).
  assert (Hleft : lic_left_ok loK k c0).
  { unfold loK. apply (lic_left_ok_window K k c0 HKk Hok). }
  pose proof (lic_forward_clock_run k p loK c0 rows
    Hwf Hne Hlen Hok Hleft Hhaltk) as Hrun.
  rewrite Hhalt0 in Hrun.
  change (c_halted (run (lic_forward_clock rows k loK c0)
    (lic_q5_encode loK (lic_lift_cfg c0)
      (lic_book_rows (lic_lift_rows rows)) [])) = true) in Hrun.
  rewrite (lic_forward_clock_lo_ind rows k loK
    (lic_head c0 - Z.of_nat k - 2)%Z c0) in Hrun.
  change (c_halted (run t
    (lic_q5_encode loK (lic_lift_cfg c0)
      (lic_book_rows (lic_lift_rows rows)) [])) = true) in Hrun.
  assert (Hnative : c_halted (run t (lic_native_init rows c0 K)) = true).
  { unfold lic_native_init. rewrite Hhalt0.
    unfold loK. exact Hrun. }
  assert (Htne : t <> 0).
  { intro Ht0. rewrite Ht0 in Hnative. cbn [run] in Hnative.
    exfalso. unfold lic_native_init in Hnative.
    rewrite Hhalt0 in Hnative.
    unfold lic_q5_encode, book_q5_raw in Hnative.
    rewrite cfg_ml_halted in Hnative.
    discriminate Hnative. }
  assert (Htpos : (1 <= t)%nat) by lia.
  assert (Hwin : lic_x64_window_halting rows c0).
  { exists K, t.
    split; [exact Htpos|].
    split; [exact HKt|].
    split; [exact Hsum|exact Hnative]. }
  apply (lic_x64_head_window_to_clock_window p rows c0 Hwf Hne Hlen).
  apply (lic_x64_window_to_head_window rows c0 Hhalt0).
  exact Hwin.
Qed.

Theorem nan0s_unified_image_x64_source_clock_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_source_clock_window rows c0 k ->
    X64ClockReferenceHaltedRunN p rows c0.
Proof.
  intros p rows c0 k Hwf Hne Hlen Hok Hhalt0 Hsw.
  apply (proj1 (nan0s_unified_image_x64_clock_window_reference_iffN p rows c0
    Hwf Hne Hlen Hok)).
  exact (lic_x64_clock_window_of_source_clock_window p rows c0 k
    Hwf Hne Hlen Hok Hhalt0 Hsw).
Qed.

Theorem nan0s_unified_image_x64_source_clock_window_complete :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (exists k, lic_source_clock_window rows c0 k) ->
    X64ClockReferenceHaltedRunN p rows c0.
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 [k Hk].
  exact (nan0s_unified_image_x64_source_clock_reference p rows c0 k
    Hwf Hne Hlen Hok Hhalt0 Hk).
Qed.

Corollary nan0s_unified_image_x64_source_clock_window_bounded :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (k T : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_halted (left_infinite_run k rows c0) = true ->
    (k <= T)%nat ->
    (lic_source_forward_clock rows c0 k <= T)%nat ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN p rows c0.
Proof.
  intros p rows c0 k T Hwf Hne Hlen Hok Hhalt0 Hhaltk
    HkT HtT Hbound.
  apply (nan0s_unified_image_x64_source_clock_reference p rows c0 k
    Hwf Hne Hlen Hok Hhalt0).
  split; [exact Hhaltk|].
  assert (Hmax :
    (Nat.max k (lic_source_forward_clock rows c0 k) <= T)%nat).
  { destruct (le_lt_dec k (lic_source_forward_clock rows c0 k))
      as [Hle | Hgt].
    - rewrite Nat.max_r; [exact HtT | exact Hle].
    - rewrite Nat.max_l; [exact HkT | lia]. }
  lia.
Qed.

Lemma p1f_source_forward_clock_eq :
  lic_source_forward_clock p1r_rows p1f_start 1 = p1f_native_m.
Proof.
  unfold lic_source_forward_clock, p1f_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Lemma p1f_source_clock_bound :
  (tape_lo + Nat.max 1 p1f_native_m + p1f_native_m + 2 <= 2 ^ 32)%nat.
Proof.
  rewrite (Nat.max_r 1 p1f_native_m p1f_native_m_ge1).
  pose proof p1f_native_m_lt as Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Theorem p1f_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows p1f_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_reference 1 p1r_rows
    p1f_start 1 p1r_rows_wellformed p1r_rows_nonempty
    p1f_state_length p1f_left_infinite_ok eq_refl).
  split; [exact p1f_step_halted|].
  rewrite p1f_source_forward_clock_eq.
  exact p1f_source_clock_bound.
Qed.

Print Assumptions lic_x64_clock_window_of_source_clock_window.
Print Assumptions nan0s_unified_image_x64_source_clock_reference.
Print Assumptions nan0s_unified_image_x64_source_clock_window_complete.
Print Assumptions nan0s_unified_image_x64_source_clock_window_bounded.
Print Assumptions p1f_source_forward_clock_eq.
Print Assumptions p1f_source_clock_bound.
Print Assumptions p1f_source_x64_clock_reference.
