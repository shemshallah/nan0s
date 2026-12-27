(** * Residual hwr/shadow checks follow from the abstract control invariant *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralRunSafeN
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX86
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ShadowResidual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma stack_ok_of_abs :
  forall tn L stack zk ck s,
    CtrlInv tn L stack zk ck s ->
    stack_head_eq_bool (ca_stack s) (ca_r15 s) = true ->
    x64_hwr_lp_stack_ok L stack = true.
Proof.
  intros tn L stack zk ck s Hinv Hhead.
  unfold stack_head_eq_bool in Hhead.
  destruct (ca_stack s) as [|top tail] eqn:Est.
  { discriminate Hhead. }
  apply Nat.eqb_eq in Hhead.
  unfold x64_hwr_lp_stack_ok.
  rewrite (ci_stack tn L stack zk ck s Hinv).
  rewrite Est. cbn. rewrite Hhead.
  rewrite (ci_r15 tn L stack zk ck s Hinv).
  rewrite Nat2N.id.
  apply Nat.eqb_refl.
Qed.

Lemma ctrl_residual_sound :
  forall tn L stack zk ck s,
    CtrlInv tn L stack zk ck s ->
    forall ins,
      nth_error fixture_prog_full (lp_pc L) = Some ins ->
      x64_hwr_lp_stack_residual L stack ins /\
      x64_ref_lp_shadow_residual stack zk ck ins.
Proof.
  intros tn L stack zk ck s Hinv ins Hnth.
  pose proof (ctrl_abs_ok_local s (ci_abs tn L stack zk ck s Hinv)) as Hloc.
  destruct (abs_local_ok_parts s Hloc) as
    [Hhwr [Hsh [Hno29 [H22 [H42 [H92 H58]]]]]].
  unfold abs_hwr_res_ok in Hhwr.
  unfold abs_shadow_res_ok in Hsh.
  rewrite <- (ci_pc tn L stack zk ck s Hinv) in Hhwr, Hsh.
  rewrite Hnth in Hhwr, Hsh.
  destruct ins;
    cbn [x64_hwr_lp_stack_residual x64_ref_lp_shadow_residual] in *;
    try (split; [exact I|exact I]).
  - (* pJMP *)
    split; [exact I|].
    destruct p; cbn in *; try exact I.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
  - (* pCALL *)
    split; [exact I|].
    rewrite (ci_stack tn L stack zk ck s Hinv). exact Hsh.
  - (* pRET *)
    split.
    + exact (stack_ok_of_abs tn L stack zk ck s Hinv Hhwr).
    + exact I.
  - (* pRETP *)
    split.
    + destruct (x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L));
        [|exact I].
      exact (stack_ok_of_abs tn L stack zk ck s Hinv Hhwr).
    + try rewrite (ci_zk tn L stack zk ck s Hinv).
      try rewrite (ci_ck tn L stack zk ck s Hinv).
      exact Hsh.
Qed.

Print Assumptions ctrl_residual_sound.
