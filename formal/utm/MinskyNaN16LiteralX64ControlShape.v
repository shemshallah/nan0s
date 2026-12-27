(** * Static instruction-shape audit for the concrete control simulation

    The concrete control-invariant simulation proof needs a handful of
    fixed facts about every fixture instruction: which instructions can
    write registers 15 or 3, what values/addresses those special writes
    use, and which store shapes can affect the special memory cells 99
    and 103.  All facts are checked by computation over the indexed
    fixture program and exposed through
    [fixture_ins_shape_of_nth]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts.

Open Scope nat_scope.

Fixpoint forallb_idx (P : nat -> InstrP -> bool) (i : nat)
    (l : list InstrP) : bool :=
  match l with
  | [] => true
  | x :: xs => P i x && forallb_idx P (S i) xs
  end.

Lemma forallb_idx_nth_error_gen :
  forall P l i j x,
    forallb_idx P i l = true ->
    nth_error l j = Some x ->
    P (i + j) x = true.
Proof.
  intros P l. induction l as [|a rest IH]; intros i j x H Hnth.
  - destruct j; cbn [nth_error] in Hnth; discriminate.
  - destruct j as [|k].
    + cbn [nth_error] in Hnth. inversion Hnth; subst x.
      cbn [forallb_idx] in H. apply andb_true_iff in H. destruct H as [Hpa _].
      replace (i + 0) with i by lia. exact Hpa.
    + cbn [nth_error] in Hnth.
      cbn [forallb_idx] in H. apply andb_true_iff in H. destruct H as [_ Hrest].
      specialize (IH (S i) k x Hrest).
      replace (i + S k) with (S i + k) by lia.
      exact IH.
Qed.

Definition r15_shape (pc : nat) (ins : InstrP) : bool :=
  match ins with
  | pLD d a imm =>
      if Nat.eqb d 15
      then Nat.eqb pc 34 && Nat.eqb a 0 && Nat.eqb imm 103
      else true
  | pMOVI d _ | pSHL d _ _ | pSHR d _ _ | pADD d _ _ | pSUB d _ _
  | pBOOL _ d _ _ =>
      negb (Nat.eqb d 15)
  | _ => true
  end.

Definition r3_shape (pc : nat) (ins : InstrP) : bool :=
  match ins with
  | pMOVI d imm =>
      if Nat.eqb d 3
      then (Nat.eqb pc 15 && Nat.eqb imm 4224) ||
           (Nat.eqb pc 86 && Nat.eqb imm 4)
      else true
  | pLD d a imm =>
      if Nat.eqb d 3
      then Nat.eqb pc 41 && Nat.eqb a 0 && Nat.eqb imm 99
      else true
  | pADD d a b =>
      if Nat.eqb d 3
      then Nat.eqb a 3 &&
           ((Nat.eqb pc 22 && Nat.eqb b 13) ||
            (Nat.eqb pc 42 && Nat.eqb b 2))
      else true
  | pSUB d a b =>
      if Nat.eqb d 3
      then Nat.eqb pc 92 && Nat.eqb a 3 && Nat.eqb b 13
      else true
  | pSHL d _ _ | pSHR d _ _ | pBOOL _ d _ _ =>
      negb (Nat.eqb d 3)
  | _ => true
  end.

Definition store_shape (pc : nat) (ins : InstrP) : bool :=
  match ins with
  | pST _ a imm =>
      if Nat.eqb a 0
      then Nat.eqb imm 100 || Nat.eqb imm 101 ||
           Nat.eqb imm 102 ||
           (Nat.eqb imm 103 && Nat.eqb pc 29)
      else if Nat.eqb a 3
      then Nat.eqb imm 0 && Nat.eqb pc 58
      else false
  | _ => true
  end.

Definition ins_shape (pc : nat) (ins : InstrP) : bool :=
  r15_shape pc ins && r3_shape pc ins && store_shape pc ins.

Lemma fixture_prog_full_ins_shape :
  forallb_idx ins_shape 0 fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_ins_shape_of_nth :
  forall pc ins,
    nth_error fixture_prog_full pc = Some ins ->
    ins_shape pc ins = true.
Proof.
  intros pc ins Hnth.
  pose proof (forallb_idx_nth_error_gen ins_shape fixture_prog_full
    0 pc ins fixture_prog_full_ins_shape Hnth) as H.
  replace (0 + pc) with pc in H by lia.
  exact H.
Qed.

Lemma ins_shape_r15 :
  forall pc ins,
    ins_shape pc ins = true ->
    r15_shape pc ins = true.
Proof.
  intros pc ins H.
  unfold ins_shape in H.
  apply andb_true_iff in H. destruct H as [H _].
  apply andb_true_iff in H. exact (proj1 H).
Qed.

Lemma ins_shape_r3 :
  forall pc ins,
    ins_shape pc ins = true ->
    r3_shape pc ins = true.
Proof.
  intros pc ins H.
  unfold ins_shape in H.
  apply andb_true_iff in H. destruct H as [H _].
  apply andb_true_iff in H. exact (proj2 H).
Qed.

Lemma ins_shape_store :
  forall pc ins,
    ins_shape pc ins = true ->
    store_shape pc ins = true.
Proof.
  intros pc ins H.
  unfold ins_shape in H.
  apply andb_true_iff in H. exact (proj2 H).
Qed.

Print Assumptions fixture_prog_full_ins_shape.
Print Assumptions fixture_ins_shape_of_nth.
Print Assumptions ins_shape_r15.
Print Assumptions ins_shape_r3.
Print Assumptions ins_shape_store.
