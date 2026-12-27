(** * Bridging the explicit 32-bit x86 window to reference universality

    Shows that the source-side window predicate
    [lic_x64_window_halting] is exactly the existence of a 32-bit
    window [X64Window32 tn Kw m], and restates the reference-augmented
    universality theorem with that explicit 32-bit contract in place of
    the six separate arithmetic bounds. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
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
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceUniversalitySplit
  MinskyNaN16LiteralX86BinaryHalt MinskyNaN16LiteralX86BinaryHaltPC
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralLoopRep
  MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralWanderN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData
  MinskyNaN16LiteralX64Bit32Audit
  MinskyNaN16LiteralX64ReferenceWindow.

Open Scope nat_scope.

Theorem lic_x64_window_halting_window32_iff :
  forall (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    lic_x64_window_halting rows c0 <->
    exists Kw m tn,
      (1 <= m)%nat /\
      X64Window32 tn Kw m /\
      c_halted (run m (lic_native_init rows c0 Kw)) = true.
Proof.
  intros rows c0. split.
  - intros [Kw [m [Hmpos [HmKw [Hsum Hhalt]]]]].
    destruct (x64_window32_exists_of_witness Kw m Hmpos HmKw Hsum)
      as [tn Hw].
    exists Kw, m, tn.
    split; [exact Hmpos|split; [exact Hw|exact Hhalt]].
  - intros [Kw [m [tn [Hmpos [Hw Hhalt]]]]].
    exists Kw, m.
    destruct (x64_window32_triple tn Kw m Hmpos Hw)
      as [_ [HmKw Hsum]].
    repeat split; assumption.
Qed.

Theorem nan0s_unified_image_x64_reference_window32_iffN :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (forall tn Kw m k X,
      (1 <= m)%nat ->
      X64Window32 tn Kw m ->
      c_halted (run m (lic_native_init rows c0 Kw)) = true ->
      (forall i, i < m ->
        c_halted (run i (lic_native_init rows c0 Kw)) = false) ->
      lp_runN tn k (x64_embedded_loop_init tn rows c0 Kw m) = X ->
      lp_run_safeN tn k (x64_embedded_loop_init tn rows c0 Kw m)
        fixture_prog_full ->
      lp_halted X = true ->
      x64_embedded_full_check tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true = true) ->
    (lic_x64_window_halting rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0 Hfull.
  eapply nan0s_unified_image_x64_reference_window_iffN;
    try assumption.
  intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
    Hhaltm Hbefore Hrun Hsafe HhaltX.
  apply (Hfull tn Kw m k X Hmpos).
  - repeat split; assumption.
  - exact Hhaltm.
  - exact Hbefore.
  - exact Hrun.
  - exact Hsafe.
  - exact HhaltX.
Qed.

Print Assumptions lic_x64_window_halting_window32_iff.
Print Assumptions nan0s_unified_image_x64_reference_window32_iffN.
