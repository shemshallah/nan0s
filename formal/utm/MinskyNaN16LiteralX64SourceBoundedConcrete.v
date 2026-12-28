(** * Uniform [2^20] source-bounded witnesses for concrete base classes

    Each of the original base source classes has a source halting step
    below [2^20] and a canonical forward clock below [2^20].  We
    therefore package explicit [lic_source_bounded_halting] witnesses
    at the common concrete horizon [2^20]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralX64SourceClock
  MinskyNaN16LiteralX64SourceBounded
  MinskyNaN16LiteralX64SourceClockLeft
  MinskyNaN16LiteralX64SourceClockBase
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16LiteralUnifiedP1RF
  MinskyNaN16LiteralUnifiedP1L
  MinskyNaN16LiteralUnifiedP1R3
  MinskyNaN16LiteralUnifiedP2
  MinskyNaN16LiteralUnifiedP2R
  MinskyNaN16LiteralUnifiedP2S
  MinskyNaN16LiteralUnifiedP3R
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteSentinel MinskyWideSource
  MinskyLeftInfiniteUniversality MinskyLeftInfiniteClockRun.

Open Scope nat_scope.

Lemma pow20_source_horizon_ge512 :
  (512 <= 2 ^ 20)%nat.
Proof.
  change (2 ^ 9 <= 2 ^ 20)%nat.
  apply Nat.pow_le_mono_r; lia.
Qed.

Lemma p1_source_bounded_2pow20 :
  lic_source_bounded_halting [p1_row] p1_start (2 ^ 20).
Proof.
  exists 1%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p1_step_halted|].
  rewrite p1_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p1_native_m_lt20.
Qed.

Lemma p1rf_source_bounded_2pow20 :
  lic_source_bounded_halting [p1_row] p1rf_start (2 ^ 20).
Proof.
  exists 2%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply (p1rf_R_step_halted 1)|].
  rewrite p1rf_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p1rf_native_m_lt20.
Qed.

Lemma p2_source_bounded_2pow20 :
  lic_source_bounded_halting p2_rows p2_start (2 ^ 20).
Proof.
  exists 1%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p2_step_halted|].
  rewrite p2_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p2_native_m_lt20.
Qed.

Lemma p2s_source_bounded_2pow20 :
  lic_source_bounded_halting p2_rows p2s_start (2 ^ 20).
Proof.
  exists 2%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p2s_step_halted|].
  rewrite p2s_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p2s_native_m_lt20.
Qed.

Lemma p2r_source_bounded_2pow20 :
  lic_source_bounded_halting p2r_rows p2r_start (2 ^ 20).
Proof.
  exists 4%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p2r_step_halted|].
  rewrite p2r_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p2r_native_m_lt20.
Qed.

Lemma p3r_source_bounded_2pow20 :
  lic_source_bounded_halting p3r_rows p3r_start (2 ^ 20).
Proof.
  exists 3%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p3r_step_halted|].
  rewrite p3r_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p3r_native_m_lt20.
Qed.

Lemma p1l_source_bounded_2pow20 :
  lic_source_bounded_halting p1l_rows p1l_start (2 ^ 20).
Proof.
  exists 2%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply (p1l_R_step_halted 0)|].
  rewrite p1l_source_forward_clock_eq.
  apply Nat.lt_le_incl.
  exact MinskyNaN16LiteralX64SourceClockLeft.p1l_native_m_lt20.
Qed.

Lemma p1r3_source_forward_clock_eq :
  lic_source_forward_clock p1r_rows p1r3_start 5 = p1r3_native_m.
Proof.
  unfold lic_source_forward_clock, p1r3_native_m.
  apply lic_forward_clock_lo_ind.
Qed.

Lemma p1r3_source_bounded_2pow20 :
  lic_source_bounded_halting p1r_rows p1r3_start (2 ^ 20).
Proof.
  exists 5%nat. split; [pose proof pow20_source_horizon_ge512; lia|].
  split; [apply p1r3_step_halted|].
  rewrite p1r3_source_forward_clock_eq.
  apply Nat.lt_le_incl. exact p1r3_native_m_lt20.
Qed.

Print Assumptions p1_source_bounded_2pow20.
Print Assumptions p1rf_source_bounded_2pow20.
Print Assumptions p2_source_bounded_2pow20.
Print Assumptions p2s_source_bounded_2pow20.
Print Assumptions p2r_source_bounded_2pow20.
Print Assumptions p3r_source_bounded_2pow20.
Print Assumptions p1l_source_bounded_2pow20.
Print Assumptions p1r3_source_bounded_2pow20.
