(** * Direct source-clock equivalence for the x86-32 block model

    Packages the forward and reflection directions of
    [X86ClockReferenceHaltedRunN] directly at the level of a source
    clock-window witness. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX86SourceClock
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun
  MinskyWideSource.

Open Scope nat_scope.

Theorem nan0s_unified_image_x86_source_clock_reference_iff :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig) (k : nat),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_source_clock_window rows c k ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c k Hwf Hne Hlen Hok Hhalt0 Hsw.
  assert (Href : X86ClockReferenceHaltedRunN p rows c).
  { exact (X86ClockReferenceHaltedRunN_of_source_clock_window p rows c k
      Hwf Hne Hlen Hok Hhalt0 Hsw). }
  split.
  - intros _H. exact Href.
  - intro Hx.
    exact (X86ClockReferenceHaltedRunN_to_source_halt p rows c
      Hwf Hne Hlen Hok Hx).
Qed.

Print Assumptions nan0s_unified_image_x86_source_clock_reference_iff.
