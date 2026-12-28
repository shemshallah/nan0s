(** * Concrete [2^20] horizon for x86 source-bounded universality

    Specializes the x86 bounded-source equivalence to the concrete
    [2^20] source horizon already used by the x86-64 track. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceBounded
  MinskyNaN16LiteralX86SourceClock
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyWideSource.

Open Scope nat_scope.

Theorem nan0s_unified_image_x86_source_halting_within_2pow20 :
  forall (p : nat) (rows : list WideSourceRow)
    (c : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c) = p ->
    left_infinite_ok c ->
    lic_halted c = false ->
    lic_source_bounded_halting rows c (2 ^ 20) ->
    (left_infinite_eventually_halts rows c <->
     X86ClockReferenceHaltedRunN p rows c).
Proof.
  intros p rows c Hwf Hne Hlen Hok Hhalt0 Hsrc.
  exact (nan0s_unified_image_x86_source_bounded_reference_iff p rows c
    (2 ^ 20) Hwf Hne Hlen Hok Hhalt0
    tape_lo_2pow20_source_budget Hsrc).
Qed.

Print Assumptions nan0s_unified_image_x86_source_halting_within_2pow20.
