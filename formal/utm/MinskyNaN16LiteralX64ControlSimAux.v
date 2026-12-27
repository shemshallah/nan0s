(** * Auxiliary facts for the concrete control-invariant simulation

    Defines the concrete relation [CtrlInv] linking an LP state, symbolic
    return stack and known-flag shadow to an abstract [CtrlAbs] state,
    and collects the basic flag/condition and local-state extraction
    lemmas used by the one-step simulation proof. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridgeN
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralX64ShadowResidual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlShape
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Record CtrlInv (tn : nat) (L : LPState) (stack : list nat)
    (zk ck : bool) (s : CtrlAbs) : Prop := mkCtrlInv {
  ci_pc : lp_pc L = ca_pc s;
  ci_stack : stack = ca_stack s;
  ci_zk : zk = ca_zk s;
  ci_ck : ck = ca_ck s;
  ci_r15 : lget_regN (lp_reg L) 15 = N.of_nat (ca_r15 s);
  ci_r3_hi : ca_r3hi s = true ->
    (4096 <= lget_reg (lp_reg L) 3)%nat;
  ci_r3_lo : ca_r3hi s = false ->
    (lget_reg (lp_reg L) 3 < 103)%nat;
  ci_ready : LPReadyN tn L;
  ci_klt : lp_k L < 4;
  ci_r0 : lget_regN (lp_reg L) 0 = 0%N;
  ci_mem99 : word_payload (mem_getN tn (lp_mem L) 99) =
    N.of_nat tape_lo;
  ci_mem103 : word_payload (mem_getN tn (lp_mem L) 103) =
    N.of_nat 7;
  ci_abs : ctrl_abs_ok s = true
}.

Lemma abs_local_ok_parts :
  forall s,
    abs_local_ok s = true ->
    abs_hwr_res_ok s = true /\
    abs_shadow_res_ok s = true /\
    negb (Nat.eqb (ca_pc s) 29) = true /\
    (if Nat.eqb (ca_pc s) 22 then ca_r3hi s else true) = true /\
    (if Nat.eqb (ca_pc s) 42 then ca_r3hi s else true) = true /\
    (if Nat.eqb (ca_pc s) 92 then negb (ca_r3hi s) else true) = true /\
    (if Nat.eqb (ca_pc s) 58 then ca_r3hi s else true) = true.
Proof.
  intros s H.
  unfold abs_local_ok in H.
  apply andb_true_iff in H. destruct H as [H6 G].
  apply andb_true_iff in H6. destruct H6 as [H5 F].
  apply andb_true_iff in H5. destruct H5 as [H4 E].
  apply andb_true_iff in H4. destruct H4 as [H3 D].
  apply andb_true_iff in H3. destruct H3 as [H2 C].
  apply andb_true_iff in H2. destruct H2 as [A B].
  repeat split; assumption.
Qed.

Lemma x64_lp_k_pack_eq :
  forall L,
    lp_k L < 4 ->
    pack_k (x64_lp_zf L) (x64_lp_cf L) = lp_k L.
Proof.
  intros L Hk.
  unfold x64_lp_zf, x64_lp_cf.
  destruct (lp_k L) as [|[|[|[|k]]]] eqn:Ek;
    try reflexivity; lia.
Qed.

Lemma x86_pred_holds_lp_eq :
  forall L p,
    lp_k L < 4 ->
    lp_k L <> 3 ->
    x86_pred_holds p (x64_lp_zf L) (x64_lp_cf L) =
    pred_passes (pred_nat p) (lp_k L).
Proof.
  intros L p Hlt Hne.
  pose proof (x64_lp_k_pack_eq L Hlt) as Hpack.
  rewrite (x86_pred_holds_matches_pack_k p
    (x64_lp_zf L) (x64_lp_cf L)).
  - rewrite Hpack. reflexivity.
  - intro H3. apply Hne. rewrite <- Hpack. exact H3.
Qed.

Print Assumptions abs_local_ok_parts.
Print Assumptions x64_lp_k_pack_eq.
Print Assumptions x86_pred_holds_lp_eq.
