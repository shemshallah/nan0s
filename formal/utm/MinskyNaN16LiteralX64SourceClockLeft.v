(** * Left-moving lookup-failure source clock certificate

    The concrete [R = 0] left-moving source [p1l_start] halts after two
    source steps by lookup failure.  Its canonical forward clock fits
    in the [2^20] physical horizon, so the source clock-window theorem
    yields a clock-window reference certificate and an unconditional
    source/byte-level halting equivalence. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1L
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Lemma p1l_source_forward_clock_eq :
  lic_source_forward_clock p1l_rows p1l_start 2 = p1l_native_m.
Proof.
  unfold lic_source_forward_clock, p1l_native_m, p1l_R_clock, p1l_start.
  apply lic_forward_clock_lo_ind.
Qed.

Lemma p1l_native_m_lt20 : p1l_native_m < 2 ^ 20.
Proof.
  unfold p1l_native_m, p1l_R_clock, p1l_start_R.
  apply Nat.ltb_lt. vm_compute. reflexivity.
Qed.

Lemma p1l_source_clock_bound :
  (tape_lo + Nat.max 2 p1l_native_m + p1l_native_m + 2
    <= 2 ^ 32)%nat.
Proof.
  rewrite (Nat.max_r 2 p1l_native_m p1l_native_m_ge2).
  pose proof p1l_native_m_lt20 as Hlt.
  pose proof tape_twice20_bound as Hbase.
  lia.
Qed.

Theorem p1l_source_x64_clock_reference :
  X64ClockReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  apply (nan0s_unified_image_x64_source_clock_reference 1 p1l_rows
    p1l_start 2 p1l_rows_wellformed p1l_rows_nonempty
    (p1l_R_state_length 0) (p1l_R_left_infinite_ok 0) eq_refl).
  split; [exact (p1l_R_step_halted 0)|].
  rewrite p1l_source_forward_clock_eq.
  exact p1l_source_clock_bound.
Qed.

Theorem p1l_source_x64_clock_reference_halt_iff :
  left_infinite_eventually_halts p1l_rows p1l_start <->
  X64ClockReferenceHaltedRunN 1 p1l_rows p1l_start.
Proof.
  split.
  - intros _H. exact p1l_source_x64_clock_reference.
  - intro Href.
    exact (X64ClockReferenceHaltedRunN_to_source_halt 1 p1l_rows
      p1l_start p1l_rows_wellformed p1l_rows_nonempty
      (p1l_R_state_length 0) (p1l_R_left_infinite_ok 0) Href).
Qed.

Print Assumptions p1l_source_forward_clock_eq.
Print Assumptions p1l_native_m_lt20.
Print Assumptions p1l_source_clock_bound.
Print Assumptions p1l_source_x64_clock_reference.
Print Assumptions p1l_source_x64_clock_reference_halt_iff.
