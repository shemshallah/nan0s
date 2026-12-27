(** * Concrete-step component lemmas for the control simulation

    Decomposes the one-step simulation into field updates.  This module
    proves the link-register update law from the static instruction
    shape audit. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridgeN
  MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64ControlAbstract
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

Definition r3_after (ins : InstrP) (old : bool) : bool :=
  match ins with
  | pMOVI d imm =>
      if Nat.eqb d 3 then Nat.leb 4096 imm else old
  | pLD d _ _ =>
      if Nat.eqb d 3 then true else old
  | _ => old
  end.

Lemma abs_r3_next_eq_r3_after :
  forall s ins,
    abs_r3_next s ins = r3_after ins (ca_r3hi s).
Proof. intros s ins. destruct ins; reflexivity. Qed.

Lemma r3_step_shape :
  forall tn L ins old,
    LPReadyN tn L ->
    LPInstrSideN tn L ins ->
    r3_shape (lp_pc L) ins = true ->
    lget_regN (lp_reg L) 0 = 0%N ->
    word_payload (mem_getN tn (lp_mem L) 99) = N.of_nat tape_lo ->
    (old = true -> (4096 <= lget_reg (lp_reg L) 3)%nat) ->
    (old = false -> (lget_reg (lp_reg L) 3 < 103)%nat) ->
    (Nat.eqb (lp_pc L) 22 = true -> old = true) ->
    (Nat.eqb (lp_pc L) 42 = true -> old = true) ->
    (Nat.eqb (lp_pc L) 92 = true -> old = false) ->
    (r3_after ins old = true ->
      (4096 <= lget_reg (lp_reg (lp_execN tn L ins)) 3)%nat) /\
    (r3_after ins old = false ->
      (lget_reg (lp_reg (lp_execN tn L ins)) 3 < 103)%nat).
Proof.
  intros tn L ins old Hready Hside Hsh3 Hr0 Hmem99 Hhi Hlo H22 H42 H92.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  destruct ins;
    cbn [lp_execN lp_reg lp_mem r3_after r3_shape] in *;
    cbn zeta in *.
  - (* pCMP *) exact (conj Hhi Hlo).
  - (* pJMP *) exact (conj Hhi Hlo).
  - (* pSHL *)
    destruct (Nat.eqb d 3) eqn:Ed; [cbn in Hsh3; discriminate Hsh3|].
    apply Nat.eqb_neq in Ed.
    assert (Hnew : lget_reg (lset_word (lp_reg L) d (shl32N (lget_regN (lp_reg L) a) (imm mod 32))) 3
                   = lget_reg (lp_reg L) 3).
    { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3).
      - reflexivity.
      - intro H; apply Ed; symmetry; exact H. }
    split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pSHR *)
    destruct (Nat.eqb d 3) eqn:Ed; [cbn in Hsh3; discriminate Hsh3|].
    apply Nat.eqb_neq in Ed.
    assert (Hnew : lget_reg (lset_word (lp_reg L) d (shr32N (lget_regN (lp_reg L) a) (imm mod 32))) 3
                   = lget_reg (lp_reg L) 3).
    { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3).
      - reflexivity.
      - intro H; apply Ed; symmetry; exact H. }
    split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pADD *)
    destruct (Nat.eqb d 3) eqn:Ed.
    + apply Nat.eqb_eq in Ed. subst d.
      apply andb_true_iff in Hsh3. destruct Hsh3 as [Ha HpcB].
      apply Nat.eqb_eq in Ha. subst a.
      apply orb_true_iff in HpcB. destruct HpcB as [HpcB | HpcB];
        apply andb_true_iff in HpcB; destruct HpcB as [Hpc Hb].
      * apply Nat.eqb_eq in Hpc; apply Nat.eqb_eq in Hb.
        assert (Holdtrue : old = true) by (apply H22; apply Nat.eqb_eq; exact Hpc).
        rewrite Holdtrue in *.
        split.
        -- intros _. pose proof (Hhi eq_refl) as Hside3.
           pose proof Hside as Hs. cbn [LPInstrSideN] in Hs.
           destruct Hs as [_ [_ [_ [_ Hsumb]]]].
           unfold lget_reg in *.
           rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _)
             by (rewrite Hlen; lia).
           rewrite (to_nat_mod32N_add_small _ _ Hsumb).
           lia.
        -- intros H; discriminate H.
      * apply Nat.eqb_eq in Hpc; apply Nat.eqb_eq in Hb.
        assert (Holdtrue : old = true) by (apply H42; apply Nat.eqb_eq; exact Hpc).
        rewrite Holdtrue in *.
        split.
        -- intros _. pose proof (Hhi eq_refl) as Hside3.
           pose proof Hside as Hs. cbn [LPInstrSideN] in Hs.
           destruct Hs as [_ [_ [_ [_ Hsumb]]]].
           unfold lget_reg in *.
           rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _)
             by (rewrite Hlen; lia).
           rewrite (to_nat_mod32N_add_small _ _ Hsumb).
           lia.
        -- intros H; discriminate H.
    + apply Nat.eqb_neq in Ed.
      assert (Hnew : lget_reg (lset_word (lp_reg L) d
        (mod32N (N.add (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b)))) 3
          = lget_reg (lp_reg L) 3).
      { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3);
          [reflexivity|intro H; apply Ed; symmetry; exact H]. }
      split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pSUB *)
    destruct (Nat.eqb d 3) eqn:Ed.
    + apply Nat.eqb_eq in Ed. subst d.
      apply andb_true_iff in Hsh3. destruct Hsh3 as [HpcB Hb].
      apply andb_true_iff in HpcB. destruct HpcB as [Hpc Ha].
      apply Nat.eqb_eq in Hpc. apply Nat.eqb_eq in Ha. apply Nat.eqb_eq in Hb.
      subst a. subst b.
      assert (Holdfalse : old = false) by (apply H92; apply Nat.eqb_eq; exact Hpc).
      rewrite Holdfalse in *.
      split.
      * intros H; discriminate H.
      * intros _. pose proof (Hlo eq_refl) as Holdlow.
        pose proof Hside as Hs. cbn [LPInstrSideN] in Hs.
        destruct Hs as [_ [_ [_ [_ Hle]]]].
        unfold lget_reg in *.
        rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _)
          by (rewrite Hlen; lia).
        rewrite (to_nat_sub32N _ _ (Hregs 3 ltac:(lia)) Hle).
        lia.
    + apply Nat.eqb_neq in Ed.
      assert (Hnew : lget_reg (lset_word (lp_reg L) d
        (sub32N (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))) 3
          = lget_reg (lp_reg L) 3).
      { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3);
          [reflexivity|intro H; apply Ed; symmetry; exact H]. }
      split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pLD *)
    destruct (Nat.eqb d 3) eqn:Ed.
    + apply Nat.eqb_eq in Ed. subst d.
      apply andb_true_iff in Hsh3. destruct Hsh3 as [HpcB Himm].
      apply andb_true_iff in HpcB. destruct HpcB as [Hpc Ha].
      apply Nat.eqb_eq in Hpc. apply Nat.eqb_eq in Ha. apply Nat.eqb_eq in Himm.
      subst a. subst imm.
      split.
      * intros _.
        unfold lget_reg.
        rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _)
          by (rewrite Hlen; lia).
        rewrite Hr0. cbn [N.to_nat].
        change (4096 <= N.to_nat
          (word_payload (mem_getN tn (lp_mem L) 99))).
        rewrite Hmem99, Nat2N.id. unfold tape_lo. lia.
      * intros H; discriminate H.
    + apply Nat.eqb_neq in Ed.
      assert (Hnew : lget_reg (lset_word (lp_reg L) d
        (word_payload (mem_getN tn (lp_mem L) (lget_reg (lp_reg L) a + imm)))) 3
          = lget_reg (lp_reg L) 3).
      { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3);
          [reflexivity|intro H; apply Ed; symmetry; exact H]. }
      split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pST *) exact (conj Hhi Hlo).
  - (* pMOVI *)
    destruct (Nat.eqb d 3) eqn:Ed.
    + apply Nat.eqb_eq in Ed. subst d.
      apply orb_true_iff in Hsh3. destruct Hsh3 as [Hsh3 | Hsh3].
      * apply andb_true_iff in Hsh3. destruct Hsh3 as [Hpc Himm].
        apply Nat.eqb_eq in Hpc. apply Nat.eqb_eq in Himm. subst imm.
        unfold lget_reg.
        rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _) by (rewrite Hlen; lia).
        split.
        -- intros _. cbn [N.to_nat]. lia.
        -- intros H. cbn in H. discriminate H.
      * apply andb_true_iff in Hsh3. destruct Hsh3 as [Hpc Himm].
        apply Nat.eqb_eq in Hpc. apply Nat.eqb_eq in Himm. subst imm.
        unfold lget_reg.
        rewrite (lget_regN_lset_word_eq (lp_reg L) 3 _) by (rewrite Hlen; lia).
        split.
        -- intros H. cbn in H. discriminate H.
        -- intros _. cbn [N.to_nat]. lia.
    + apply Nat.eqb_neq in Ed.
      assert (Hnew : lget_reg (lset_word (lp_reg L) d (N.of_nat imm)) 3
                     = lget_reg (lp_reg L) 3).
      { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3);
          [reflexivity|intro H; apply Ed; symmetry; exact H]. }
      split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pBOOL *)
    destruct (Nat.eqb d 3) eqn:Ed; [cbn in Hsh3; discriminate Hsh3|].
    apply Nat.eqb_neq in Ed.
    assert (Hnew : lget_reg (lset_word (lp_reg L) d
      (bool_resN tbl (lget_regN (lp_reg L) a) (lget_regN (lp_reg L) b))) 3
        = lget_reg (lp_reg L) 3).
    { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) d _ 3);
        [reflexivity|intro H; apply Ed; symmetry; exact H]. }
    split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pPUTC *) exact (conj Hhi Hlo).
  - (* pCALL *)
    assert (Hnew : lget_reg (lset_word (lp_reg L) 15
      (N.of_nat (S (lp_pc L)))) 3 = lget_reg (lp_reg L) 3).
    { unfold lget_reg. rewrite (lget_lset_neq (lp_reg L) 15 _ 3);
        [reflexivity|lia]. }
    split; intros H; [rewrite Hnew; exact (Hhi H)|rewrite Hnew; exact (Hlo H)].
  - (* pRET *) exact (conj Hhi Hlo).
  - (* pRETP *) exact (conj Hhi Hlo).
  - (* pHALT *) exact (conj Hhi Hlo).
Qed.

Print Assumptions r3_step_shape.

Lemma special_cells_step_shape :
  forall tn L ins,
    LPReadyN tn L ->
    LPInstrSideN tn L ins ->
    store_shape (lp_pc L) ins = true ->
    lget_regN (lp_reg L) 0 = 0%N ->
    negb (Nat.eqb (lp_pc L) 29) = true ->
    (Nat.eqb (lp_pc L) 58 = true ->
      (4096 <= lget_reg (lp_reg L) 3)%nat) ->
    word_payload (mem_getN tn (lp_mem (lp_execN tn L ins)) 99) =
      word_payload (mem_getN tn (lp_mem L) 99) /\
    word_payload (mem_getN tn (lp_mem (lp_execN tn L ins)) 103) =
      word_payload (mem_getN tn (lp_mem L) 103).
Proof.
  intros tn L ins Hready Hside Hsh Hr0 Hne29 Hhi58.
  destruct Hready as [Hwf _].
  destruct ins; cbn [lp_execN lp_mem store_shape] in *;
    try (split; reflexivity).
  - (* pST *)
    pose proof Hside as Hs. cbn [LPInstrSideN] in Hs.
    destruct Hs as [_ [_ Haddrlen]].
    destruct (Nat.eqb a 0) eqn:Ea.
    + apply Nat.eqb_eq in Ea. subst a.
      repeat rewrite orb_true_iff in Hsh.
      destruct Hsh as [[[H100 | H101] | H102] | H103].
      * apply Nat.eqb_eq in H100. subst imm.
        split; apply f_equal.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 100) _ 99 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 100) _ 103 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
      * apply Nat.eqb_eq in H101. subst imm.
        split; apply f_equal.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 101) _ 99 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 101) _ 103 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
      * apply Nat.eqb_eq in H102. subst imm.
        split; apply f_equal.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 102) _ 99 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 0 + 102) _ 103 Hwf Haddrlen).
           intro H; subst. unfold lget_reg in H. rewrite Hr0 in H.
           cbn [N.to_nat] in H. discriminate H.
      * apply andb_true_iff in H103. destruct H103 as [Himm Hpc].
        apply Nat.eqb_eq in Hpc.
        apply Nat.eqb_eq in Himm. subst imm.
        exfalso.
        assert (Hneq : Nat.eqb (lp_pc L) 29 <> true).
        { intro H. rewrite H in Hne29. discriminate Hne29. }
        apply Hneq. apply Nat.eqb_eq. exact Hpc.
    + destruct (Nat.eqb a 3) eqn:E3.
      * apply Nat.eqb_eq in E3. subst a.
        apply andb_true_iff in Hsh. destruct Hsh as [Himm Hpc].
        apply Nat.eqb_eq in Himm. subst imm.
        apply Nat.eqb_eq in Hpc.
        assert (Hpcb : Nat.eqb (lp_pc L) 58 = true)
          by (apply Nat.eqb_eq; exact Hpc).
        pose proof (Hhi58 Hpcb) as Hreg3.
        split; apply f_equal.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 3 + 0) _ 99 Hwf Haddrlen).
           intro H; rewrite Nat.add_0_r in H; lia.
        -- apply (mem_getN_mem_setN_neq_all tn (lp_mem L)
              (lget_reg (lp_reg L) 3 + 0) _ 103 Hwf Haddrlen).
           intro H; rewrite Nat.add_0_r in H; lia.
      * discriminate Hsh.
Qed.

Print Assumptions special_cells_step_shape.
