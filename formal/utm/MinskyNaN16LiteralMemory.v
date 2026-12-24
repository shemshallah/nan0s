(** * ST memory bridge: block invariant and update lemmas

    [mem_set] updates one of the five [MemP] block lists.  The ST
    refinement needs the block lengths to survive every update so the
    updated index remains inside its list.  This module starts with the
    invariant and the list-level update facts; the projection lemmas
    [mem_get_mem_set_eq]/[_neq] are the next layer. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
From NaNLM Require Import MinskyNaN16LiteralMachine MinskyNaN16LiteralDecode.

Open Scope nat_scope.

Definition MemP_wf (m : MemP) : Prop :=
  List.length (mp_low m) = 99 /\
  List.length (mp_data m) = 1477 /\
  List.length (mp_pad m) = 2520 /\
  List.length (mp_tape m) = 256 /\
  List.length (mp_str m) = 14.

Lemma lset_word_length :
  forall (l : list N) i v,
    List.length (lset_word l i v) = List.length l.
Proof.
  intros l. induction l as [|x xs IH]; intros i v.
  - reflexivity.
  - destruct i; simpl; [reflexivity|rewrite IH; reflexivity].
Qed.

Lemma lget_regN_lset_word_eq :
  forall r i v,
    i < List.length r ->
    lget_regN (lset_word r i v) i = v.
Proof.
  intros r. induction r as [|x xs IH]; intros i v Hi.
  - simpl in Hi. lia.
  - destruct i as [|i].
    + reflexivity.
    + simpl. apply IH. simpl in Hi. lia.
Qed.

Lemma lget_regN_lset_word_neq :
  forall r i v j,
    j <> i ->
    lget_regN (lset_word r i v) j = lget_regN r j.
Proof.
  intros r. induction r as [|x xs IH]; intros i v j Hneq.
  - destruct i, j; simpl; reflexivity.
  - destruct i as [|i], j as [|j].
    + exfalso. apply Hneq. reflexivity.
    + reflexivity.
    + reflexivity.
    + simpl. apply IH. intro H. apply Hneq. now f_equal.
Qed.

Lemma MemP_wf_reset : MemP_wf reset_mem.
Proof.
  unfold MemP_wf, reset_mem.
  repeat split;
    rewrite ?firstn_length, ?skipn_length;
    rewrite ?literal_image_4366; cbn; lia.
Qed.

Lemma MemP_wf_mem_set :
  forall m a v, MemP_wf m -> MemP_wf (mem_set m a v).
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5).
  unfold MemP_wf, mem_set.
  destruct (a <? tape_lo) eqn:E1;
    destruct (a <? data_hi) eqn:E2;
    destruct (a <? code_hi) eqn:E3;
    destruct (a <? tape_hi) eqn:E4;
    cbn;
    repeat split;
    try (rewrite lset_word_length);
    assumption.
Qed.

Print Assumptions MemP_wf_reset.
Print Assumptions MemP_wf_mem_set.

Lemma nth_lset_word_eq :
  forall (l : list N) i v,
    i < List.length l ->
    nth i (lset_word l i v) 0%N = v.
Proof.
  intros l. induction l as [|x xs IH]; intros i v Hi.
  - simpl in Hi. lia.
  - destruct i as [|i].
    + reflexivity.
    + simpl. apply IH. simpl in Hi. lia.
Qed.

Lemma mem_get_mem_set_low :
  forall m a v, MemP_wf m -> a < code_hi ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5) Ha.
  unfold mem_set, mem_get.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold code_hi, tape_lo in *; lia).
  assert (E2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; unfold code_hi, data_hi in *; lia).
  assert (E3 : (a <? code_hi) = true)
    by (apply Nat.ltb_lt; exact Ha).
  rewrite E1, E2, E3. cbn.
  apply nth_lset_word_eq. rewrite H1. unfold code_hi in Ha. exact Ha.
Qed.

Lemma mem_get_mem_set_data :
  forall m a v, MemP_wf m -> code_hi <= a -> a < data_hi ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_set, mem_get.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold tape_lo, data_hi, code_hi in *; lia).
  assert (E2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (E3 : (a <? code_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E2, E3. cbn.
  apply nth_lset_word_eq.
  rewrite H2. unfold data_lo, data_hi, code_hi in *. lia.
Qed.

Lemma mem_get_mem_set_pad :
  forall m a v, MemP_wf m -> data_hi <= a -> a < tape_lo ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_set, mem_get.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (E2 : (a <? data_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E2. cbn.
  apply nth_lset_word_eq.
  rewrite H3. unfold pad_lo, data_hi, tape_lo in *. lia.
Qed.

Lemma mem_get_mem_set_tape :
  forall m a v, MemP_wf m -> tape_lo <= a -> a < tape_hi ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_set, mem_get.
  assert (E1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  assert (E4 : (a <? tape_hi) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  rewrite E1, E4. cbn.
  apply nth_lset_word_eq.
  rewrite H4. unfold tape_lo, tape_hi in *. lia.
Qed.

Lemma mem_get_mem_set_str :
  forall m a v, MemP_wf m -> tape_hi <= a -> a < 4366 ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_set, mem_get.
  assert (E1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; unfold tape_lo, tape_hi in *; lia).
  assert (E4 : (a <? tape_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E4. cbn.
  apply nth_lset_word_eq.
  rewrite H5. unfold str_lo, tape_hi in *. lia.
Qed.

Lemma mem_get_mem_set_eq :
  forall m a v, MemP_wf m -> a < 4366 ->
    mem_get (mem_set m a v) a = v.
Proof.
  intros m a v Hwf Ha.
  destruct (a <? code_hi) eqn:E3.
  - apply mem_get_mem_set_low; auto.
    apply Nat.ltb_lt in E3. exact E3.
  - apply Nat.ltb_ge in E3.
    destruct (a <? data_hi) eqn:E2.
    + apply mem_get_mem_set_data; auto.
      apply Nat.ltb_lt in E2. exact E2.
    + apply Nat.ltb_ge in E2.
      destruct (a <? tape_lo) eqn:E1.
      * apply mem_get_mem_set_pad; auto.
        apply Nat.ltb_lt in E1. exact E1.
      * apply Nat.ltb_ge in E1.
        destruct (a <? tape_hi) eqn:E4.
        -- apply mem_get_mem_set_tape; auto.
           apply Nat.ltb_lt in E4. exact E4.
        -- apply Nat.ltb_ge in E4.
           apply mem_get_mem_set_str; auto.
Qed.

Print Assumptions mem_get_mem_set_eq.
Lemma nth_lset_word_neq :
  forall (l : list N) i v j,
    j <> i ->
    nth j (lset_word l i v) 0%N = nth j l 0%N.
Proof.
  intros l. induction l as [|x xs IH]; intros i v j Hneq.
  - destruct i, j; simpl; reflexivity.
  - destruct i as [|i], j as [|j].
    + exfalso. apply Hneq. reflexivity.
    + reflexivity.
    + reflexivity.
    + simpl. apply IH. intro H. apply Hneq. now f_equal.
Qed.

Lemma mem_get_mem_set_low_neq :
  forall m a v x,
    MemP_wf m -> a < code_hi -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x (H1 & H2 & H3 & H4 & H5) Ha Hx Hneq.
  unfold mem_set, mem_get.
  assert (A1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold code_hi, tape_lo in *; lia).
  assert (A2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; unfold code_hi, data_hi in *; lia).
  assert (A3 : (a <? code_hi) = true)
    by (apply Nat.ltb_lt; exact Ha).
  rewrite A1, A2, A3.
  destruct (x <? tape_lo) eqn:X1;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    destruct (x <? tape_hi) eqn:X4;
    cbn.
  all: try reflexivity.
  all: apply nth_lset_word_neq; lia.
Qed.

Print Assumptions mem_get_mem_set_low_neq.

Lemma mem_get_mem_set_data_neq :
  forall m a v x,
    MemP_wf m -> code_hi <= a -> a < data_hi -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x (H1 & H2 & H3 & H4 & H5) Hlo Hhi Hx Hneq.
  unfold code_hi, data_lo in Hlo.
  unfold mem_set, mem_get.
  assert (A1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold data_hi, tape_lo in *; lia).
  assert (A2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (A3 : (a <? code_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite A1, A2, A3.
  destruct (x <? tape_lo) eqn:X1;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    destruct (x <? tape_hi) eqn:X4;
    cbn.
  all: try (apply Nat.ltb_lt in X1);
       try (apply Nat.ltb_ge in X1);
       try (apply Nat.ltb_lt in X2);
       try (apply Nat.ltb_ge in X2);
       try (apply Nat.ltb_lt in X3);
       try (apply Nat.ltb_ge in X3);
       try (apply Nat.ltb_lt in X4);
       try (apply Nat.ltb_ge in X4).
  all: try reflexivity.
  all: apply nth_lset_word_neq.
  all: intro Hidx; apply Hneq; unfold data_lo, code_hi in *; lia.
Qed.

Lemma mem_get_mem_set_pad_neq :
  forall m a v x,
    MemP_wf m -> data_hi <= a -> a < tape_lo -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x (H1 & H2 & H3 & H4 & H5) Hlo Hhi Hx Hneq.
  unfold data_hi, pad_lo in Hlo.
  unfold mem_set, mem_get.
  assert (A1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (A2 : (a <? data_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite A1, A2.
  destruct (x <? tape_lo) eqn:X1;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    destruct (x <? tape_hi) eqn:X4;
    cbn.
  all: try (apply Nat.ltb_lt in X1);
       try (apply Nat.ltb_ge in X1);
       try (apply Nat.ltb_lt in X2);
       try (apply Nat.ltb_ge in X2);
       try (apply Nat.ltb_lt in X3);
       try (apply Nat.ltb_ge in X3);
       try (apply Nat.ltb_lt in X4);
       try (apply Nat.ltb_ge in X4).
  all: try reflexivity.
  all: apply nth_lset_word_neq.
  all: intro Hidx; apply Hneq; unfold pad_lo, data_hi in *; lia.
Qed.

Lemma mem_get_mem_set_tape_neq :
  forall m a v x,
    MemP_wf m -> tape_lo <= a -> a < tape_hi -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x (H1 & H2 & H3 & H4 & H5) Hlo Hhi Hx Hneq.
  unfold mem_set, mem_get.
  assert (A1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  assert (A4 : (a <? tape_hi) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  rewrite A1, A4.
  destruct (x <? tape_lo) eqn:X1;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    destruct (x <? tape_hi) eqn:X4;
    cbn.
  all: try (apply Nat.ltb_lt in X1);
       try (apply Nat.ltb_ge in X1);
       try (apply Nat.ltb_lt in X2);
       try (apply Nat.ltb_ge in X2);
       try (apply Nat.ltb_lt in X3);
       try (apply Nat.ltb_ge in X3);
       try (apply Nat.ltb_lt in X4);
       try (apply Nat.ltb_ge in X4).
  all: try reflexivity.
  all: apply nth_lset_word_neq.
  all: intro Hidx; apply Hneq; unfold tape_lo in *; lia.
Qed.

Lemma mem_get_mem_set_str_neq :
  forall m a v x,
    MemP_wf m -> tape_hi <= a -> a < 4366 -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x (H1 & H2 & H3 & H4 & H5) Hlo Hhi Hx Hneq.
  unfold tape_hi, str_lo in Hlo.
  unfold mem_set, mem_get.
  assert (A1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; unfold tape_lo, tape_hi in *; lia).
  assert (A4 : (a <? tape_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite A1, A4.
  destruct (x <? tape_lo) eqn:X1;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    destruct (x <? tape_hi) eqn:X4;
    cbn.
  all: try (apply Nat.ltb_lt in X1);
       try (apply Nat.ltb_ge in X1);
       try (apply Nat.ltb_lt in X2);
       try (apply Nat.ltb_ge in X2);
       try (apply Nat.ltb_lt in X3);
       try (apply Nat.ltb_ge in X3);
       try (apply Nat.ltb_lt in X4);
       try (apply Nat.ltb_ge in X4).
  all: try reflexivity.
  all: apply nth_lset_word_neq.
  all: intro Hidx; apply Hneq; unfold str_lo, tape_hi in *; lia.
Qed.

Lemma mem_get_mem_set_neq :
  forall m a v x,
    MemP_wf m -> a < 4366 -> x < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x Hwf Ha Hx Hneq.
  destruct (a <? code_hi) eqn:A3.
  - apply Nat.ltb_lt in A3.
    apply mem_get_mem_set_low_neq; auto.
  - apply Nat.ltb_ge in A3.
    destruct (a <? data_hi) eqn:A2.
    + apply Nat.ltb_lt in A2.
      apply mem_get_mem_set_data_neq; auto.
    + apply Nat.ltb_ge in A2.
      destruct (a <? tape_lo) eqn:A1.
      * apply Nat.ltb_lt in A1.
        apply mem_get_mem_set_pad_neq; auto.
      * apply Nat.ltb_ge in A1.
        destruct (a <? tape_hi) eqn:A4.
        -- apply Nat.ltb_lt in A4.
           apply mem_get_mem_set_tape_neq; auto.
        -- apply Nat.ltb_ge in A4.
           apply mem_get_mem_set_str_neq; auto.
Qed.

Print Assumptions mem_get_mem_set_neq.

(** ** Reads beyond the 4366-word image

    The five blocks cover exactly [0,4366).  A larger address reads the
    tail of [mp_str], where the block invariant gives the default.  This
    is the outer branch needed to project the total ST update. *)

Lemma mem_get_high :
  forall m x, MemP_wf m -> 4366 <= x -> mem_get m x = 0%N.
Proof.
  intros m x (H1 & H2 & H3 & H4 & H5) Hx.
  unfold mem_get, tape_lo, tape_hi, str_lo.
  assert (E1 : (x <? 4096) = false) by (apply Nat.ltb_ge; lia).
  assert (E4 : (x <? 4352) = false) by (apply Nat.ltb_ge; lia).
  rewrite E1, E4.
  rewrite nth_overflow by (rewrite H5; lia).
  reflexivity.
Qed.

Lemma mem_get_mem_set_neq_all :
  forall m a v x,
    MemP_wf m -> a < 4366 -> x <> a ->
    mem_get (mem_set m a v) x = mem_get m x.
Proof.
  intros m a v x Hwf Ha Hneq.
  destruct (x <? 4366) eqn:Hx.
  - apply Nat.ltb_lt in Hx.
    apply mem_get_mem_set_neq; auto.
  - apply Nat.ltb_ge in Hx.
    assert (Hwf' : MemP_wf (mem_set m a v))
      by (apply MemP_wf_mem_set; exact Hwf).
    rewrite (mem_get_high (mem_set m a v) x Hwf' Hx).
    rewrite (mem_get_high m x Hwf Hx).
    reflexivity.
Qed.

Print Assumptions mem_get_mem_set_neq_all.

(** ** Tape-size-parameterized memory well-formedness *)

Definition MemP_wfN (N : nat) (m : MemP) : Prop :=
  List.length (mp_low m) = 99 /\
  List.length (mp_data m) = 1477 /\
  List.length (mp_pad m) = 2520 /\
  List.length (mp_tape m) = N /\
  List.length (mp_str m) = 14.

Lemma MemP_wfN_256 :
  forall m, MemP_wfN 256 m <-> MemP_wf m.
Proof.
  intros m. unfold MemP_wfN, MemP_wf. tauto.
Qed.

Lemma MemP_wfN_tape :
  forall N m, MemP_wfN N m -> List.length (mp_tape m) = N.
Proof.
  intros N m [_ [_ [_ [H _]]]]. exact H.
Qed.

Lemma MemP_wfN_mem_setN :
  forall N m a v, MemP_wfN N m -> MemP_wfN N (mem_setN N m a v).
Proof.
  intros N m a v (H1 & H2 & H3 & H4 & H5).
  unfold MemP_wfN, mem_setN.
  destruct (a <? tape_lo) eqn:E1;
    destruct (a <? data_hi) eqn:E2;
    destruct (a <? code_hi) eqn:E3;
    destruct (a <? tape_hi_of N) eqn:E4;
    cbn;
    repeat split;
    try (rewrite lset_word_length);
    assumption.
Qed.

Lemma mem_getN_below :
  forall tn m a, a < tape_lo -> mem_getN tn m a = mem_get m a.
Proof.
  intros tn m a Ha. unfold mem_getN, mem_get.
  assert (E : (a <? tape_lo) = true) by (apply Nat.ltb_lt; exact Ha).
  rewrite E. reflexivity.
Qed.

Lemma mem_getN_tape :
  forall N m a i, MemP_wfN N m -> i < N -> a = tape_lo + i ->
    mem_getN N m a = nth i (mp_tape m) 0%N.
Proof.
  intros N m a i Hwf Hi Ha. subst a.
  unfold mem_getN.
  assert (E1 : (tape_lo + i <? tape_lo) = false)
    by (apply Nat.ltb_ge; lia).
  assert (E4 : (tape_lo + i <? tape_hi_of N) = true)
    by (apply Nat.ltb_lt; unfold tape_hi_of; lia).
  rewrite E1, E4. cbn.
  rewrite Nat.sub_0_r. reflexivity.
Qed.

Lemma mem_getN_mem_setN_tape :
  forall N m a v,
    MemP_wfN N m -> tape_lo <= a -> a < tape_hi_of N ->
    mem_getN N (mem_setN N m a v) a = v.
Proof.
  intros N m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_setN, mem_getN.
  assert (E1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  assert (E4 : (a <? tape_hi_of N) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  rewrite E1, E4. cbn.
  apply nth_lset_word_eq.
  rewrite H4. unfold tape_hi_of in Hhi. lia.
Qed.

Print Assumptions MemP_wfN_mem_setN.
Print Assumptions mem_getN_tape.
Print Assumptions mem_getN_mem_setN_tape.

Lemma lset_word_neq :
  forall (l : list N) i j v,
    i <> j -> nth j (lset_word l i v) 0%N = nth j l 0%N.
Proof.
  intros l. induction l as [|x xs IH]; intros i j v Hij.
  - reflexivity.
  - destruct i as [|i]; destruct j as [|j]; cbn.
    + exfalso. apply Hij. reflexivity.
    + reflexivity.
    + reflexivity.
    + apply IH. intro H. apply Hij. now f_equal.
Qed.

Lemma mem_getN_mem_setN_tape_neq :
  forall tn m a v x,
    MemP_wfN tn m ->
    tape_lo <= a -> a < tape_hi_of tn ->
    tape_lo <= x -> x < tape_hi_of tn ->
    x <> a ->
    mem_getN tn (mem_setN tn m a v) x = mem_getN tn m x.
Proof.
  intros tn m a v x Hwf Hla Hha Hlx Hhx Hneq.
  unfold mem_setN, mem_getN.
  assert (E1a : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hla).
  assert (E4a : (a <? tape_hi_of tn) = true)
    by (apply Nat.ltb_lt; exact Hha).
  assert (E1x : (x <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hlx).
  assert (E4x : (x <? tape_hi_of tn) = true)
    by (apply Nat.ltb_lt; exact Hhx).
  rewrite E1a, E4a, E1x, E4x. cbn.
  apply lset_word_neq.
  intro H. apply Hneq.
  rewrite <- (Nat.sub_add tape_lo x ltac:(lia)).
  rewrite <- H.
  apply Nat.sub_add. lia.
Qed.

Lemma mem_getN_mem_setN_below_window :
  forall tn m a v x,
    a < tape_lo ->
    tape_lo <= x -> x < tape_hi_of tn ->
    mem_getN tn (mem_setN tn m a v) x = mem_getN tn m x.
Proof.
  intros tn m a v x Ha Hlx Hhx.
  assert (E1a : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; exact Ha).
  assert (E1x : (x <? tape_lo) = false)
    by (apply Nat.ltb_ge; exact Hlx).
  assert (E4x : (x <? tape_hi_of tn) = true)
    by (apply Nat.ltb_lt; exact Hhx).
  assert (Htape : mp_tape (mem_setN tn m a v) = mp_tape m).
  { unfold mem_setN. rewrite E1a.
    destruct (a <? data_hi); destruct (a <? code_hi); reflexivity. }
  unfold mem_getN.
  rewrite E1x, E4x, Htape. reflexivity.
Qed.

Print Assumptions lset_word_neq.
Print Assumptions mem_getN_mem_setN_tape_neq.
Print Assumptions mem_getN_mem_setN_below_window.

(** ** N-parameterized projection lemmas

    The analogues of [mem_get_mem_set_{eq,neq}] and
    [mem_get_mem_set_neq_all] for a tape of size [tn].  The low, data
    and pad blocks do not depend on the tape bound; the tape and string
    blocks use [tape_hi_of tn]/[str_lo_of tn]. *)

Lemma mem_getN_mem_setN_low :
  forall tn m a v, MemP_wfN tn m -> a < code_hi ->
    mem_getN tn (mem_setN tn m a v) a = v.
Proof.
  intros tn m a v (H1 & H2 & H3 & H4 & H5) Ha.
  unfold mem_setN, mem_getN.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold code_hi, tape_lo in *; lia).
  assert (E2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; unfold code_hi, data_hi in *; lia).
  assert (E3 : (a <? code_hi) = true)
    by (apply Nat.ltb_lt; exact Ha).
  rewrite E1, E2, E3. cbn.
  apply nth_lset_word_eq. rewrite H1. unfold code_hi in Ha. exact Ha.
Qed.

Lemma mem_getN_mem_setN_data :
  forall tn m a v, MemP_wfN tn m -> code_hi <= a -> a < data_hi ->
    mem_getN tn (mem_setN tn m a v) a = v.
Proof.
  intros tn m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_setN, mem_getN.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; unfold tape_lo, data_hi, code_hi in *; lia).
  assert (E2 : (a <? data_hi) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (E3 : (a <? code_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E2, E3. cbn.
  apply nth_lset_word_eq.
  rewrite H2. unfold data_lo, data_hi, code_hi in *. lia.
Qed.

Lemma mem_getN_mem_setN_pad :
  forall tn m a v, MemP_wfN tn m -> data_hi <= a -> a < tape_lo ->
    mem_getN tn (mem_setN tn m a v) a = v.
Proof.
  intros tn m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_setN, mem_getN.
  assert (E1 : (a <? tape_lo) = true)
    by (apply Nat.ltb_lt; exact Hhi).
  assert (E2 : (a <? data_hi) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E2. cbn.
  apply nth_lset_word_eq.
  rewrite H3. unfold pad_lo, data_hi, tape_lo in *. lia.
Qed.

Lemma mem_getN_mem_setN_str :
  forall tn m a v, MemP_wfN tn m ->
    tape_hi_of tn <= a -> a < image_len_of tn ->
    mem_getN tn (mem_setN tn m a v) a = v.
Proof.
  intros tn m a v (H1 & H2 & H3 & H4 & H5) Hlo Hhi.
  unfold mem_setN, mem_getN.
  assert (E1 : (a <? tape_lo) = false)
    by (apply Nat.ltb_ge; unfold tape_hi_of in Hlo; lia).
  assert (E4 : (a <? tape_hi_of tn) = false)
    by (apply Nat.ltb_ge; exact Hlo).
  rewrite E1, E4. cbn.
  apply nth_lset_word_eq.
  rewrite H5.
  assert (Hsl : str_lo_of tn = tape_hi_of tn) by reflexivity.
  assert (Hil : image_len_of tn = str_lo_of tn + 14) by reflexivity.
  rewrite Hil in Hhi.
  rewrite <- Hsl in Hlo.
  assert (Hsum : a - str_lo_of tn + str_lo_of tn = a)
    by (apply Nat.sub_add; exact Hlo).
  rewrite <- Hsum in Hhi.
  replace (str_lo_of tn + 14) with (14 + str_lo_of tn) in Hhi
    by (rewrite Nat.add_comm; reflexivity).
  apply (Nat.add_lt_mono_r _ _ (str_lo_of tn)).
  exact Hhi.
Qed.

Lemma mem_getN_mem_setN_eq :
  forall tn m a v, MemP_wfN tn m -> a < image_len_of tn ->
    mem_getN tn (mem_setN tn m a v) a = v.
Proof.
  intros tn m a v Hwf Ha.
  destruct (a <? code_hi) eqn:E3.
  - apply mem_getN_mem_setN_low; auto. now apply Nat.ltb_lt.
  - apply Nat.ltb_ge in E3.
    destruct (a <? data_hi) eqn:E2.
    + apply mem_getN_mem_setN_data; auto. now apply Nat.ltb_lt.
    + apply Nat.ltb_ge in E2.
      destruct (a <? tape_lo) eqn:E1.
      * apply mem_getN_mem_setN_pad; auto. now apply Nat.ltb_lt.
      * apply Nat.ltb_ge in E1.
        destruct (a <? tape_hi_of tn) eqn:E4.
        -- apply mem_getN_mem_setN_tape; auto. now apply Nat.ltb_lt.
        -- apply Nat.ltb_ge in E4.
           apply mem_getN_mem_setN_str; auto.
Qed.

Lemma mem_getN_mem_setN_low_neq :
  forall tn m a v x,
    MemP_wfN tn m -> a < tape_lo -> x < tape_lo -> x <> a ->
    mem_getN tn (mem_setN tn m a v) x = mem_getN tn m x.
Proof.
  intros tn m a v x (H1 & H2 & H3 & H4 & H5) Ha Hx Hneq.
  unfold mem_setN, mem_getN.
  assert (A1 : (a <? tape_lo) = true) by (apply Nat.ltb_lt; exact Ha).
  assert (X1 : (x <? tape_lo) = true) by (apply Nat.ltb_lt; exact Hx).
  rewrite A1, X1.
  destruct (a <? data_hi) eqn:A2;
    destruct (a <? code_hi) eqn:A3;
    destruct (x <? data_hi) eqn:X2;
    destruct (x <? code_hi) eqn:X3;
    cbn.
  all: try reflexivity.
  all: apply lset_word_neq.
  all: intro Hidx; apply Hneq.
  all: try (apply Nat.ltb_lt in A2); try (apply Nat.ltb_ge in A2);
       try (apply Nat.ltb_lt in A3); try (apply Nat.ltb_ge in A3);
       try (apply Nat.ltb_lt in X2); try (apply Nat.ltb_ge in X2);
       try (apply Nat.ltb_lt in X3); try (apply Nat.ltb_ge in X3);
       unfold code_hi, data_lo, data_hi, pad_lo in *.
  all: try (match goal with
            | H : ?x - ?o = ?a - ?o |- ?x = ?a =>
              assert (Hx : x - o + o = x) by (apply Nat.sub_add; lia);
              assert (Ha : a - o + o = a) by (apply Nat.sub_add; lia);
              rewrite <- Hx, <- Ha, H; reflexivity
            end).
  all: lia.
Qed.

Lemma sub_eq_cancel :
  forall s x a, s <= x -> s <= a -> x - s = a - s -> x = a.
Proof.
  intros s x a Hx Ha Heq.
  rewrite <- (Nat.sub_add s x Hx), <- (Nat.sub_add s a Ha), Heq.
  reflexivity.
Qed.

Lemma mem_getN_mem_setN_neq :
  forall tn m a v x,
    MemP_wfN tn m -> a < image_len_of tn -> x < image_len_of tn ->
    x <> a ->
    mem_getN tn (mem_setN tn m a v) x = mem_getN tn m x.
Proof.
  intros tn m a v x Hwf Ha Hx Hneq.
  destruct (a <? tape_lo) eqn:A1.
  - destruct (x <? tape_lo) eqn:X1.
    + apply Nat.ltb_lt in A1. apply Nat.ltb_lt in X1.
      apply mem_getN_mem_setN_low_neq; auto.
    + unfold mem_setN, mem_getN. rewrite A1, X1.
      destruct (a <? data_hi); destruct (a <? code_hi);
        destruct (x <? tape_hi_of tn); cbn; reflexivity.
  - destruct (x <? tape_lo) eqn:X1.
    + unfold mem_setN, mem_getN. rewrite A1, X1.
      destruct (a <? tape_hi_of tn);
        destruct (x <? data_hi); destruct (x <? code_hi); cbn; reflexivity.
    + unfold mem_setN, mem_getN. rewrite A1, X1.
      destruct (a <? tape_hi_of tn) eqn:A4;
        destruct (x <? tape_hi_of tn) eqn:X4; cbn.
      * apply lset_word_neq. intro Hidx. apply Hneq.
        apply Nat.ltb_ge in A1. apply Nat.ltb_ge in X1.
        assert (Hx' : x - tape_lo + tape_lo = x) by (apply Nat.sub_add; lia).
        assert (Ha' : a - tape_lo + tape_lo = a) by (apply Nat.sub_add; lia).
        rewrite <- Hx', <- Ha', Hidx; reflexivity.
      * reflexivity.
      * reflexivity.
      * apply lset_word_neq. intro Hidx. apply Hneq.
        apply (sub_eq_cancel (tape_hi_of tn));
          [ apply Nat.ltb_ge in X4; exact X4
          | apply Nat.ltb_ge in A4; exact A4
          | symmetry; exact Hidx ].
Qed.

Lemma mem_getN_high :
  forall tn m x, MemP_wfN tn m -> image_len_of tn <= x ->
    mem_getN tn m x = 0%N.
Proof.
  intros tn m x (H1 & H2 & H3 & H4 & H5) Hx.
  unfold mem_getN, image_len_of, str_lo_of, tape_hi_of, tape_lo in *.
  assert (E1 : (x <? 4096) = false) by (apply Nat.ltb_ge; lia).
  assert (E4 : (x <? 4096 + tn) = false) by (apply Nat.ltb_ge; lia).
  rewrite E1, E4.
  rewrite nth_overflow by (rewrite H5; lia).
  reflexivity.
Qed.

Lemma mem_getN_mem_setN_neq_all :
  forall tn m a v x,
    MemP_wfN tn m -> a < image_len_of tn -> x <> a ->
    mem_getN tn (mem_setN tn m a v) x = mem_getN tn m x.
Proof.
  intros tn m a v x Hwf Ha Hneq.
  destruct (x <? image_len_of tn) eqn:Hx.
  - apply Nat.ltb_lt in Hx.
    apply mem_getN_mem_setN_neq; auto.
  - apply Nat.ltb_ge in Hx.
    rewrite (mem_getN_high tn (mem_setN tn m a v) x
      (MemP_wfN_mem_setN tn m a v Hwf) Hx).
    rewrite (mem_getN_high tn m x Hwf Hx).
    reflexivity.
Qed.

Print Assumptions mem_getN_mem_setN_eq.
Print Assumptions mem_getN_mem_setN_neq.
Print Assumptions mem_getN_high.
Print Assumptions mem_getN_mem_setN_neq_all.
