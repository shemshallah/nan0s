(** * Concrete-step component lemmas for the control simulation

    Decomposes the one-step simulation into field updates.  This module
    proves the link-register update law from the static instruction
    shape audit. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralX64ControlShape
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralX86Concrete
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Lemma lget_lset_neq :
  forall reg d v i,
    i <> d ->
    lget_regN (lset_word reg d v) i = lget_regN reg i.
Proof.
  intros reg d v i Hne.
  apply lget_regN_lset_word_neq.
  exact Hne.
Qed.

Definition r15_after (pc : nat) (ins : InstrP) (old : nat) : nat :=
  match ins with
  | pCALL _ => S pc
  | pLD d _ _ => if Nat.eqb d 15 then 7 else old
  | _ => old
  end.

Lemma r15_step_shape :
  forall tn L ins old,
    List.length (lp_reg L) = 16 ->
    lget_regN (lp_reg L) 15 = N.of_nat old ->
    r15_shape (lp_pc L) ins = true ->
    lget_regN (lp_reg L) 0 = 0%N ->
    word_payload (mem_getN tn (lp_mem L) 103) = N.of_nat 7 ->
    lget_regN (lp_reg (lp_execN tn L ins)) 15 =
    N.of_nat (r15_after (lp_pc L) ins old).
Proof.
  intros tn L ins old Hlen Hold Hshape Hr0 Hmem103.
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | target | |
                 p |];
    cbn [lp_execN lp_reg r15_after r15_shape] in *.
  - (* pCMP *) exact Hold.
  - (* pJMP *) exact Hold.
  - (* pSHL *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pSHR *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pADD *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pSUB *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pLD *)
    destruct (Nat.eqb d 15) eqn:Ed.
    + apply Nat.eqb_eq in Ed. subst d.
      apply andb_true_iff in Hshape. destruct Hshape as [Hshape Himm].
      apply andb_true_iff in Hshape. destruct Hshape as [Hpc Ha].
      apply Nat.eqb_eq in Hpc. apply Nat.eqb_eq in Ha.
      apply Nat.eqb_eq in Himm. subst a. subst imm.
      rewrite (lget_regN_lset_word_eq (lp_reg L) 15 _)
        by (rewrite Hlen; lia).
      unfold lget_reg. rewrite Hr0. cbn [N.to_nat].
      change (word_payload (mem_getN tn (lp_mem L) 103) = N.of_nat 7).
      exact Hmem103.
    + apply Nat.eqb_neq in Ed.
      rewrite (lget_lset_neq (lp_reg L) d _ 15).
      2: { intro H; apply Ed; symmetry; exact H. }
      exact Hold.
  - (* pST *) exact Hold.
  - (* pMOVI *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pBOOL *)
    destruct (Nat.eqb d 15) eqn:Ed; [discriminate Hshape|].
    apply Nat.eqb_neq in Ed.
    rewrite (lget_lset_neq (lp_reg L) d _ 15).
    2: { intro H; apply Ed; symmetry; exact H. }
    exact Hold.
  - (* pPUTC *) exact Hold.
  - (* pCALL *)
    rewrite (lget_regN_lset_word_eq (lp_reg L) 15 _)
      by (rewrite Hlen; lia).
    reflexivity.
  - (* pRET *) exact Hold.
  - (* pRETP *) exact Hold.
  - (* pHALT *) exact Hold.
Qed.

Print Assumptions r15_step_shape.
