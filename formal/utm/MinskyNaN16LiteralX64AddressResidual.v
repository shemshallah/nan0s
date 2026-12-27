(** * Discharging the register-7 32-bit address residual

    On the finite control automaton, the only fixture instructions that
    write register 7 are [SHL 7 8 3] and [ADD 7 7 5].  Register 7 stays
    a multiple of eight; at the single [ADD] site register 5 holds 104,
    and a finite predecessor closure tracks the PCs where this remains
    true.  Therefore every positive-displacement load through register 7
    has a 32-bit effective address. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralImage MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridgeN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX64BinaryHalt MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX64ControlAbstract
  MinskyNaN16LiteralX64ControlSimAux
  MinskyNaN16LiteralX64ControlStep
  MinskyNaN16LiteralX64ControlRun
  MinskyNaN16LiteralX64ControlResidual
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralBridge.

Open Scope nat_scope.

(** ** Static register-use and address-shape checks *)

Definition x64_need_r5 (pc : nat) : bool :=
  (Nat.leb 45 pc && Nat.leb pc 77) ||
  (Nat.leb 79 pc && Nat.leb pc 80).

Definition x64_fixture_writes_reg5 (ins : InstrP) : bool :=
  match ins with
  | pSHL d _ _ | pSHR d _ _ | pADD d _ _ | pSUB d _ _ =>
      Nat.eqb d 5
  | pLD d _ _ | pMOVI d _ | pBOOL _ d _ _ => Nat.eqb d 5
  | _ => false
  end.

Definition x64_fixture_writes_reg7 (ins : InstrP) : bool :=
  match ins with
  | pSHL d _ _ | pSHR d _ _ | pADD d _ _ | pSUB d _ _ =>
      Nat.eqb d 7
  | pLD d _ _ | pMOVI d _ | pBOOL _ d _ _ => Nat.eqb d 7
  | _ => false
  end.

Definition x64_r7_write_shape (ins : InstrP) : bool :=
  match ins with
  | pSHL d a imm =>
      if Nat.eqb d 7
      then Nat.eqb a 8 && Nat.eqb imm 3
      else true
  | pADD d a b =>
      if Nat.eqb d 7
      then Nat.eqb a 7 && Nat.eqb b 5
      else true
  | pSHR d _ _ | pSUB d _ _ | pLD d _ _ | pMOVI d _ |
    pBOOL _ d _ _ => negb (Nat.eqb d 7)
  | _ => true
  end.

Definition x64_ld7_imm_shape (ins : InstrP) : bool :=
  match ins with
  | pLD _ 7 imm => Nat.leb imm 5
  | _ => true
  end.

Definition x64_ins_sets_r5_104 (ins : InstrP) : bool :=
  match ins with
  | pMOVI d imm => Nat.eqb d 5 && Nat.eqb imm 104
  | _ => false
  end.

Lemma fixture_prog_full_r7_shape :
  forallb x64_r7_write_shape fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_prog_full_ld7_shape :
  forallb x64_ld7_imm_shape fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma fixture_in_r7_shape :
  forall ins,
    In ins fixture_prog_full ->
    x64_r7_write_shape ins = true.
Proof.
  intros ins Hin.
  exact (forallb_forall_in InstrP x64_r7_write_shape
    fixture_prog_full fixture_prog_full_r7_shape ins Hin).
Qed.

Lemma fixture_in_ld7_shape :
  forall ins,
    In ins fixture_prog_full ->
    x64_ld7_imm_shape ins = true.
Proof.
  intros ins Hin.
  exact (forallb_forall_in InstrP x64_ld7_imm_shape
    fixture_prog_full fixture_prog_full_ld7_shape ins Hin).
Qed.

Lemma fixture_in_r7_write_cases :
  forall ins,
    In ins fixture_prog_full ->
    x64_fixture_writes_reg7 ins = true ->
    ins = pSHL 7 8 3 \/ ins = pADD 7 7 5.
Proof.
  intros ins Hin Hw.
  pose proof (fixture_in_r7_shape ins Hin) as Hsh.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | |
                 p |];
    cbn [x64_fixture_writes_reg7 x64_r7_write_shape] in *;
    try discriminate Hw.
  - (* pSHL *)
    apply Nat.eqb_eq in Hw. subst d.
    cbn in Hsh. apply andb_true_iff in Hsh.
    destruct Hsh as [H8 H3].
    apply Nat.eqb_eq in H8. apply Nat.eqb_eq in H3.
    subst a imm. left. reflexivity.
  - (* pSHR *) rewrite Hw in Hsh. discriminate Hsh.
  - (* pADD *)
    apply Nat.eqb_eq in Hw. subst d.
    cbn in Hsh. apply andb_true_iff in Hsh.
    destruct Hsh as [H7 H5].
    apply Nat.eqb_eq in H7. apply Nat.eqb_eq in H5.
    subst a b. right. reflexivity.
  - (* pSUB *) rewrite Hw in Hsh. discriminate Hsh.
  - (* pLD *) rewrite Hw in Hsh. discriminate Hsh.
  - (* pMOVI *) rewrite Hw in Hsh. discriminate Hsh.
  - (* pBOOL *) rewrite Hw in Hsh. discriminate Hsh.
Qed.

Definition ctrl_r5_transition_ok (s : CtrlAbs) : bool :=
  let ins := nth (ca_pc s) fixture_prog_full pHALT in
  forallb (fun s' =>
    negb (x64_need_r5 (ca_pc s')) ||
    x64_need_r5 (ca_pc s) ||
    x64_ins_sets_r5_104 ins)
    (abs_step s).

Definition ctrl_r5_nowrite_ok (s : CtrlAbs) : bool :=
  negb (x64_need_r5 (ca_pc s)) ||
  negb (x64_fixture_writes_reg5
    (nth (ca_pc s) fixture_prog_full pHALT)).

Definition ctrl_r5_padd_need_ok (s : CtrlAbs) : bool :=
  match nth (ca_pc s) fixture_prog_full pHALT with
  | pADD 7 7 5 => x64_need_r5 (ca_pc s)
  | _ => true
  end.

Lemma ctrl_r5_transition_test :
  forallb ctrl_r5_transition_ok ctrl_states = true.
Proof. vm_compute. reflexivity. Qed.

Lemma ctrl_r5_nowrite_test :
  forallb ctrl_r5_nowrite_ok ctrl_states = true.
Proof. vm_compute. reflexivity. Qed.

Lemma ctrl_r5_padd_need_test :
  forallb ctrl_r5_padd_need_ok ctrl_states = true.
Proof. vm_compute. reflexivity. Qed.

Lemma ctrl_need_r5_next :
  forall s s',
    ctrl_abs_ok s = true ->
    In s' (abs_step s) ->
    x64_need_r5 (ca_pc s') = true ->
    x64_need_r5 (ca_pc s) = true \/
    x64_ins_sets_r5_104
      (nth (ca_pc s) fixture_prog_full pHALT) = true.
Proof.
  intros s s' Hok Hin Hnext.
  assert (HinS : In s ctrl_states) by (apply ctrl_memb_in; exact Hok).
  pose proof (forallb_forall_in CtrlAbs ctrl_r5_transition_ok
    ctrl_states ctrl_r5_transition_test s HinS) as Hrow.
  unfold ctrl_r5_transition_ok in Hrow.
  pose proof (forallb_forall_in CtrlAbs
    (fun t =>
      negb (x64_need_r5 (ca_pc t)) ||
      x64_need_r5 (ca_pc s) ||
      x64_ins_sets_r5_104
        (nth (ca_pc s) fixture_prog_full pHALT))
    (abs_step s) Hrow s' Hin) as Hentry.
  apply orb_true_iff in Hentry. destruct Hentry as [Hentry | Hins].
  - apply orb_true_iff in Hentry. destruct Hentry as [Hnot | Hneed].
    + apply negb_true_iff in Hnot. rewrite Hnext in Hnot.
      discriminate Hnot.
    + left. exact Hneed.
  - right. exact Hins.
Qed.

Lemma ctrl_need_r5_no_write :
  forall s ins,
    ctrl_abs_ok s = true ->
    x64_need_r5 (ca_pc s) = true ->
    nth_error fixture_prog_full (ca_pc s) = Some ins ->
    x64_fixture_writes_reg5 ins = false.
Proof.
  intros s ins Hok Hneed Hnth.
  assert (HinS : In s ctrl_states) by (apply ctrl_memb_in; exact Hok).
  pose proof (forallb_forall_in CtrlAbs ctrl_r5_nowrite_ok
    ctrl_states ctrl_r5_nowrite_test s HinS) as Hrow.
  unfold ctrl_r5_nowrite_ok in Hrow.
  apply orb_true_iff in Hrow. destruct Hrow as [Hnot | Hnw].
  - apply negb_true_iff in Hnot. rewrite Hneed in Hnot.
    discriminate Hnot.
  - apply negb_true_iff in Hnw.
    assert (Hnthn :
        nth (ca_pc s) fixture_prog_full pHALT = ins).
    { eapply nth_error_nth. exact Hnth. }
    rewrite <- Hnthn. exact Hnw.
Qed.

Lemma ctrl_need_r5_for_padd :
  forall s,
    ctrl_abs_ok s = true ->
    nth (ca_pc s) fixture_prog_full pHALT = pADD 7 7 5 ->
    x64_need_r5 (ca_pc s) = true.
Proof.
  intros s Hok Hnth.
  assert (HinS : In s ctrl_states) by (apply ctrl_memb_in; exact Hok).
  pose proof (forallb_forall_in CtrlAbs ctrl_r5_padd_need_ok
    ctrl_states ctrl_r5_padd_need_test s HinS) as Hrow.
  unfold ctrl_r5_padd_need_ok in Hrow.
  rewrite Hnth in Hrow. exact Hrow.
Qed.

(** ** Register changes under fixture shapes *)

Lemma lget_reg7_lset_word_neq :
  forall reg d v,
    d <> 7 ->
    lget_regN (lset_word reg d v) 7 = lget_regN reg 7.
Proof.
  intros reg d v Hd.
  apply lget_regN_lset_word_neq. lia.
Qed.

Lemma lget_reg5_lset_word_neq :
  forall reg d v,
    d <> 5 ->
    lget_regN (lset_word reg d v) 5 = lget_regN reg 5.
Proof.
  intros reg d v Hd.
  apply lget_regN_lset_word_neq. lia.
Qed.

Lemma fixture_reg7_unchanged :
  forall tn L ins,
    x64_fixture_writes_reg7 ins = false ->
    lget_regN (lp_reg (lp_execN tn L ins)) 7 =
    lget_regN (lp_reg L) 7.
Proof.
  intros tn L ins Hw.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | |
                 p |];
    cbn [lp_execN lp_reg x64_fixture_writes_reg7] in *;
    try reflexivity.
  - (* pSHL *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pSHR *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pADD *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pSUB *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pLD *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pMOVI *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pBOOL *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg7_lset_word_neq. exact Hw.
  - (* pCALL *)
    rewrite (lget_reg7_lset_word_neq (lp_reg L) 15
      (N.of_nat (S (lp_pc L))) ltac:(lia)).
    reflexivity.
Qed.

Lemma fixture_reg5_unchanged :
  forall tn L ins,
    x64_fixture_writes_reg5 ins = false ->
    lget_regN (lp_reg (lp_execN tn L ins)) 5 =
    lget_regN (lp_reg L) 5.
Proof.
  intros tn L ins Hw.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | |
                 p |];
    cbn [lp_execN lp_reg x64_fixture_writes_reg5] in *;
    try reflexivity.
  - (* pSHL *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pSHR *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pADD *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pSUB *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pLD *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pMOVI *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pBOOL *)
    apply Nat.eqb_neq in Hw.
    apply lget_reg5_lset_word_neq. exact Hw.
  - (* pCALL *)
    rewrite (lget_reg5_lset_word_neq (lp_reg L) 15
      (N.of_nat (S (lp_pc L))) ltac:(lia)).
    reflexivity.
Qed.

Lemma ins_sets_r5_104_sound :
  forall tn L ins,
    List.length (lp_reg L) = 16 ->
    x64_ins_sets_r5_104 ins = true ->
    lget_regN (lp_reg (lp_execN tn L ins)) 5 = 104%N.
Proof.
  intros tn L ins Hlen H.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | |
                 p |];
    cbn [x64_ins_sets_r5_104] in H; try discriminate H.
  apply andb_true_iff in H. destruct H as [Hd Himm].
  apply Nat.eqb_eq in Hd. apply Nat.eqb_eq in Himm.
  subst d imm.
  cbn [lp_execN lp_reg].
  rewrite (lget_regN_lset_word_eq (lp_reg L) 5 (N.of_nat 104))
    by (rewrite Hlen; lia).
  reflexivity.
Qed.

(** ** Arithmetic helpers *)

Lemma nat_mul8_mod8 :
  forall n,
    (n * 8) mod 8 = 0.
Proof.
  intros n.
  replace (n * 8) with (0 + n * 8) by lia.
  rewrite (Nat.mod_add 0 n 8) by lia.
  apply Nat.mod_0_l. lia.
Qed.

Lemma nat_mod8_add104 :
  forall n,
    n mod 8 = 0 ->
    (n + 104) mod 8 = 0.
Proof.
  intros n Hn.
  replace (n + 104) with (n + 13 * 8) by lia.
  rewrite (Nat.mod_add n 13 8) by lia.
  exact Hn.
Qed.

Lemma nat_mod8_lt_two32_add5 :
  forall n,
    n < 2 ^ 32 ->
    n mod 8 = 0 ->
    n + 5 < 2 ^ 32.
Proof.
  intros n Hlt Hmod.
  assert (Hn : n = 8 * (n / 8)).
  { pose proof (Nat.div_mod n 8) as Hdm.
    rewrite Hmod in Hdm.
    lia. }
  assert (Hpow : 2 ^ 32 = 8 * 2 ^ 29).
  { change (2 ^ (3 + 29) = 2 ^ 3 * 2 ^ 29).
    rewrite Nat.pow_add_r. reflexivity. }
  assert (Hq : n / 8 < 2 ^ 29).
  { apply (Nat.div_lt_upper_bound n 8 (2 ^ 29)); [lia|].
    rewrite <- Hpow. exact Hlt. }
  lia.
Qed.

(** ** Dynamic address invariant *)

Definition X64AddrInv (L : LPState) : Prop :=
  N.to_nat (lget_regN (lp_reg L) 7) mod 8 = 0 /\
  (x64_need_r5 (lp_pc L) = true ->
    lget_regN (lp_reg L) 5 = 104%N).

Lemma x64_embedded_loop_init_reg7 :
  forall tn rows c Kw m,
    lget_regN (lp_reg (x64_embedded_loop_init tn rows c Kw m)) 7 = 0%N.
Proof.
  intros tn rows c Kw m.
  unfold x64_embedded_loop_init, lp_loop_initN. cbn [lp_reg].
  change (lget_regN (lp_loop_init_regsN (S m)) 7 = 0%N).
  unfold lp_loop_init_regsN.
  rewrite (lget_regN_lset_word_neq _ 15 (N.of_nat 32) 7 ltac:(lia)).
  rewrite (lget_regN_lset_word_neq _ 13 1%N 7 ltac:(lia)).
  rewrite (lget_regN_lset_word_neq _ 11 (N.of_nat (S m)) 7 ltac:(lia)).
  change (lget_regN regs0 7 = 0%N).
  apply lget_regN_regs0.
Qed.

Lemma X64AddrInv_init :
  forall tn rows c Kw m,
    X64AddrInv (x64_embedded_loop_init tn rows c Kw m).
Proof.
  intros tn rows c Kw m. split.
  - rewrite x64_embedded_loop_init_reg7. cbn. reflexivity.
  - intro H.
    unfold x64_embedded_loop_init, lp_loop_initN in H.
    cbn [lp_pc] in H.
    assert (Hno : x64_need_r5 32 = false) by (vm_compute; reflexivity).
    rewrite Hno in H. discriminate H.
Qed.

Lemma X64AddrInv_step :
  forall tn L stack zk ck s ins s',
    CtrlInv tn L stack zk ck s ->
    X64AddrInv L ->
    nth_error fixture_prog_full (lp_pc L) = Some ins ->
    LPInstrSideN tn L ins ->
    In s' (abs_step s) ->
    lp_pc (lp_execN tn L ins) = ca_pc s' ->
    X64AddrInv (lp_execN tn L ins).
Proof.
  intros tn L stack zk ck s ins s'
    Hinv Haddr Hnth Hside Hin HpcNext.
  destruct (ci_ready tn L stack zk ck s Hinv)
    as [_ _ Hlen Hregs].
  pose proof (ci_pc tn L stack zk ck s Hinv) as Hpc.
  pose proof (ci_abs tn L stack zk ck s Hinv) as Habs.
  assert (HnthAbs :
      nth_error fixture_prog_full (ca_pc s) = Some ins).
  { rewrite <- Hpc. exact Hnth. }
  assert (HnthNth :
      nth (ca_pc s) fixture_prog_full pHALT = ins).
  { eapply nth_error_nth. exact HnthAbs. }
  assert (HinIns : In ins fixture_prog_full).
  { eapply nth_error_In. exact Hnth. }
  split.
  - (* register 7 remains a multiple of eight *)
    destruct (x64_fixture_writes_reg7 ins) eqn:Hw7.
    + destruct (fixture_in_r7_write_cases ins HinIns Hw7)
        as [Hins | Hins].
      * rewrite Hins in Hside.
        rewrite Hins.
        unfold LPInstrSideN in Hside.
        cbn beta iota zeta in Hside.
        destruct Hside as [_ [_ [_ [Himm Hov]]]].
        cbn [lp_execN lp_reg].
        rewrite (lget_regN_lset_word_eq (lp_reg L) 7
          (shl32N (lget_regN (lp_reg L) 8) (3 mod 32)))
          by (rewrite Hlen; lia).
        change (N.to_nat
          (shl32N (lget_regN (lp_reg L) 8) 3) mod 8 = 0).
        rewrite (to_nat_shl32N (lget_regN (lp_reg L) 8) 3
          (Hregs 8 ltac:(lia)) Hov).
        rewrite Nat.shiftl_mul_pow2.
        apply nat_mul8_mod8.
      * rewrite Hins in Hside, HnthNth.
        rewrite Hins.
        unfold LPInstrSideN in Hside.
        cbn beta iota zeta in Hside.
        destruct Hside as [_ [_ [_ [_ Hsum]]]].
        assert (Hneed : x64_need_r5 (lp_pc L) = true).
        { rewrite Hpc.
          apply (ctrl_need_r5_for_padd s Habs).
          rewrite HnthNth. reflexivity. }
        pose proof (proj2 Haddr Hneed) as Hr5eq.
        cbn [lp_execN lp_reg].
        rewrite (lget_regN_lset_word_eq (lp_reg L) 7
          (mod32N (N.add (lget_regN (lp_reg L) 7)
                         (lget_regN (lp_reg L) 5))))
          by (rewrite Hlen; lia).
        rewrite (to_nat_mod32N_add_small _ _ Hsum).
        rewrite Hr5eq.
        change ((N.to_nat (lget_regN (lp_reg L) 7) + 104) mod 8 = 0).
        apply nat_mod8_add104.
        exact (proj1 Haddr).
    + rewrite (fixture_reg7_unchanged tn L ins Hw7).
      exact (proj1 Haddr).
  - (* the predecessor-closed register-5 condition *)
    intro HneedL'.
    assert (HneedNextS : x64_need_r5 (ca_pc s') = true).
    { rewrite <- HpcNext. exact HneedL'. }
    destruct (ctrl_need_r5_next s s' Habs Hin HneedNextS)
      as [HneedCur | Hset].
    + assert (HnoWrite : x64_fixture_writes_reg5 ins = false).
      { apply (ctrl_need_r5_no_write s ins Habs HneedCur HnthAbs). }
      rewrite (fixture_reg5_unchanged tn L ins HnoWrite).
      apply (proj2 Haddr). rewrite Hpc. exact HneedCur.
    + rewrite HnthNth in Hset.
      exact (ins_sets_r5_104_sound tn L ins Hlen Hset).
Qed.

Lemma x64_step_extra_residual_ld_not7 :
  forall L d a imm,
    a <> 7 ->
    x64_step_extra_residual L (pLD d a imm).
Proof.
  intros L d a imm Hne.
  unfold x64_step_extra_residual.
  destruct a as [|[|[|[|[|[|[|[|a]]]]]]]];
    try exact I;
    exfalso; apply Hne; reflexivity.
Qed.

Lemma x64_step_extra_residual_of_addr_inv :
  forall tn L stack zk ck s ins,
    CtrlInv tn L stack zk ck s ->
    X64AddrInv L ->
    nth_error fixture_prog_full (lp_pc L) = Some ins ->
    x64_step_extra_residual L ins.
Proof.
  intros tn L stack zk ck s ins Hinv Haddr Hnth.
  pose proof (ci_ready tn L stack zk ck s Hinv)
    as [_ _ _ Hregs].
  assert (HinIns : In ins fixture_prog_full).
  { eapply nth_error_In. exact Hnth. }
  pose proof (fixture_in_ld7_shape ins HinIns) as Hldsh.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | |
                 p |];
    cbn [x64_step_extra_residual]; try exact I.
  destruct (Nat.eqb a 7) eqn:Ea.
  - apply Nat.eqb_eq in Ea. subst a.
    cbn [x64_ld7_imm_shape] in Hldsh.
    apply Nat.leb_le in Hldsh.
    destruct (Nat.eqb imm 0) eqn:Ei; [exact I|].
    apply Nat.eqb_neq in Ei.
    assert (Hlt32 :
        N.to_nat (lget_regN (lp_reg L) 7) < 2 ^ 32).
    { rewrite <- x64_lim32_eq.
      apply N_to_nat_lt_two32_of_N.
      exact (Hregs 7 ltac:(lia)). }
    assert (Hplus :
        N.to_nat (lget_regN (lp_reg L) 7) + 5 < 2 ^ 32).
    { apply nat_mod8_lt_two32_add5;
        [exact Hlt32| exact (proj1 Haddr)]. }
    rewrite x64_lim32_eq.
    lia.
  - apply Nat.eqb_neq in Ea.
    exact (x64_step_extra_residual_ld_not7 L d a imm Ea).
Qed.

(** ** Residual proof by induction over safe runs *)

Lemma lp_runN_halted_fixed :
  forall tn fuel L,
    lp_halted L = true ->
    lp_runN tn fuel L = L.
Proof.
  intros tn fuel L Hh.
  destruct fuel as [|f]; cbn [lp_runN]; [reflexivity|].
  rewrite Hh. reflexivity.
Qed.

Lemma x64_run_extra_residual_halted :
  forall tn fuel L,
    lp_halted L = true ->
    x64_run_extra_residual tn fuel L.
Proof.
  intros tn fuel L Hh.
  destruct fuel as [|f]; cbn [x64_run_extra_residual].
  - exact I.
  - rewrite Hh. exact I.
Qed.

Theorem x64_run_extra_residual_of_invariants :
  forall tn fuel L stack zk ck s,
    CtrlInv tn L stack zk ck s ->
    X64AddrInv L ->
    lp_run_safeN tn fuel L fixture_prog_full ->
    x64_run_extra_residual tn fuel L.
Proof.
  induction fuel as [|f IH];
    intros L stack zk ck s Hinv Haddr Hsafe.
  - cbn [x64_run_extra_residual]. exact I.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_run_extra_residual]. rewrite Eh. exact I.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe. destruct Hsafe as [Hnth [Hside Htail]].
      pose proof (x64_step_extra_residual_of_addr_inv tn L stack
        zk ck s ins Hinv Haddr Hnth) as HstepRes.
      destruct (ctrl_step_sim tn L stack zk ck s ins Hinv Hnth Hside)
        as [HhaltNext | [s' [Hin HinvNext]]].
      * cbn [x64_run_extra_residual]. rewrite Eh, Hdec.
        split; [exact HstepRes|].
        exact (x64_run_extra_residual_halted tn f
          (lp_execN tn L ins) HhaltNext).
      * pose proof (ci_pc tn (lp_execN tn L ins)
          (x64_hwr_lp_next_stack L ins stack)
          (fst (x64_ref_next_known ins (zk, ck)))
          (snd (x64_ref_next_known ins (zk, ck)))
          s' HinvNext) as HpcNext.
        assert (HaddrNext : X64AddrInv (lp_execN tn L ins)).
        { eapply X64AddrInv_step;
            [exact Hinv | exact Haddr | exact Hnth |
             exact Hside | exact Hin | exact HpcNext]. }
        cbn [x64_run_extra_residual]. rewrite Eh, Hdec.
        split; [exact HstepRes|].
        exact (IH (lp_execN tn L ins)
          (x64_hwr_lp_next_stack L ins stack)
          (fst (x64_ref_next_known ins (zk, ck)))
          (snd (x64_ref_next_known ins (zk, ck)))
          s' HinvNext HaddrNext Htail).
Qed.

Theorem x64_run_extra_residual_embedded :
  forall tn rows c Kw m k,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    x64_run_extra_residual tn k
      (x64_embedded_loop_init tn rows c Kw m).
Proof.
  intros tn rows c Kw m k Hready Hsafe.
  pose proof (x64_embedded_loop_init_ctrl_inv tn rows c Kw m Hready)
    as Hinv.
  pose proof (X64AddrInv_init tn rows c Kw m) as Haddr.
  exact (x64_run_extra_residual_of_invariants tn k
    (x64_embedded_loop_init tn rows c Kw m) [7] true true
    (mkCtrlAbs 32 [7] 32 true true false) Hinv Haddr Hsafe).
Qed.

Print Assumptions x64_run_extra_residual_of_invariants.
Print Assumptions x64_run_extra_residual_embedded.
