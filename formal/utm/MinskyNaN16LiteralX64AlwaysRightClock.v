(** * Always-right source at the physical clock-window level

    Instantiates the clock-window x86-64 theorem at the canonical
    always-right source, without the old [m <= Kw] guard. *)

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
  MinskyNaN16LiteralX64HeadWindow
  MinskyNaN16LiteralX64ClockWindow
  MinskyNaN16LiteralWanderN MinskyNaN16LiteralLoopIter
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralUnifiedN MinskyNaN16UniversalityInstance
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode
  MinskyLeftInfiniteEncoding MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteLeftDepth
  MinskyLeftInfiniteBounded MinskyLeftInfiniteLiftBackward
  MinskyLeftInfiniteClockRun MinskyLeftInfiniteUniversality
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma always_right_forward_clock_527 :
  lic_forward_clock always_right_rows 3
    (lic_head lic_always_right_start - Z.of_nat 527 - 2)
    lic_always_right_start = 527.
Proof. vm_compute. reflexivity. Qed.

Lemma always_right_native_init_527_halted :
  c_halted (run 527
    (lic_native_init always_right_rows lic_always_right_start 527)) = true.
Proof.
  assert (Hh0 : lic_halted lic_always_right_start = false) by reflexivity.
  assert (Hleft : lic_left_ok
      (lic_head lic_always_right_start - Z.of_nat 527 - 2) 3
      lic_always_right_start).
  { apply lic_left_ok_window; [lia|exact always_right_ok]. }
  pose proof (lic_forward_clock_run 3 0
    (lic_head lic_always_right_start - Z.of_nat 527 - 2)
    lic_always_right_start always_right_rows
    always_right_wellformed always_right_rows_nonempty
    always_right_state_length always_right_ok Hleft
    left_infinite_always_right_halts_at_boundary) as Hrun.
  rewrite Hh0 in Hrun.
  rewrite always_right_forward_clock_527 in Hrun.
  unfold lic_native_init. rewrite Hh0. exact Hrun.
Qed.

Lemma always_right_clock_window_halting :
  lic_x64_clock_window_halting always_right_rows lic_always_right_start.
Proof.
  set (c0 := lic_always_right_start).
  set (Kw := 527).
  set (cfg := lic_native_init always_right_rows c0 Kw).
  assert (Hc0halt : lic_halted c0 = false).
  { subst c0. reflexivity. }
  assert (Hhalt : c_halted (run 527 cfg) = true).
  { subst cfg Kw c0. exact always_right_native_init_527_halted. }
  assert (HcfgNotHalt : c_halted cfg = false).
  { subst cfg c0. unfold lic_native_init. rewrite Hc0halt.
    unfold lic_q5_encode, book_q5_raw. apply cfg_ml_halted. }
  assert (Hdec : forall i,
    {c_halted (run i cfg) = true} +
    {~ c_halted (run i cfg) = true}).
  { intro i. destruct (c_halted (run i cfg)) eqn:E.
    - left. reflexivity.
    - right. intro H. discriminate. }
  destruct (minimal_witness (fun i => c_halted (run i cfg) = true)
    Hdec 527 Hhalt) as [m0 [Hm0lem [Hm0halt Hm0min]]].
  assert (Hm0pos : (1 <= m0)%nat).
  { destruct m0 as [|m0']; [|lia].
    cbn [run] in Hm0halt. rewrite HcfgNotHalt in Hm0halt.
    discriminate. }
  assert (Hbefore : forall i, i < m0 ->
    c_halted (run i cfg) = false).
  { intros i Hi.
    destruct (c_halted (run i cfg)) eqn:E; [|reflexivity].
    exfalso. exact (Hm0min i Hi E). }
  assert (Hm0Kw : (m0 <= Kw)%nat) by lia.
  assert (Hm0le527 : (m0 <= 527)%nat) by
    (unfold Kw in Hm0Kw; exact Hm0Kw).
  assert (HSm0 : S m0 < 2 ^ 32).
  { assert (H528lt1024 : 528 < 2 ^ 10) by
      (apply Nat.ltb_lt; vm_compute; reflexivity).
    assert (Hpow : 2 ^ 10 <= 2 ^ 20) by
      (apply Nat.pow_le_mono_r; lia).
    assert (H528lt : 528 < 2 ^ 20) by
      (eapply Nat.lt_le_trans; [exact H528lt1024|exact Hpow]).
    assert (Hle528 : S m0 <= 528) by lia.
    assert (HSm20 : S m0 < 2 ^ 20) by
      exact (Nat.le_lt_trans (S m0) 528 (2 ^ 20) Hle528 H528lt).
    exact (x64_lt32_of_lt20 _ HSm20). }
  assert (HclkK : (Kw <= lic_bounded_clock (lic_lift_rows always_right_rows)
      Kw (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat).
  { subst Kw c0.
    pose proof (lic_lift_rows_wellformed 0 always_right_rows
      always_right_wellformed) as Hwf'.
    assert (Hne' : lic_lift_rows always_right_rows <> []).
    { destruct always_right_rows as [|r rest]; [discriminate|].
      simpl. discriminate. }
    assert (Hlen' : Datatypes.length
        (lic_state (lic_lift_cfg lic_always_right_start)) = 0 + 2)
      by (rewrite lic_lift_cfg_state_length, always_right_state_length; lia).
    exact (lic_bounded_clock_at_least_steps_general 527 (0 + 2)
      (lic_lift_rows always_right_rows)
      (lic_head lic_always_right_start - Z.of_nat 527 - 2)
      (lic_lift_cfg lic_always_right_start)
      Hwf' Hne' Hlen'). }
  assert (Hclk : (m0 <= lic_bounded_clock (lic_lift_rows always_right_rows)
      Kw (lic_head c0 - Z.of_nat Kw - 2) (lic_lift_cfg c0))%nat) by lia.
  assert (Hlower : forall i, i < m0 ->
      0 < head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw).
  { intros i Hi.
    exact (embed_head_lower_of_wanderN cfg Kw m0 i Hi Hm0Kw). }
  assert (Hupper : forall i, i <= m0 ->
      head_of (address_run i address_step_indexed
        (embed_config cfg 0)) Kw + 1 < 2048).
  { intros i Hi.
    exact (embed_head_upper_of_wanderN cfg Kw m0 2048 i
      Hm0Kw Hi ltac:(lia)). }
  assert (Htn2048 : tape_lo + 2048 <= 2 ^ 32).
  { assert (Hlt13 : tape_lo + 2048 < 2 ^ 13) by
      (apply Nat.ltb_lt; vm_compute; reflexivity).
    assert (Hle13 : 2 ^ 13 <= 2 ^ 32) by
      (apply Nat.pow_le_mono_r; lia).
    lia. }
  subst cfg Kw c0.
  exact (lic_x64_clock_window_intro always_right_rows
    lic_always_right_start 2048 527 m0
    Hm0pos HSm0 ltac:(lia) Htn2048 Hclk Hm0halt Hbefore Hlower Hupper).
Qed.

Theorem always_right_x64_clock_reference_halted :
  X64ClockReferenceHaltedRunN 1 always_right_rows
    lic_always_right_start.
Proof.
  pose proof (nan0s_unified_image_x64_clock_window_reference_iffN 1
    always_right_rows lic_always_right_start
    always_right_wellformed always_right_rows_nonempty
    always_right_state_length always_right_ok eq_refl) as Hiff.
  exact (proj1 Hiff always_right_clock_window_halting).
Qed.

Print Assumptions always_right_forward_clock_527.
Print Assumptions always_right_native_init_527_halted.
Print Assumptions always_right_clock_window_halting.
Print Assumptions always_right_x64_clock_reference_halted.
