(** * Full-checker construction from the three dynamic residuals

    Packages the three residual reductions into a direct theorem:
    a safe embedded run whose three small dynamic residual predicates
    hold constructs the combined full checker bit
    [x64_embedded_full_check tn k L0 [7] true true = true]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralImage MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86RefIsaEmbeddedInitial
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ShadowResidual
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Theorem x64_embedded_full_check_of_residuals :
  forall tn rows c Kw m k X,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    lp_halted X = true ->
    x64_run_extra_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) ->
    x64_hwr_lp_ok_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] ->
    x64_ref_lp_shadow_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true ->
    x64_embedded_full_check tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true = true.
Proof.
  intros tn rows c Kw m k X Hready Hrun Hsafe HhaltX
    HresAddr HresHwr HresShadow.
  pose proof (x64_run_extra_of_residual_embedded tn rows c Kw m k
    Hready Hsafe HresAddr) as Hextra.
  pose proof (x64_hwr_lp_ok_check_embedded_of_residual tn rows c Kw m k
    Hsafe HresHwr) as Hhwr.
  pose proof (x64_ref_lp_shadow_check_embedded_of_residual
    tn rows c Kw m k Hsafe HresShadow) as Hshadow.
  assert (Hexact :
      x64_run_extra_halted_check_exact tn k
        (x64_embedded_loop_init tn rows c Kw m) = true).
  { apply x64_run_extra_halted_check_exact_complete.
    - rewrite Hrun. exact HhaltX.
    - exact Hextra. }
  exact (x64_embedded_full_check_of_components tn k
    (x64_embedded_loop_init tn rows c Kw m) [7] true true
    Hhwr Hshadow Hexact).
Qed.

Print Assumptions x64_embedded_full_check_of_residuals.
