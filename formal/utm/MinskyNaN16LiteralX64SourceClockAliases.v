(** * Clock certificates for the named base source configurations

    Relates the named original base configurations [p1f_start],
    [p1r_start], [p1w_start] and [p1r3_start] to the corresponding
    parameterized family instances.  Their definitions are convertible,
    so the existing certificates and equivalences transfer directly. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceClockFamily
  MinskyNaN16LiteralX64SourceClockConcrete
  MinskyNaN16LiteralX64SourceClockConcreteIff
  MinskyNaN16LiteralUnifiedP1F MinskyNaN16LiteralUnifiedP1FFam
  MinskyNaN16LiteralUnifiedP1R
  MinskyNaN16LiteralUnifiedP1RFam
  MinskyNaN16LiteralUnifiedP1W
  MinskyNaN16LiteralUnifiedP1WFam
  MinskyNaN16LiteralUnifiedP1R3
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyWideSource.

Open Scope nat_scope.

Theorem p1f_start_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows p1f_start.
Proof.
  change (X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 0)).
  exact (p1f_R_source_x64_clock_reference 0).
Qed.

Theorem p1f_start_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows p1f_start <->
  X64ClockReferenceHaltedRunN 1 p1r_rows p1f_start.
Proof.
  change
    (left_infinite_eventually_halts p1r_rows (p1f_shift_start 0) <->
     X64ClockReferenceHaltedRunN 1 p1r_rows (p1f_shift_start 0)).
  exact (p1f_R_source_x64_clock_reference_halt_iff 0).
Qed.

Theorem p1r_start_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows p1r_start.
Proof.
  change (X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 2)).
  exact p1r_r2_source_x64_clock_reference.
Qed.

Theorem p1r_start_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows p1r_start <->
  X64ClockReferenceHaltedRunN 1 p1r_rows p1r_start.
Proof.
  change
    (left_infinite_eventually_halts p1r_rows (p1r_fam_start 2) <->
     X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 2)).
  exact p1r_r2_source_x64_clock_reference_iff.
Qed.

Theorem p1w_start_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 [p1w_row] p1w_start.
Proof.
  change (X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 2)).
  exact p1w_r2_source_x64_clock_reference.
Qed.

Theorem p1w_start_source_x64_clock_reference_iff :
  left_infinite_eventually_halts [p1w_row] p1w_start <->
  X64ClockReferenceHaltedRunN 1 [p1w_row] p1w_start.
Proof.
  change
    (left_infinite_eventually_halts [p1w_row] (p1w_start_R 2) <->
     X64ClockReferenceHaltedRunN 1 [p1w_row] (p1w_start_R 2)).
  exact p1w_r2_source_x64_clock_reference_iff.
Qed.

Theorem p1r3_start_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1r_rows p1r3_start.
Proof.
  change (X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 3)).
  exact p1r_r3_source_x64_clock_reference.
Qed.

Theorem p1r3_start_source_x64_clock_reference_iff :
  left_infinite_eventually_halts p1r_rows p1r3_start <->
  X64ClockReferenceHaltedRunN 1 p1r_rows p1r3_start.
Proof.
  change
    (left_infinite_eventually_halts p1r_rows (p1r_fam_start 3) <->
     X64ClockReferenceHaltedRunN 1 p1r_rows (p1r_fam_start 3)).
  exact p1r_r3_source_x64_clock_reference_iff.
Qed.

Print Assumptions p1f_start_source_x64_clock_reference_iff.
Print Assumptions p1r_start_source_x64_clock_reference_iff.
Print Assumptions p1w_start_source_x64_clock_reference_iff.
Print Assumptions p1r3_start_source_x64_clock_reference_iff.
