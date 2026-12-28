(** * Source-bounded halting implies x86-64 reference universality

    Packages the remaining source-side data as [lic_source_bounded_halting]:
    a source halting step and its canonical forward clock both bounded
    by the same horizon [T].  Under the single physical address/time
    budget [tape_lo + 2*T + 2 <= 2^32], this yields both the clock-window
    reference certificate and the unconditional source/byte-level
    halting equivalence. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun
  MinskyWideSource.

Open Scope nat_scope.

Definition lic_source_bounded_halting
    (rows : list WideSourceRow) (c0 : LeftInfiniteConfig) (T : nat) : Prop :=
  exists k,
    (k <= T)%nat /\
    lic_halted (left_infinite_run k rows c0) = true /\
    (lic_source_forward_clock rows c0 k <= T)%nat.

Lemma lic_source_bounded_halting_mono :
  forall rows c0 T T',
    (T <= T')%nat ->
    lic_source_bounded_halting rows c0 T ->
    lic_source_bounded_halting rows c0 T'.
Proof.
  intros rows c0 T T' Hle [k [Hk [Hhalt Hclk]]].
  exists k. split; [lia|].
  split; [exact Hhalt|lia].
Qed.

Lemma lic_source_bounded_halting_clock_window :
  forall rows c0 T,
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c0 T ->
    exists k, lic_source_clock_window rows c0 k.
Proof.
  intros rows c0 T Hbound [k [HkT [Hhalt Hclk]]].
  exists k. split; [exact Hhalt|].
  assert (Hmax :
    (Nat.max k (lic_source_forward_clock rows c0 k) <= T)%nat).
  { destruct (le_lt_dec k (lic_source_forward_clock rows c0 k))
      as [Hle | Hgt].
    - rewrite Nat.max_r; [exact Hclk | exact Hle].
    - rewrite Nat.max_l; [exact HkT | lia]. }
  lia.
Qed.

Lemma lic_source_bounded_halting_of_halt_step :
  forall rows c0 k,
    lic_halted (left_infinite_run k rows c0) = true ->
    lic_source_bounded_halting rows c0
      (Nat.max k (lic_source_forward_clock rows c0 k)).
Proof.
  intros rows c0 k Hhalt.
  exists k. split; [apply Nat.le_max_l|].
  split; [exact Hhalt|apply Nat.le_max_r].
Qed.

Theorem nan0s_unified_image_x64_source_bounded_halting_to_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (T : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c0 T ->
    X64ClockReferenceHaltedRunN p rows c0.
Proof.
  intros p rows c0 T Hwf Hne Hlen Hok Hhalt0 Hbound
    [k [Hk [Hhaltk Hclk]]].
  exact (nan0s_unified_image_x64_source_clock_window_bounded p rows c0
    k T Hwf Hne Hlen Hok Hhalt0 Hhaltk Hk Hclk Hbound).
Qed.

Theorem nan0s_unified_image_x64_source_bounded_halting_iff_of_witness :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (T : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c0 T ->
    (left_infinite_eventually_halts rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 T Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc.
  assert (Href : X64ClockReferenceHaltedRunN p rows c0).
  { exact (nan0s_unified_image_x64_source_bounded_halting_to_reference p
      rows c0 T Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc). }
  split.
  - intros _Hhalt. exact Href.
  - intro Hx64.
    exact (X64ClockReferenceHaltedRunN_to_source_halt p rows c0
      Hwf Hne Hlen Hok Hx64).
Qed.

Theorem nan0s_unified_image_x64_source_halt_step_to_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_halted (left_infinite_run k rows c0) = true ->
    (tape_lo + 2 * Nat.max k (lic_source_forward_clock rows c0 k)
      + 2 <= 2 ^ 32)%nat ->
    X64ClockReferenceHaltedRunN p rows c0.
Proof.
  intros p rows c0 k Hwf Hne Hlen Hok Hhalt0 Hhaltk Hbound.
  exact (nan0s_unified_image_x64_source_bounded_halting_to_reference p
    rows c0 (Nat.max k (lic_source_forward_clock rows c0 k))
    Hwf Hne Hlen Hok Hhalt0 Hbound
    (lic_source_bounded_halting_of_halt_step rows c0 k Hhaltk)).
Qed.

Theorem nan0s_unified_image_x64_source_halt_step_iff :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_halted (left_infinite_run k rows c0) = true ->
    (tape_lo + 2 * Nat.max k (lic_source_forward_clock rows c0 k)
      + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 k Hwf Hne Hlen Hok Hhalt0 Hhaltk Hbound.
  exact (nan0s_unified_image_x64_source_bounded_halting_iff_of_witness p
    rows c0 (Nat.max k (lic_source_forward_clock rows c0 k))
    Hwf Hne Hlen Hok Hhalt0 Hbound
    (lic_source_bounded_halting_of_halt_step rows c0 k Hhaltk)).
Qed.

Theorem nan0s_unified_image_x64_source_universality_under_budget :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (exists T,
      (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat /\
      lic_source_bounded_halting rows c0 T) ->
    (left_infinite_eventually_halts rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 [T [Hbound Hsrc]].
  exact (nan0s_unified_image_x64_source_bounded_halting_iff_of_witness p
    rows c0 T Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc).
Qed.

Theorem nan0s_unified_image_x64_source_bounded_halting_iff_of_witness_mono :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig) (T T' : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (T <= T')%nat ->
    (tape_lo + 2 * T' + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c0 T ->
    (left_infinite_eventually_halts rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 T T' Hwf Hne Hlen Hok Hhalt0 Hle Hbound' Hsrc.
  assert (Hphys : (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat) by lia.
  assert (Hsrc' : lic_source_bounded_halting rows c0 T')
    by (apply (lic_source_bounded_halting_mono rows c0 T T'); assumption).
  exact (nan0s_unified_image_x64_source_bounded_halting_iff_of_witness p
    rows c0 T' Hwf Hne Hlen Hok Hhalt0 Hbound' Hsrc').
Qed.

Lemma tape_lo_2pow20_source_budget :
  (tape_lo + 2 * 2 ^ 20 + 2 <= 2 ^ 32)%nat.
Proof.
  assert (Heq : 2 * 2 ^ 20 = 2 ^ 20 + 2 ^ 20) by lia.
  rewrite Heq.
  pose proof tape_twice20_bound as Hbase.
  exact Hbase.
Qed.

Theorem nan0s_unified_image_x64_source_halting_within_2pow20 :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    lic_source_bounded_halting rows c0 (2 ^ 20) ->
    (left_infinite_eventually_halts rows c0 <->
     X64ClockReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hsrc.
  exact (nan0s_unified_image_x64_source_bounded_halting_iff_of_witness p
    rows c0 (2 ^ 20) Hwf Hne Hlen Hok Hhalt0
    tape_lo_2pow20_source_budget Hsrc).
Qed.

Print Assumptions lic_source_bounded_halting_clock_window.
Print Assumptions tape_lo_2pow20_source_budget.
Print Assumptions nan0s_unified_image_x64_source_halting_within_2pow20.
Print Assumptions lic_source_bounded_halting_mono.
Print Assumptions nan0s_unified_image_x64_source_bounded_halting_iff_of_witness_mono.
Print Assumptions nan0s_unified_image_x64_source_universality_under_budget.
Print Assumptions lic_source_bounded_halting_of_halt_step.
Print Assumptions nan0s_unified_image_x64_source_halt_step_to_reference.
Print Assumptions nan0s_unified_image_x64_source_halt_step_iff.
Print Assumptions nan0s_unified_image_x64_source_bounded_halting_to_reference.
Print Assumptions nan0s_unified_image_x64_source_bounded_halting_iff_of_witness.
