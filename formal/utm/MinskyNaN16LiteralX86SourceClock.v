(** * Source clock windows at the x86-32 block level

    Transfers the source-clock and clock-window machinery to the
    x86-32 block semantics.  The x86 block-level implementation shares
    the literal [lp_loop_initN] program with x86-64, but runs the
    [x86_repN]/[x86_run_block] refinement. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralPuts
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Initial
  MinskyNaN16LiteralX86LoopHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceBounded
  MinskyNaN16Universality MinskyAddressRefinement
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteLift MinskyLeftInfiniteLeftDepth
  MinskyLeftInfiniteBounded MinskyLeftInfiniteLiftBackward
  MinskyLeftInfiniteClockRun MinskyWideSource MinskyTable.

Open Scope nat_scope.

Definition X86ClockReferenceHaltedRunN
    (p : nat) (rows : list WideSourceRow) (c : LeftInfiniteConfig) : Prop :=
  exists tn Kw m k X,
    (1 <= m)%nat /\
    (S m < 2 ^ 32)%nat /\
    (264 <= tn)%nat /\
    (tape_lo + tn <= 2 ^ 32)%nat /\
    (m <= lic_bounded_clock (lic_lift_rows rows) Kw
      (lic_head c - Z.of_nat Kw - 2) (lic_lift_cfg c))%nat /\
    c_halted (run m (lic_native_init rows c Kw)) = true /\
    (forall i, i < m ->
      c_halted (run i (lic_native_init rows c Kw)) = false) /\
    (forall i, i < m ->
      0 < head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c Kw) 0)) Kw) /\
    (forall i, i <= m ->
      head_of (address_run i address_step_indexed
        (embed_config (lic_native_init rows c Kw) 0)) Kw + 1 < tn) /\
    lp_runN tn k
      (lp_loop_initN tn
        (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw) = X /\
    lp_run_safeN tn k
      (lp_loop_initN tn
        (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw)
      fixture_prog_full /\
    lp_halted X = true /\
    x86_repN tn X
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) /\
    x_halted
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) = true /\
    x86_halt_cell_nonzero
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) /\
    (lp_pc X = 98 \/ lp_pc X = 28) /\
    (x_pc
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) = 98 \/
     x_pc
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN tn
            (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw))) = 28) /\
    a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true.

Theorem X86ClockReferenceHaltedRunN_to_source_halt :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    X86ClockReferenceHaltedRunN p rows c ->
    left_infinite_eventually_halts rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok Hx.
  destruct Hx as [tn [Kw [m [k [X H]]]]].
  destruct H as
    (Hmpos & HSm & Hge & Htn & Hclk & Hhaltm & Hbefore & Hlower &
     Hupper & _Hrun & _Hsafe & _Hhalt & _Hrep & _HhaltX & _HcellX &
     _HpcL & _HpcX & _Haddr).
  assert (Hclass : lic_x64_clock_window_halting rows c).
  { exists tn, Kw, m. repeat split; assumption. }
  apply (X64ClockReferenceHaltedRunN_to_source_halt p rows c
    Hwf Hne Hlen Hok).
  apply (proj1 (nan0s_unified_image_x64_clock_window_reference_iffN p rows c
    Hwf Hne Hlen Hok)).
  exact Hclass.
Qed.

Theorem X86ClockReferenceHaltedRunN_of_source_clock_window :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_source_clock_window rows c k ->
    X86ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c k Hwf Hne Hlen Hok Hhalt0 Hsw.
  pose proof (lic_x64_clock_window_of_source_clock_window p rows c k
    Hwf Hne Hlen Hok Hhalt0 Hsw) as Hclass.
  destruct Hclass as [tn [Kw [m H]]].
  destruct H as
    (Hmpos & HSm & Hge & Htn & Hclk & Hhaltm & Hbefore & Hlower & Hupper).
  destruct (embed_x86_binary_halt_pc_of_head_boundsN tn rows c Kw m
    Htn Hhalt0 Hhaltm Hbefore Hmpos HSm Hlower Hupper Hge)
    as [kx [X Hfields]].
  destruct Hfields as
    (Hrun & Hsafe & Hhalt & Hrep & HhaltX & HcellX & HpcL & HpcX).
  assert (Haddr : a_halted (address_run m address_step_indexed
      (embed_config (lic_native_init rows c Kw) 0)) = true).
  { exact (address_halted_of_native_halt m rows c Kw Hhaltm). }
  exists tn, Kw, m, kx, X.
  repeat (match goal with
          | |- _ /\ _ => split
          | _ => idtac
          end);
  assumption.
Qed.

Theorem nan0s_unified_image_x86_source_clock_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (exists k, lic_source_clock_window rows c k) ->
    X86ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c Hwf Hne Hlen Hok Hhalt0 [k Hk].
  exact (X86ClockReferenceHaltedRunN_of_source_clock_window p rows c k
    Hwf Hne Hlen Hok Hhalt0 Hk).
Qed.

Theorem nan0s_unified_image_x86_source_bounded_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (T : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c T ->
    X86ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c T Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc.
  destruct (lic_source_bounded_halting_clock_window rows c T
    Hbound Hsrc) as [k Hk].
  exact (X86ClockReferenceHaltedRunN_of_source_clock_window p rows c k
    Hwf Hne Hlen Hok Hhalt0 Hk).
Qed.

Theorem nan0s_unified_image_x86_source_bounded_reference_iff :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (T : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c T ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c T Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc.
  assert (Href : X86ClockReferenceHaltedRunN p rows c).
  { exact (nan0s_unified_image_x86_source_bounded_reference p rows c T
      Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc). }
  split.
  - intros _H. exact Href.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt p rows c
      Hwf Hne Hlen Hok Hx).
Qed.

Theorem nan0s_unified_image_x86_source_halt_step_to_reference :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_halted (left_infinite_run k rows c) = true ->
    (tape_lo + 2 * Nat.max k (lic_source_forward_clock rows c k)
      + 2 <= 2 ^ 32)%nat ->
    X86ClockReferenceHaltedRunN p rows c.
Proof.
  intros p rows c k Hwf Hne Hlen Hok Hhalt0 Hhaltk Hbound.
  exact (nan0s_unified_image_x86_source_bounded_reference p rows c
    (Nat.max k (lic_source_forward_clock rows c k))
    Hwf Hne Hlen Hok Hhalt0 Hbound
    (lic_source_bounded_halting_of_halt_step rows c k Hhaltk)).
Qed.

Theorem nan0s_unified_image_x86_source_halt_step_iff :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_halted (left_infinite_run k rows c) = true ->
    (tape_lo + 2 * Nat.max k (lic_source_forward_clock rows c k)
      + 2 <= 2 ^ 32)%nat ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c k Hwf Hne Hlen Hok Hhalt0 Hhaltk Hbound.
  assert (Href : X86ClockReferenceHaltedRunN p rows c).
  { exact (nan0s_unified_image_x86_source_halt_step_to_reference p rows c k
      Hwf Hne Hlen Hok Hhalt0 Hhaltk Hbound). }
  split.
  - intros _H. exact Href.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt p rows c
      Hwf Hne Hlen Hok Hx).
Qed.

Theorem nan0s_unified_image_x86_source_universality_under_budget :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (exists T,
      (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat /\
      lic_source_bounded_halting rows c T) ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c Hwf Hne Hlen Hok Hhalt0 [T [Hbound Hsrc]].
  exact (nan0s_unified_image_x86_source_bounded_reference_iff p rows c T
    Hwf Hne Hlen Hok Hhalt0 Hbound Hsrc).
Qed.

Theorem nan0s_unified_image_x86_source_bounded_reference_iff_mono :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (T T' : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    (T <= T')%nat ->
    (tape_lo + 2 * T' + 2 <= 2 ^ 32)%nat ->
    lic_source_bounded_halting rows c T ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c T T' Hwf Hne Hlen Hok Hhalt0 Hle Hbound' Hsrc.
  assert (Hphys : (tape_lo + 2 * T + 2 <= 2 ^ 32)%nat) by lia.
  assert (Hsrc' : lic_source_bounded_halting rows c T')
    by (apply (lic_source_bounded_halting_mono rows c T T'); assumption).
  exact (nan0s_unified_image_x86_source_bounded_reference_iff p rows c T'
    Hwf Hne Hlen Hok Hhalt0 Hbound' Hsrc').
Qed.

Print Assumptions nan0s_unified_image_x86_source_halt_step_to_reference.
Print Assumptions nan0s_unified_image_x86_source_halt_step_iff.
Print Assumptions nan0s_unified_image_x86_source_universality_under_budget.
Print Assumptions nan0s_unified_image_x86_source_bounded_reference_iff_mono.
Print Assumptions X86ClockReferenceHaltedRunN_to_source_halt.
Print Assumptions X86ClockReferenceHaltedRunN_of_source_clock_window.
Print Assumptions nan0s_unified_image_x86_source_clock_reference.
Print Assumptions nan0s_unified_image_x86_source_bounded_reference.
Print Assumptions nan0s_unified_image_x86_source_bounded_reference_iff.
