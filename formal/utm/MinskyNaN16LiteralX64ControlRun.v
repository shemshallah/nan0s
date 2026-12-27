(** * Safe-run residuals from the finite control simulation

    Constructs the initial [CtrlInv] for the embedded loop entry and
    inducts one-step simulation over [lp_run_safeN] to derive both the
    coupled-hardware return-stack residual and the known-flag shadow
    residual for arbitrary safe runs. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralBridge
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ShadowResidual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlShape
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralX64ControlSimStepAux
  MinskyNaN16LiteralX64ControlStepFields
  MinskyNaN16LiteralX64ControlResidualSound
  MinskyNaN16LiteralX64ControlStep
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete.

Open Scope nat_scope.

Lemma x64_embedded_loop_init_regs3 :
  forall tn rows c Kw m,
    lget_regN (lp_reg (x64_embedded_loop_init tn rows c Kw m)) 3 = 0%N.
Proof.
  intros tn rows c Kw m.
  unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_reg].
  change (lget_regN (lp_loop_init_regsN (S m)) 3 = 0%N).
  unfold lp_loop_init_regsN.
  rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 3 ltac:(lia)).
  rewrite (lget_regN_lset_word_neq _ 13 1%N 3 ltac:(lia)).
  rewrite (lget_regN_lset_word_neq _ 11 (N.of_nat (S m)) 3 ltac:(lia)).
  change (lget_regN regs0 3 = 0%N).
  apply lget_regN_regs0.
Qed.

Lemma x64_embedded_loop_init_ctrl_inv :
  forall tn rows c Kw m,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    CtrlInv tn (x64_embedded_loop_init tn rows c Kw m)
      [7] true true (mkCtrlAbs 32 [7] 32 true true false).
Proof.
  intros tn rows c Kw m Hready.
  constructor.
  - unfold x64_embedded_loop_init, lp_loop_initN. reflexivity.
  - reflexivity.
  - reflexivity.
  - reflexivity.
  - unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_reg].
    change (lget_regN (lp_loop_init_regsN (S m)) 15 = N.of_nat 32).
    apply lp_loop_init_regsN_r15.
  - cbn. intro H. discriminate H.
  - intros _. unfold lget_reg.
    rewrite x64_embedded_loop_init_regs3. cbn. lia.
  - exact Hready.
  - unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_k]. lia.
  - unfold x64_embedded_loop_init. apply x64_embedded_loop_init_reg0.
  - unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_mem].
    apply lp_loop_init_memN_payload99.
  - unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_mem].
    apply lp_loop_init_memN_payload103.
  - exact ctrl_abs_init_ok.
Qed.

Lemma x64_hwr_lp_ok_check_residual_halted :
  forall tn fuel L stack,
    lp_halted L = true ->
    x64_hwr_lp_ok_check_residual tn fuel L stack.
Proof.
  intros tn fuel L stack Hh.
  destruct fuel as [|f]; cbn [x64_hwr_lp_ok_check_residual].
  - exact I.
  - rewrite Hh. exact I.
Qed.

Lemma x64_ref_lp_shadow_check_residual_halted :
  forall tn fuel L stack zk ck,
    lp_halted L = true ->
    x64_ref_lp_shadow_check_residual tn fuel L stack zk ck.
Proof.
  intros tn fuel L stack zk ck Hh.
  destruct fuel as [|f]; cbn [x64_ref_lp_shadow_check_residual].
  - exact I.
  - rewrite Hh. exact I.
Qed.

Theorem ctrl_run_residuals :
  forall tn fuel L stack zk ck s,
    CtrlInv tn L stack zk ck s ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    x64_hwr_lp_ok_check_residual tn fuel L stack /\
    x64_ref_lp_shadow_check_residual tn fuel L stack zk ck.
Proof.
  induction fuel as [|f IH]; intros L stack zk ck s Hinv Hsafe.
  - cbn [x64_hwr_lp_ok_check_residual
         x64_ref_lp_shadow_check_residual].
    split; exact I.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_hwr_lp_ok_check_residual
           x64_ref_lp_shadow_check_residual].
      rewrite Eh. split; exact I.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      pose proof (ctrl_residual_sound tn L stack zk ck s Hinv ins Hnth)
        as [HhrStep HshStep].
      destruct (ctrl_step_sim tn L stack zk ck s ins Hinv Hnth Hside)
        as [HhaltNext | [s' [Hin Hinv']]].
      * split.
        -- cbn [x64_hwr_lp_ok_check_residual]. rewrite Eh, Hdec.
           split; [exact HhrStep|].
           exact (x64_hwr_lp_ok_check_residual_halted tn f
             (lp_execN tn L ins)
             (x64_hwr_lp_next_stack L ins stack) HhaltNext).
        -- cbn [x64_ref_lp_shadow_check_residual]. rewrite Eh, Hdec.
           cbn zeta. split; [exact HshStep|].
           exact (x64_ref_lp_shadow_check_residual_halted tn f
             (lp_execN tn L ins)
             (x64_hwr_lp_next_stack L ins stack)
             (fst (x64_ref_next_known ins (zk, ck)))
             (snd (x64_ref_next_known ins (zk, ck)))
             HhaltNext).
      * destruct (IH (lp_execN tn L ins)
            (x64_hwr_lp_next_stack L ins stack)
            (fst (x64_ref_next_known ins (zk, ck)))
            (snd (x64_ref_next_known ins (zk, ck)))
            s' Hinv' Htail) as [IHhwr IHsh].
        split.
        -- cbn [x64_hwr_lp_ok_check_residual]. rewrite Eh, Hdec.
           split; [exact HhrStep|exact IHhwr].
        -- cbn [x64_ref_lp_shadow_check_residual]. rewrite Eh, Hdec.
           cbn zeta. split; [exact HshStep|exact IHsh].
Qed.

Theorem x64_embedded_loop_residuals :
  forall tn rows c Kw m k,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_hwr_lp_ok_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] /\
    x64_ref_lp_shadow_check_residual tn k
      (x64_embedded_loop_init tn rows c Kw m) [7] true true.
Proof.
  intros tn rows c Kw m k Hready Hsafe.
  pose proof (x64_embedded_loop_init_ctrl_inv tn rows c Kw m Hready)
    as Hinv.
  exact (ctrl_run_residuals tn k
    (x64_embedded_loop_init tn rows c Kw m) [7] true true
    (mkCtrlAbs 32 [7] 32 true true false) Hinv Hsafe).
Qed.

Print Assumptions x64_embedded_loop_init_regs3.
Print Assumptions x64_embedded_loop_init_ctrl_inv.
Print Assumptions ctrl_run_residuals.
Print Assumptions x64_embedded_loop_residuals.
