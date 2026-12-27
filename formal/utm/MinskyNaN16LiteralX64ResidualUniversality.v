(** * Residual-contract reference-augmented universality

    Combines the windowed reference universality theorem with the three
    static checker reductions.  The exposed per-run contracts are now
    only the small dynamic residual predicates:

    - [x64_run_extra_residual]: register-7 load and register-3 store
      effective address bounds,
    - [x64_hwr_lp_ok_check_residual]: symbolic return-stack matching,
    - [x64_ref_lp_shadow_check_residual]: known-flag readiness and
      call-stack depth below eight. *)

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
  MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Initial
  MinskyNaN16LiteralX64RunProjection
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX64ReferenceUniversalitySplit
  MinskyNaN16LiteralX64ReferenceWindow
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ShadowResidual
  MinskyNaN16LiteralLoopInitN
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma LPReadyN_x64_embedded_loop_init_of_bounds :
  forall tn rows c Kw m,
    (m <= Kw)%nat ->
    (Kw + m + 1 < tn)%nat ->
    tape_lo + tn <= 2 ^ 32 ->
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m).
Proof.
  intros tn rows c Kw m HmKw Hltn Htn.
  unfold x64_embedded_loop_init.
  apply LPReadyN_lp_loop_initN.
  assert (H2m : 2 * m + 1 < tn) by lia.
  assert (Htn32 : tn <= 2 ^ 32) by (unfold tape_lo in Htn; lia).
  lia.
Qed.

Theorem nan0s_unified_image_x64_reference_residual_iffN :
  forall (p : nat) (rows : list WideSourceRow) (c0 : LeftInfiniteConfig),
    Forall (wide_row_wellformed p) rows ->
    rows <> [] ->
    Datatypes.length (lic_state c0) = p ->
    left_infinite_ok c0 ->
    lic_halted c0 = false ->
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
      x64_run_extra_residual tn k
        (x64_embedded_loop_init tn rows c0 Kw m)) ->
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
      x64_hwr_lp_ok_check_residual tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [7]) ->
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
      x64_ref_lp_shadow_check_residual tn k
        (x64_embedded_loop_init tn rows c0 Kw m) [7] true true) ->
    (lic_x64_window_halting rows c0 <->
     X64ReferenceHaltedRunN p rows c0).
Proof.
  intros p rows c0 Hwf Hne Hlen Hok Hhalt0
    HextraRes HhwrRes HshadowRes.
  eapply nan0s_unified_image_x64_reference_window_iffN_split;
    try assumption.
  - intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX.
    assert (Hready : LPReadyN tn
        (x64_embedded_loop_init tn rows c0 Kw m)).
    { apply LPReadyN_x64_embedded_loop_init_of_bounds; assumption. }
    exact (x64_run_extra_of_residual_embedded tn rows c0 Kw m k
      Hready Hsafe
      (HextraRes tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
        Hhaltm Hbefore Hrun Hsafe HhaltX)).
  - intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX.
    exact (x64_hwr_lp_ok_check_embedded_of_residual tn rows c0 Kw m k
      Hsafe
      (HhwrRes tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
        Hhaltm Hbefore Hrun Hsafe HhaltX)).
  - intros tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
      Hhaltm Hbefore Hrun Hsafe HhaltX.
    exact (x64_ref_lp_shadow_check_embedded_of_residual tn rows c0 Kw m k
      Hsafe
      (HshadowRes tn Kw m k X Hmpos HmKw HKw32 Hltn Hge Htn
        Hhaltm Hbefore Hrun Hsafe HhaltX)).
Qed.

Print Assumptions LPReadyN_x64_embedded_loop_init_of_bounds.
Print Assumptions nan0s_unified_image_x64_reference_residual_iffN.
