(** * Unconditional embedded full checker and reference universality

    Combines the finite-control residual induction, the register-7
    32-bit address residual, and the full-checker constructor to remove
    every dynamic residual premise from the x86-64 reference universality
    theorem. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlStep
  MinskyNaN16LiteralX64ControlRun
  MinskyNaN16LiteralX64AddressResidual
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ResidualCheck
  MinskyNaN16LiteralX64Bit32Audit
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceWindow
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem x64_embedded_full_check_unconditional :
  forall tn rows c Kw m k X,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    lp_halted X = true ->
    x64_embedded_full_check tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true.
Proof.
  intros tn rows c Kw m k X Hready Hrun Hsafe HhaltX.
  destruct (x64_embedded_loop_residuals tn rows c Kw m k
      Hready Hsafe) as [Hhwr Hshadow].
  pose proof (x64_run_extra_residual_embedded tn rows c Kw m k
    Hready Hsafe) as Haddr.
  exact (x64_embedded_full_check_of_residuals tn rows c Kw m k X
    Hready Hrun Hsafe HhaltX Haddr Hhwr Hshadow).
Qed.

Theorem nan0s_unified_image_x64_reference_full_iffN :
  forall (p : nat) (rows : list WideSourceRow)
    (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
    (lic_x64_window_halting rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0.
  eapply nan0s_unified_image_x64_reference_window_iffN;
    try assumption.
  intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
    Hhaltm Hbefore Hrun Hsafe HhaltX.
  assert (Hwin : X64Window32 tn Kw m).
  { repeat split; assumption. }
  pose proof (x64_window32_ready tn rows c0 Kw m Hwin) as Hready.
  exact (x64_embedded_full_check_unconditional tn rows c0 Kw m k X
    Hready Hrun Hsafe HhaltX).
Qed.

Print Assumptions x64_embedded_full_check_unconditional.
Print Assumptions nan0s_unified_image_x64_reference_full_iffN.
