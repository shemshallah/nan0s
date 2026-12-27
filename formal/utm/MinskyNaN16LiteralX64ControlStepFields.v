(** * Concrete state-field preservation for the control simulation

    Packages all non-control field updates of one fixture step: LPReadyN,
    [lp_k < 4], register-zero, special cells 99/103, link register 15,
    and the coarse register-3 class.  The remaining simulation obligation
    is purely the pc/stack/knownness/abstract-state transition. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridgeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlShape
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralX64ControlSimStepAux
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma ctrl_step_state_fields :
  forall tn L stack zk ck s ins,
    CtrlInv tn L stack zk ck s ->
    nth_error fixture_prog_full (lp_pc L) = Some ins ->
    LPInstrSideN tn L ins ->
    LPReadyN tn (lp_execN tn L ins) /\
    lp_k (lp_execN tn L ins) < 4 /\
    lget_regN (lp_reg (lp_execN tn L ins)) 0 = 0%N /\
    word_payload (mem_getN tn (lp_mem (lp_execN tn L ins)) 99) =
      N.of_nat tape_lo /\
    word_payload (mem_getN tn (lp_mem (lp_execN tn L ins)) 103) =
      N.of_nat 7 /\
    lget_regN (lp_reg (lp_execN tn L ins)) 15 =
      N.of_nat (abs_r15_next s ins) /\
    (abs_r3_next s ins = true ->
      (4096 <= lget_reg (lp_reg (lp_execN tn L ins)) 3)%nat) /\
    (abs_r3_next s ins = false ->
      (lget_reg (lp_reg (lp_execN tn L ins)) 3 < 103)%nat).
Proof.
  intros tn L stack zk ck s ins Hinv Hnth Hside.
  pose proof (ci_ready tn L stack zk ck s Hinv) as Hready.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  pose proof (ci_pc tn L stack zk ck s Hinv) as Hpc.
  pose proof (ctrl_abs_ok_local s (ci_abs tn L stack zk ck s Hinv)) as Hloc.
  destruct (abs_local_ok_parts s Hloc) as
    [Hhwr [Hsh [Hno29 [H22 [H42 [H92 H58]]]]]].
  rewrite <- Hpc in Hno29, H22, H42, H92, H58.
  assert (Hin : In ins fixture_prog_full).
  { eapply nth_error_In. exact Hnth. }
  pose proof (fixture_ins_shape_of_nth (lp_pc L) ins Hnth) as Hshape.
  pose proof (ins_shape_r15 (lp_pc L) ins Hshape) as Hsh15.
  pose proof (ins_shape_r3 (lp_pc L) ins Hshape) as Hsh3.
  pose proof (ins_shape_store (lp_pc L) ins Hshape) as HshStore.
  assert (H58hi : Nat.eqb (lp_pc L) 58 = true ->
      (4096 <= lget_reg (lp_reg L) 3)%nat).
  { intro Hp. rewrite Hp in H58. cbn in H58.
    exact (ci_r3_hi tn L stack zk ck s Hinv H58). }
  assert (H22old : Nat.eqb (lp_pc L) 22 = true -> ca_r3hi s = true).
  { intro Hp. rewrite Hp in H22. cbn in H22. exact H22. }
  assert (H42old : Nat.eqb (lp_pc L) 42 = true -> ca_r3hi s = true).
  { intro Hp. rewrite Hp in H42. cbn in H42. exact H42. }
  assert (H92old : Nat.eqb (lp_pc L) 92 = true -> ca_r3hi s = false).
  { intro Hp. rewrite Hp in H92. cbn in H92.
    destruct (ca_r3hi s); [cbn in H92; discriminate H92|reflexivity]. }
  assert (Habs15 : abs_r15_next s ins =
      r15_after (lp_pc L) ins (ca_r15 s)).
  { unfold abs_r15_next, r15_after. rewrite <- Hpc.
    destruct ins; reflexivity. }
  pose proof (r15_step_shape tn L ins (ca_r15 s) Hlen
    (ci_r15 tn L stack zk ck s Hinv) Hsh15
    (ci_r0 tn L stack zk ck s Hinv)
    (ci_mem103 tn L stack zk ck s Hinv)) as Hr15.
  pose proof (r3_step_shape tn L ins (ca_r3hi s)
    (ci_ready tn L stack zk ck s Hinv) Hside Hsh3
    (ci_r0 tn L stack zk ck s Hinv)
    (ci_mem99 tn L stack zk ck s Hinv)
    (ci_r3_hi tn L stack zk ck s Hinv)
    (ci_r3_lo tn L stack zk ck s Hinv)
    H22old H42old H92old) as Hr3.
  assert (HnoWrite0 : x64_fixture_writes_reg0 ins = false).
  { apply fixture_in_no_write_reg0. exact Hin. }
  assert (Hcells := special_cells_step_shape tn L ins
    (ci_ready tn L stack zk ck s Hinv) Hside HshStore
    (ci_r0 tn L stack zk ck s Hinv) Hno29 H58hi).
  refine (conj _ (conj _ (conj _ (conj _ (conj _ (conj _ (conj _ _))))))).
  - apply LPReadyN_lp_execN; [exact Hside|exact (ci_ready tn L stack zk ck s Hinv)].
  - apply lp_execN_k_lt4. exact (ci_klt tn L stack zk ck s Hinv).
  - rewrite lp_execN_reg0_preserved; [exact (ci_r0 tn L stack zk ck s Hinv)|exact HnoWrite0].
  - rewrite (proj1 Hcells). exact (ci_mem99 tn L stack zk ck s Hinv).
  - rewrite (proj2 Hcells). exact (ci_mem103 tn L stack zk ck s Hinv).
  - rewrite Habs15. exact Hr15.
  - intro Hb. rewrite abs_r3_next_eq_r3_after in Hb.
    exact (proj1 Hr3 Hb).
  - intro Hb. rewrite abs_r3_next_eq_r3_after in Hb.
    exact (proj2 Hr3 Hb).
Qed.

Print Assumptions ctrl_step_state_fields.
