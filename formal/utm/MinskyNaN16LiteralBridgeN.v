(** * Tape-size-parameterized literal executor/VM relation

    [RlpN tn] is the [mem_getN tn] view of the literal executor to Coq VM
    relation [Rlp].  The register and control relation is the same as
    the concrete one; only the memory view is parameterized by the tape
    size. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN.

Definition lp_mem_atN (tn : nat) (L : LPState) (a : nat) : N :=
  mem_getN tn (lp_mem L) a.

Lemma lp_mem_atN_eq :
  forall tn L a, lp_mem_atN tn L a = mem_getN tn (lp_mem L) a.
Proof. intros tn L a. reflexivity. Qed.

Lemma lp_mem_atN_256 :
  forall L a, lp_mem_atN 256 L a = lp_mem_at L a.
Proof.
  intros L a. unfold lp_mem_atN. rewrite mem_getN_256.
  symmetry. apply lp_mem_at_eq.
Qed.

Definition lp_to_LStateN (tn : nat) (L : LPState) : LState :=
  {| l_pc := lp_pc L;
     l_reg := fun i => N.to_nat (lget_regN (lp_reg L) i);
     l_mem := lp_mem_atN tn L;
     l_k := lp_k L;
     l_halted := lp_halted L |}.

Definition vm_of_lpN (tn : nat) (L : LPState) : VM :=
  vm_reset (lp_mem_atN tn L).

Definition RlpN (tn : nat) (L : LPState) (vm : VM) : Prop :=
  R (lp_to_LStateN tn L) vm.

Ltac split_conj_coreN :=
  repeat match goal with |- _ /\ _ => split end.

Lemma RlpN_256_iff :
  forall L vm, RlpN 256 L vm <-> Rlp L vm.
Proof.
  intros L vm. split.
  - intros H. unfold RlpN in H. unfold R in H.
    destruct H as
      (Hpc & Hregs & Hreg15 & Hlink & Hmem & Hzf & Hlf & Hk & Hhalt & Hbound).
    unfold Rlp, R, lp_to_LState.
    split_conj_coreN; try assumption; intros a.
    rewrite <- (lp_mem_atN_256 L a); apply Hmem.
  - intros H. unfold Rlp in H. unfold R in H.
    destruct H as
      (Hpc & Hregs & Hreg15 & Hlink & Hmem & Hzf & Hlf & Hk & Hhalt & Hbound).
    unfold RlpN, R, lp_to_LStateN.
    split_conj_coreN; try assumption; intros a.
    rewrite (lp_mem_atN_256 L a); apply Hmem.
Qed.

Lemma R_of_core_memN :
  forall tn L vm,
    Rlp_core L vm ->
    (forall a, vm_mem vm a = payload_word (lp_mem_atN tn L a)) ->
    RlpN tn L vm.
Proof.
  intros tn L vm Hcore Hmem.
  pose proof (rc_pc L vm Hcore) as Hpc.
  pose proof (rc_regs L vm Hcore) as Hregs.
  pose proof (rc_reg15 L vm Hcore) as Hreg15.
  pose proof (rc_link L vm Hcore) as Hlink.
  pose proof (rc_zf L vm Hcore) as Hzf.
  pose proof (rc_lf L vm Hcore) as Hlf.
  pose proof (rc_k L vm Hcore) as Hk.
  pose proof (rc_halted L vm Hcore) as Hhalt.
  pose proof (rc_bound L vm Hcore) as Hbound.
  unfold RlpN, R, lp_to_LStateN.
  split_conj_coreN.
  - exact Hpc.
  - intros i Hi. exact (Hregs i Hi).
  - exact Hreg15.
  - exact Hlink.
  - exact Hmem.
  - exact Hzf.
  - exact Hlf.
  - exact Hk.
  - exact Hhalt.
  - exact Hbound.
Qed.

Lemma vm_mem_of_lpN :
  forall tn L a,
    vm_mem (vm_of_lpN tn L) a = payload_word (lp_mem_atN tn L a).
Proof.
  intros tn L a. reflexivity.
Qed.

Lemma Rlp_core_lp_resetN :
  forall tn, Rlp_core lp_reset (vm_of_lpN tn lp_reset).
Proof.
  intros tn. constructor.
  - reflexivity.
  - intros i Hi.
    change (0 = N.to_nat (lget_regN regs0 i) mod 2 ^ 32).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0 = N.to_nat (lget_regN regs0 15) mod 2 ^ 32).
    rewrite lget_regN_regs0.
    symmetry. apply Nat.mod_0_l. exact two32_neq_0.
  - change (0 = N.to_nat (lget_regN regs0 15)).
    rewrite lget_regN_regs0. reflexivity.
  - reflexivity.
  - reflexivity.
  - change (0 < 4). lia.
  - reflexivity.
  - intros i Hi.
    change (N.to_nat (lget_regN regs0 i) < 2 ^ 32).
    rewrite lget_regN_regs0.
    pose proof one_lt_two32. lia.
Qed.

Lemma RlpN_lp_reset :
  forall tn, RlpN tn lp_reset (vm_of_lpN tn lp_reset).
Proof.
  intros tn. unfold RlpN.
  apply R_of_core_memN.
  - apply Rlp_core_lp_resetN.
  - apply vm_mem_of_lpN.
Qed.

Print Assumptions RlpN_256_iff.
Print Assumptions RlpN_lp_reset.
