(** * Split component-checker interface for reference-augmented universality

    Proves that the combined full checker is equivalent to its three
    component checkers (exact extra-bound halted checker, coupled
    hardware LP checker and reference known-flag shadow checker), and
    restates the reference-augmented universality theorem using those
    component contracts directly. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86RefIsaFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RelocFixtureRun MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralLoopRep MinskyNaN16LiteralWanderN
  MinskyNaN16Universality MinskyTable MinskyLeftInfinite
  MinskyWideSource MinskyNaN16LiteralX64FullReferenceCheck.

Open Scope nat_scope.

Theorem x64_embedded_full_check_iff_components :
  forall tn fuel L stack zk ck,
    x64_embedded_full_check tn fuel L stack zk ck = true <->
    x64_run_extra_halted_check_exact tn fuel L = true /\
    x64_hwr_lp_ok_check tn fixture_prog_full fuel L stack = true /\
    x64_ref_lp_shadow_check tn fixture_prog_full fuel L stack zk ck = true.
Proof.
  intros tn fuel L stack zk ck.
  split.
  - intro Hfull.
    assert (Hold := x64_embedded_full_check_old tn fuel L stack zk ck Hfull).
    destruct (x64_run_extra_halted_check_exact_sound tn fuel L Hold)
      as [Hhalt _].
    destruct (x64_embedded_full_check_prefix tn fuel fuel L stack zk ck
      Hfull Hhalt) as [Hhwr Hshadow].
    split; [exact Hold|].
    split; assumption.
  - intros [Hold [Hhwr Hshadow]].
    exact (x64_embedded_full_check_of_components tn fuel L stack zk ck
      Hhwr Hshadow Hold).
Qed.

Theorem nan0s_unified_image_x64_reference_halt_iffN_split :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall Kw m, (m <= Kw)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      tape_lo + Kw + m + 2 <= 2 ^ 32) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_run_extra tn k (x64_embedded_loop_init tn rows c0 Kw m)) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_hwr_lp_ok_check tn fixture_prog_full k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] = true) ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      (m <= Kw)%nat ->
      (Kw < 2 ^ 32)%nat ->
      (Kw + m + 1 < tn)%nat ->
      (264 <= tn)%nat ->
      (tape_lo + tn <= 2 ^ 32)%nat ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_ref_lp_shadow_check tn fixture_prog_full k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true = true) ->
    (left_infinite_eventually_halts rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hbound Hextra
    Hhwr Hshadow.
  eapply nan0s_unified_image_x64_reference_halt_iffN;
    try assumption.
  intros tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
    Hhaltm Hbefore Hrun Hsafe HhaltX.
  apply (proj2 (x64_embedded_full_check_iff_components tn k
    (x64_embedded_loop_init tn rows c0 Kw m) [7] true true)).
  split; [|split].
  - apply x64_run_extra_halted_check_exact_complete.
    + rewrite Hrun. exact HhaltX.
    + apply (Hextra tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
        Hhaltm Hbefore Hrun Hsafe HhaltX).
  - apply (Hhwr tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX).
  - apply (Hshadow tn Kw m k X Hmpos HmKw HKw32 Hsum Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX).
Qed.

Print Assumptions x64_embedded_full_check_iff_components.
Print Assumptions nan0s_unified_image_x64_reference_halt_iffN_split.
