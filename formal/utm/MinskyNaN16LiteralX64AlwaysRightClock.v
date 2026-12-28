(** * Reference certificate for the always-right x64 witness

    The always-right source uses the physical window [Kw = 128, m = 527],
    where the old [m <= Kw] restriction does not apply.  The
    unconditional checker and reference-certificate constructors still
    yield its full synchronized certificate directly from the concrete
    byte-level run. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86BinaryHalt
  MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralX86ConcreteBinaryHalt
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64AlwaysRight
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceBinary
  MinskyNaN16LiteralX64Unconditional
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralLoopIter MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralWanderN
  MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteLift MinskyLeftInfiniteSentinel
  MinskyLeftInfiniteClockRun MinskyLeftInfiniteBounded
  MinskyNaN16UniversalityInstance
  MinskyBookRawBuffer MinskyWideSource
  MinskyAddressRefinement MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem always_right_x64_reference_certificate :
  exists k X,
    lp_runN 512 k always_right_x64_loop0 = X /\
    lp_run_safeN 512 k always_right_x64_loop0 fixture_prog_full /\
    lp_halted X = true /\
    x64_embedded_full_check 512 k always_right_x64_loop0 [7] true true = true /\
    X64RefHaltedCertificate 512 always_right_rows
      lic_always_right_start 128 527 k X /\
    a_halted (address_run 527 address_step_indexed
      (embed_config (lic_native_init always_right_rows
        lic_always_right_start 128) 0)) = true.
Proof.
  destruct always_right_x64_binary_halt_512 as
    [k [X (Hrun & Hsafe & Hhalt & _Hpc & _Hrep & _Hhx & _Hcell &
      _HrepDyn & _Hfhalt & _Hfpc & _Hout & _Hip & _Htrace & Haddr)]].
  assert (Hfull : x64_embedded_full_check 512 k
      always_right_x64_loop0 [7] true true = true).
  { exact (x64_embedded_full_check_unconditional 512
      always_right_rows lic_always_right_start 128 527 k X
      always_right_x64_ready Hrun Hsafe Hhalt). }
  assert (Hcert : X64RefHaltedCertificate 512 always_right_rows
      lic_always_right_start 128 527 k X).
  { exact (x64_embedded_full_check_reference_certificate 512
      always_right_rows lic_always_right_start 128 527 k k X
      always_right_x64_mlt Hfull Hrun Hsafe Hhalt). }
  exists k, X.
  split; [exact Hrun|].
  split; [exact Hsafe|].
  split; [exact Hhalt|].
  split; [exact Hfull|].
  split; [exact Hcert|exact Haddr].
Qed.

Lemma always_right_clock_window_halting :
  lic_x64_clock_window_halting always_right_rows lic_always_right_start.
Proof.
  assert (Hclk : (527 <= lic_bounded_clock
      (lic_lift_rows always_right_rows) 128
      (lic_head lic_always_right_start - Z.of_nat 128 - 2)
      (lic_lift_cfg lic_always_right_start))%nat).
  { pose proof (lic_lift_rows_wellformed 0 always_right_rows
      always_right_wellformed) as Hwf'.
    assert (Hne' : lic_lift_rows always_right_rows <> []).
    { destruct always_right_rows as [|r rest]; [discriminate|].
      simpl. discriminate. }
    assert (Hlen' : Datatypes.length
        (lic_state (lic_lift_cfg lic_always_right_start)) = 0 + 2).
    { rewrite lic_lift_cfg_state_length, always_right_state_length.
      reflexivity. }
    exact (lic_bounded_clock_at_least_steps_general 527 (0 + 2)
      (lic_lift_rows always_right_rows)
      (lic_head lic_always_right_start - Z.of_nat 128 - 2)
      (lic_lift_cfg lic_always_right_start) Hwf' Hne' Hlen'). }
  exact (lic_x64_clock_window_intro always_right_rows
    lic_always_right_start 512 128 527 ltac:(lia)
    always_right_x64_mlt ltac:(lia) always_right_x64_tape_bound Hclk
    always_right_cfg_halted_527 always_right_cfg_not_halted_before
    ltac:(intros i Hi; exact (proj1
      (always_right_head_bounds_512 i ltac:(lia))))
    ltac:(intros i Hi; exact (proj2
      (always_right_head_bounds_512 i Hi)))).
Qed.

Theorem always_right_x64_clock_reference_halted :
  X64ClockReferenceHaltedRunN 0 always_right_rows lic_always_right_start.
Proof.
  pose proof (nan0s_unified_image_x64_clock_window_reference_iffN 0
    always_right_rows lic_always_right_start
    always_right_wellformed always_right_rows_nonempty
    always_right_state_length always_right_ok eq_refl) as Hiff.
  exact (proj1 Hiff always_right_clock_window_halting).
Qed.

Print Assumptions always_right_x64_reference_certificate.
Print Assumptions always_right_clock_window_halting.
Print Assumptions always_right_x64_clock_reference_halted.
