(** * Unconditional source/byte-level equivalence for always-right

    The canonical always-right source already has a clock-window
    reference certificate.  Combining it with the generic reflection
    theorem gives the unconditional equivalence between source halting
    and byte-level clock-window reference halting. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClockFamilies
  MinskyNaN16LiteralX64AlwaysRightClock
  MinskyNaN16UniversalityInstance
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyWideSource.

Open Scope nat_scope.

Theorem always_right_source_x64_clock_reference_iff :
  left_infinite_eventually_halts always_right_rows lic_always_right_start <->
  X64ClockReferenceHaltedRunN 0 always_right_rows lic_always_right_start.
Proof.
  exact (X64ClockReferenceHaltedRunN_iff_of_reference 0 always_right_rows
    lic_always_right_start always_right_wellformed
    always_right_rows_nonempty always_right_state_length always_right_ok
    always_right_x64_clock_reference_halted).
Qed.

Print Assumptions always_right_source_x64_clock_reference_iff.
