(** * Memory-word and register invariants, and address-free x86 sides

    The literal safety predicate [lp_run_safeN] supplies instruction
    side conditions, but the x86 memory refinement wanted two extra
    facts: that memory words fit in 64 bits, and that every [LD] address
    lies inside the image.  This module removes the [LD] address bound
    entirely: reading an out-of-range word yields zero in both the flat
    x86 byte memory and [mem_getN], so [x86_repN_LD_any] needs only the
    64-bit word invariant.  It also proves that this invariant, together
    with 16-entry 32-bit registers and [MemP_wfN], is preserved by the
    literal executor along any safe run.

    Consequently a safe literal run from an invariant-satisfying state
    refines directly to the x86 block run, without any extra per-step
    address hypothesis.  The remaining step for a concrete initial state
    is to discharge [LPReadyN]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86SafeBridge MinskyNaN16LiteralWordBounds
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Output.

Open Scope nat_scope.

(** ** Invariants *)

Definition MemP_words_lt64N (tn : nat) (m : MemP) : Prop :=
  forall a, (mem_getN tn m a < 2 ^ 64)%N.

Definition LPRegsBoundedN (L : LPState) : Prop :=
  forall i, i < 16 -> (lget_regN (lp_reg L) i < 2 ^ 32)%N.

Record LPReadyN (tn : nat) (L : LPState) : Prop := {
  lpr_wf : MemP_wfN tn (lp_mem L);
  lpr_words : MemP_words_lt64N tn (lp_mem L);
  lpr_len : List.length (lp_reg L) = 16;
  lpr_regs : LPRegsBoundedN L
}.

(** ** 64-bit memory words are preserved by literal stores *)

Lemma MemP_words_lt64N_mem_setN :
  forall tn m a v,
    MemP_wfN tn m ->
    MemP_words_lt64N tn m ->
    a < image_len_of tn ->
    (v < 2 ^ 64)%N ->
    MemP_words_lt64N tn (mem_setN tn m a v).
Proof.
  intros tn m a v Hwf Hwords Ha Hv x.
  unfold MemP_words_lt64N in *.
  destruct (Nat.eq_dec x a) as [-> | Hne].
  - rewrite mem_getN_mem_setN_eq; [exact Hv | exact Hwf | exact Ha].
  - rewrite (mem_getN_mem_setN_neq_all tn m a v x Hwf Ha Hne).
    exact (Hwords x).
Qed.

Lemma MemP_wfN_lp_execN :
  forall tn L ins,
    MemP_wfN tn (lp_mem L) ->
    MemP_wfN tn (lp_mem (lp_execN tn L ins)).
Proof.
  intros tn L ins Hwf.
  destruct ins; cbn [lp_execN lp_mem]; try exact Hwf.
  apply MemP_wfN_mem_setN. exact Hwf.
Qed.

Lemma MemP_words_lt64N_lp_execN :
  forall tn L ins,
    LPInstrSideN tn L ins ->
    MemP_wfN tn (lp_mem L) ->
    MemP_words_lt64N tn (lp_mem L) ->
    MemP_words_lt64N tn (lp_mem (lp_execN tn L ins)).
Proof.
  intros tn L ins Hside Hwf Hwords.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [lp_execN lp_mem]; try exact Hwords.
  unfold LPInstrSideN in Hside.
  destruct Hside as [Hd [Ha Haddr]].
  apply (MemP_words_lt64N_mem_setN tn (lp_mem L)
    (lget_reg (lp_reg L) a + imm)
    (nan_mkwordN (lget_regN (lp_reg L) d) 10) Hwf Hwords Haddr).
  apply nan_mkwordN_lt_two64.
Qed.

(** ** 32-bit register bounds *)

Lemma lset_word_regs_bounded :
  forall regs d v,
    List.length regs = 16 ->
    d < 16 ->
    (v < 2 ^ 32)%N ->
    (forall i, i < 16 -> (lget_regN regs i < 2 ^ 32)%N) ->
    forall i, i < 16 ->
      (lget_regN (lset_word regs d v) i < 2 ^ 32)%N.
Proof.
  intros regs d v Hlen Hd Hv Hbound i Hi.
  destruct (Nat.eq_dec i d) as [-> | Hne].
  - rewrite lget_regN_lset_word_eq; [exact Hv | rewrite Hlen; exact Hi].
  - rewrite (lget_regN_lset_word_neq regs d v i Hne).
    apply Hbound. exact Hi.
Qed.

Lemma LPRegsBoundedN_lp_execN :
  forall tn L ins,
    LPInstrSideN tn L ins ->
    List.length (lp_reg L) = 16 ->
    LPRegsBoundedN L ->
    LPRegsBoundedN (lp_execN tn L ins).
Proof.
  intros tn L ins Hside Hlen Hregs.
  unfold LPRegsBoundedN in *.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |].
  - (* CMP *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* JMP *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* SHL *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd [Hd15 [Ha [Himm Hov]]]].
    apply (lset_word_regs_bounded (lp_reg L) d
      (shl32N (lget_regN (lp_reg L) a) (imm mod 32))
      Hlen Hd (shl32N_lt_two32 _ _) Hregs).
  - (* SHR *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd [Hd15 [Ha Himm]]].
    apply (lset_word_regs_bounded (lp_reg L) d
      (shr32N (lget_regN (lp_reg L) a) (imm mod 32))
      Hlen Hd (shr32N_lt_two32 _ _) Hregs).
  - (* ADD *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd [Hd15 [Ha [Hb Hsum]]]].
    apply (lset_word_regs_bounded (lp_reg L) d
      (mod32N (N.add (lget_regN (lp_reg L) a)
                       (lget_regN (lp_reg L) b)))
      Hlen Hd (mod32N_lt_two32 _) Hregs).
  - (* SUB *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd [Hd15 [Ha [Hb Hle]]]].
    apply (lset_word_regs_bounded (lp_reg L) d
      (sub32N (lget_regN (lp_reg L) a)
              (lget_regN (lp_reg L) b))
      Hlen Hd (sub32N_lt_two32 _ _) Hregs).
  - (* LD *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd Ha].
    apply (lset_word_regs_bounded (lp_reg L) d
      (word_payload
         (mem_getN tn (lp_mem L)
            (lget_reg (lp_reg L) a + imm)))
      Hlen Hd (word_payload_lt32N _) Hregs).
  - (* ST *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* MOVI *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Hd [Hd15 Himm]].
    eapply (lset_word_regs_bounded (lp_reg L) d (N.of_nat imm)
      Hlen Hd).
    { apply N_of_nat_lt_two32. exact Himm. }
    exact Hregs.
  - (* BOOL *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    destruct Hside as [Htbl [Hd [Hd15 [Ha [Hb Hvb]]]]].
    assert (Hres : (bool_resN tbl (lget_regN (lp_reg L) a)
                               (lget_regN (lp_reg L) b) < 2 ^ 32)%N).
    { rewrite Htbl, bool_resN_8.
      eapply N.le_lt_trans.
      - apply N.land_le_r.
      - apply Hregs. exact Hb. }
    eapply (lset_word_regs_bounded (lp_reg L) d
      (bool_resN tbl (lget_regN (lp_reg L) a)
                     (lget_regN (lp_reg L) b))
      Hlen Hd Hres Hregs).
  - (* PUTC *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* CALL *) cbn [lp_execN lp_reg].
    unfold LPInstrSideN in Hside.
    assert (Hpc32 : (N.of_nat (S (lp_pc L)) < 2 ^ 32)%N).
    { apply N_of_nat_lt_two32. pose proof lt_100_two32. lia. }
    eapply (lset_word_regs_bounded (lp_reg L) 15
      (N.of_nat (S (lp_pc L))) Hlen ltac:(lia) Hpc32 Hregs).
  - (* RET *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* RETP *) cbn [lp_execN lp_reg]. exact Hregs.
  - (* HALT *) cbn [lp_execN lp_reg]. exact Hregs.
Qed.

Lemma LPReadyN_lp_execN :
  forall tn L ins,
    LPInstrSideN tn L ins ->
    LPReadyN tn L ->
    LPReadyN tn (lp_execN tn L ins).
Proof.
  intros tn L ins Hside Hready.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  constructor.
  - apply MemP_wfN_lp_execN. exact Hwf.
  - apply MemP_words_lt64N_lp_execN; assumption.
  - rewrite lp_execN_reg_length. exact Hlen.
  - apply LPRegsBoundedN_lp_execN; assumption.
Qed.

Lemma LPReadyN_lp_run_safeN :
  forall tn fuel L prog,
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    LPReadyN tn (lp_runN tn fuel L).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L prog Hready Hsafe.
  - cbn [lp_runN]. exact Hready.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN]. rewrite Eh. exact Hready.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe.
      destruct Hsafe as [Hnth [Hside Htail]].
      cbn [lp_runN]. rewrite Eh.
      change (LPReadyN tn (lp_runN tn f (lp_stepN tn L))).
      assert (Hstep : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      rewrite Hstep.
      apply IH with (prog := prog).
      * apply LPReadyN_lp_execN; assumption.
      * exact Htail.
Qed.

(** ** A weak x86 side condition with no address hypothesis for loads *)

Definition x86_step_side_weak
    (tn : nat) (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pLD d a _ => d < 16 /\ a < 16
  | pST d a imm =>
      d < 16 /\ a < 16 /\
      (N.to_nat (lget_regN (lp_reg L) a) + imm < image_len_of tn) /\
      (nan_mkwordN (lget_regN (lp_reg L) d) 10 < 2 ^ 64)%N
  | _ => x86_step_side tn L ins
  end.

Fixpoint x86_run_side_weak (tn : nat) (fuel : nat) (L : LPState) : Prop :=
  match fuel with
  | 0 => True
  | S f =>
      if lp_halted L then True
      else
        exists ins,
          decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) = Some ins /\
          x86_step_side_weak tn L ins /\
          x86_run_side_weak tn f (lp_execN tn L ins)
  end.

Lemma x86_step_side_weak_of_LPInstrSideN :
  forall tn L ins,
    LPInstrSideN tn L ins ->
    x86_step_side_weak tn L ins.
Proof.
  intros tn L ins Hside.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x86_step_side_weak];
    try (apply x86_step_side_of_LPInstrSideN;
         [exact Hside | exact I]).
  - (* LD *) unfold LPInstrSideN in Hside. cbn in Hside. exact Hside.
  - (* ST *) unfold LPInstrSideN in Hside. cbn in Hside.
    destruct Hside as [Hd [Ha Haddr]].
    repeat split.
    + exact Hd.
    + exact Ha.
    + exact Haddr.
    + apply nan_mkwordN_lt_two64.
Qed.

(** ** Reading any address in flat memory agrees with [mem_getN] *)

Lemma skipn_flat_bytes_ge :
  forall ws a,
    List.length ws <= a ->
    skipn (8 * a) (flat_bytes ws) = [].
Proof.
  intros ws. induction ws as [|w rest IH]; intros a Ha.
  - destruct a as [|a]; reflexivity.
  - destruct a as [|a]; [simpl in Ha; lia|].
    replace (8 * S a) with (8 + 8 * a) by lia.
    change (skipn (8 + 8 * a)
      (pack_word_le w ++ flat_bytes rest) = []).
    rewrite (skipn_app_ge (pack_word_le w) (flat_bytes rest)
      (8 + 8 * a)) by (rewrite pack_word_le_length; lia).
    replace (8 + 8 * a - List.length (pack_word_le w)) with (8 * a)
      by (rewrite pack_word_le_length; lia).
    apply IH. simpl in Ha. lia.
Qed.

Lemma read64_le_flat_mem_getN_all :
  forall tn m a,
    MemP_wfN tn m ->
    read64_le (flat_bytes (flat_wordsN m)) (8 * a) =
    N.land (mem_getN tn m a) (N.ones 64).
Proof.
  intros tn m a Hwf.
  destruct (Nat.lt_ge_cases a (image_len_of tn)) as [Ha | Hge].
  - apply read64_le_flat_mem_getN. exact Hwf. exact Ha.
  - rewrite (mem_getN_high tn m a Hwf Hge).
    unfold read64_le.
    rewrite skipn_flat_bytes_ge.
    + cbn. reflexivity.
    + rewrite (flat_wordsN_length tn m Hwf). exact Hge.
Qed.

(** ** Address-free x86 load refinement *)

Theorem x86_repN_LD_any :
  forall tn L st d a imm,
    x86_repN tn L st ->
    d < 16 ->
    a < 16 ->
    MemP_words_lt64N tn (lp_mem L) ->
    x86_repN tn (lp_execN tn L (pLD d a imm))
      (x86_exec_core (pLD d a imm) st).
Proof.
  intros tn L st d a imm Hrep Hd Ha Hwords.
  pose proof Hrep as HrepKeep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  set (addr := N.to_nat (lget_regN (lp_reg L) a) + imm).
  assert (Hra : x86_reg64 st a = lget_regN (lp_reg L) a).
  { unfold x86_reg64. rewrite (Hreg a Ha).
    apply word64_of_lt32. apply (Hbound a Ha). }
  assert (Hread : read64_le (x_mem st) (8 * addr) =
      mem_getN tn (lp_mem L) addr).
  { rewrite Hmem.
    rewrite (read64_le_flat_mem_getN_all tn (lp_mem L) addr Hwf).
    apply word64_of_lt64. exact (Hwords addr). }
  replace (x86_exec_core (pLD d a imm) st)
    with (x86_set_reg st d
      (word_payload (mem_getN tn (lp_mem L) addr)))
    by (unfold x86_exec_core, x86_ld32, x86_set_reg; cbn zeta;
        replace (N.to_nat (x86_reg64 st a) + imm) with addr
          by (unfold addr; rewrite Hra; reflexivity);
        rewrite Hread; reflexivity).
  change (x86_repN tn
    {| lp_pc := S (lp_pc L);
       lp_reg := lset_word (lp_reg L) d
         (word_payload (mem_getN tn (lp_mem L) addr));
       lp_mem := lp_mem L;
       lp_k := lp_k L;
       lp_halted := lp_halted L;
       lp_out := lp_out L |}
    (x86_set_reg st d (word_payload (mem_getN tn (lp_mem L) addr)))).
  apply x86_repN_set_reg_step.
  - exact HrepKeep.
  - exact Hd.
  - apply word_payload_lt32N.
Qed.

Theorem x86_exec_core_refines_weak :
  forall tn L st ins,
    x86_repN tn L st ->
    MemP_words_lt64N tn (lp_mem L) ->
    x86_step_side_weak tn L ins ->
    x86_repN tn (lp_execN tn L ins) (x86_exec_core ins st).
Proof.
  intros tn L st ins Hrep Hwords Hside.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x86_step_side_weak] in Hside;
    try (apply x86_exec_core_refines; assumption).
  - (* LD *) destruct Hside as [Hd Ha].
    apply x86_repN_LD_any; assumption.
  - (* ST *) destruct Hside as (Hd & Ha & Haddr & Hnan).
    eapply x86_repN_ST; eauto.
Qed.

Lemma MemP_words_lt64N_preserved_by_raw_exec :
  forall tn L ins,
    x86_step_side_weak tn L ins ->
    MemP_wfN tn (lp_mem L) ->
    MemP_words_lt64N tn (lp_mem L) ->
    MemP_words_lt64N tn (lp_mem (lp_execN tn L ins)).
Proof.
  intros tn L ins Hside Hwf Hwords.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [lp_execN lp_mem]; try exact Hwords.
  unfold x86_step_side_weak in Hside. cbn in Hside.
  destruct Hside as (Hd & Ha & Haddr & Hnan).
  apply (MemP_words_lt64N_mem_setN tn (lp_mem L)
    (lget_reg (lp_reg L) a + imm)
    (nan_mkwordN (lget_regN (lp_reg L) d) 10) Hwf Hwords Haddr Hnan).
Qed.

(** The weak side relation is enough at every step because [LD] no longer
    needs an address bound, and [ST] carries its image bound explicitly. *)

Theorem x86_run_block_refines_weak :
  forall tn fuel L st,
    x86_repN tn L st ->
    MemP_words_lt64N tn (lp_mem L) ->
    x86_run_side_weak tn fuel L ->
    x86_repN tn (lp_runN tn fuel L) (x86_run_block fuel st).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L st Hrep Hwords Hside.
  - cbn [lp_runN x86_run_block]. exact Hrep.
  - pose proof Hrep as HrepKeep.
    destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
    destruct (lp_halted L) eqn:Eh.
    + assert (Exh : x_halted st = true) by exact Hhalt.
      cbn [lp_runN]. rewrite Eh.
      cbn [x86_run_block]. rewrite Exh.
      exact HrepKeep.
    + cbn [x86_run_side_weak] in Hside.
      rewrite Eh in Hside.
      destruct Hside as [ins [Hdec [HsideIns HsideRest]]].
      assert (Exh : x_halted st = false) by exact Hhalt.
      cbn [lp_runN]. rewrite Eh.
      cbn [x86_run_block]. rewrite Exh.
      assert (HstepL : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      assert (HstepX : x86_step_block st = x86_exec_core ins st).
      { unfold x86_step_block.
        assert (Hread : read64_le (x_mem st) (8 * x_pc st) =
            mem_getN tn (lp_mem L) (lp_pc L)).
        { rewrite Hmem, Hpc.
          rewrite (read64_le_flat_mem_getN_all tn (lp_mem L)
            (lp_pc L) Hwf).
          apply word64_of_lt64.
          apply Hwords. }
        rewrite Hread, Hdec. reflexivity. }
      rewrite HstepL, HstepX.
      apply IH.
      * apply x86_exec_core_refines_weak; assumption.
      * apply MemP_words_lt64N_preserved_by_raw_exec with (L := L) (ins := ins);
          assumption.
      * exact HsideRest.
Qed.

(** ** Output-trace refinement under the weak side condition *)

Theorem x86_run_trace_refines_weak :
  forall tn fuel L st,
    x86_repN tn L st ->
    MemP_words_lt64N tn (lp_mem L) ->
    x86_run_side_weak tn fuel L ->
    lp_out_chars (lp_out (lp_runN tn fuel L)) =
    app (lp_out_chars (lp_out L)) (x86_run_trace fuel st).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L st Hrep Hwords Hside.
  - cbn. rewrite app_nil_r. reflexivity.
  - pose proof Hrep as HrepKeep.
    destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_runN x86_run_trace]. rewrite Eh, Hhalt.
      cbn. rewrite app_nil_r. reflexivity.
    + cbn [x86_run_side_weak] in Hside.
      rewrite Eh in Hside.
      destruct Hside as [ins [Hdec [HsideIns HsideRest]]].
      cbn [lp_runN]. rewrite Eh.
      assert (Hread : read64_le (x_mem st) (8 * x_pc st) =
          mem_getN tn (lp_mem L) (lp_pc L)).
      { rewrite Hmem, Hpc.
        rewrite (read64_le_flat_mem_getN_all tn (lp_mem L)
          (lp_pc L) Hwf).
        apply word64_of_lt64.
        apply Hwords. }
      assert (HstepL : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      rewrite HstepL.
      assert (HrepNew : x86_repN tn (lp_execN tn L ins)
          (x86_exec_core ins st)).
      { apply x86_exec_core_refines_weak; assumption. }
      assert (Hguard : forall d, ins = pPUTC d -> d < 16).
      { intros d Hins. subst ins.
        apply decode_word_p_pPUTC_d_lt16 in Hdec. exact Hdec. }
      rewrite (IH (lp_execN tn L ins) (x86_exec_core ins st) HrepNew
        (MemP_words_lt64N_preserved_by_raw_exec tn L ins HsideIns
          Hwf Hwords)
        HsideRest).
      rewrite (lp_out_execN_chars tn L ins st HrepKeep Hguard).
      cbn [x86_run_trace].
      rewrite Hhalt.
      rewrite Hread, Hdec.
      rewrite app_assoc. reflexivity.
Qed.

Theorem x86_run_trace_refines_of_ready_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    lp_out_chars (lp_out (lp_runN tn fuel L)) =
    app (lp_out_chars (lp_out L)) (x86_run_trace fuel st).
Proof.
  intros tn fuel L st prog Hrep Hready Hsafe.
  apply x86_run_trace_refines_weak.
  - exact Hrep.
  - exact (lpr_words tn L Hready).
  - apply lp_run_safeN_to_x86_run_side_weak with (prog := prog);
      assumption.
Qed.

Lemma lp_run_safeN_to_x86_run_side_weak :
  forall tn fuel L prog,
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x86_run_side_weak tn fuel L.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L prog Hready Hsafe.
  - cbn [x86_run_side_weak]. exact I.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x86_run_side_weak]. rewrite Eh. exact I.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe.
      destruct Hsafe as [Hnth [Hside Htail]].
      cbn [x86_run_side_weak]. rewrite Eh.
      exists ins. split; [exact Hdec|].
      split.
      * apply x86_step_side_weak_of_LPInstrSideN. exact Hside.
      * apply IH with (prog := prog).
        -- apply LPReadyN_lp_execN; assumption.
        -- exact Htail.
Qed.

Theorem x86_run_block_refines_of_ready_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x86_repN tn (lp_runN tn fuel L) (x86_run_block fuel st) /\
    LPReadyN tn (lp_runN tn fuel L).
Proof.
  intros tn fuel L st prog Hrep Hready Hsafe.
  pose proof Hready as HreadyKeep.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  split.
  - apply x86_run_block_refines_weak.
    + exact Hrep.
    + exact Hwords.
    + apply lp_run_safeN_to_x86_run_side_weak with (prog := prog);
        assumption.
  - apply LPReadyN_lp_run_safeN with (prog := prog); assumption.
Qed.

Theorem x86_run_block_halted_of_ready_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x_halted (x86_run_block fuel st) = lp_halted (lp_runN tn fuel L).
Proof.
  intros tn fuel L st prog Hrep Hready Hsafe.
  destruct (x86_run_block_refines_of_ready_safeN tn fuel L st prog
    Hrep Hready Hsafe) as [Hrep' _].
  destruct Hrep' as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  exact Hhalt.
Qed.

Theorem x86_run_block_halted_iff_of_ready_safeN :
  forall tn fuel L st prog,
    x86_repN tn L st ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    (x_halted (x86_run_block fuel st) = true <->
     lp_halted (lp_runN tn fuel L) = true).
Proof.
  intros tn fuel L st prog Hrep Hready Hsafe.
  rewrite (x86_run_block_halted_of_ready_safeN tn fuel L st prog
    Hrep Hready Hsafe).
  split; intro H; exact H.
Qed.

Theorem x86_run_block_refines_of_lp_ready_safeN :
  forall tn fuel L prog,
    List.length (lp_reg L) = 16 ->
    LPRegsBoundedN L ->
    lp_k L < 4 ->
    MemP_wfN tn (lp_mem L) ->
    MemP_words_lt64N tn (lp_mem L) ->
    lp_run_safeN tn fuel L prog ->
    x86_repN tn (lp_runN tn fuel L)
      (x86_run_block fuel (x86_state_of_lp L)) /\
    LPReadyN tn (lp_runN tn fuel L).
Proof.
  intros tn fuel L prog Hlen Hregs Hk Hwf Hwords Hsafe.
  assert (Hready : LPReadyN tn L).
  { constructor; assumption. }
  assert (Hrep : x86_repN tn L (x86_state_of_lp L)).
  { apply x86_repN_state_of_lp; assumption. }
  exact (x86_run_block_refines_of_ready_safeN tn fuel L
    (x86_state_of_lp L) prog Hrep Hready Hsafe).
Qed.

Print Assumptions x86_run_block_refines_weak.
Print Assumptions x86_run_trace_refines_weak.
Print Assumptions x86_run_trace_refines_of_ready_safeN.
Print Assumptions lp_run_safeN_to_x86_run_side_weak.
Print Assumptions x86_run_block_refines_of_ready_safeN.
Print Assumptions x86_run_block_halted_of_ready_safeN.
Print Assumptions x86_run_block_refines_of_lp_ready_safeN.
Print Assumptions MemP_words_lt64N_mem_setN.
Print Assumptions MemP_words_lt64N_lp_execN.
Print Assumptions LPRegsBoundedN_lp_execN.
Print Assumptions LPReadyN_lp_run_safeN.
Print Assumptions x86_step_side_weak_of_LPInstrSideN.
Print Assumptions read64_le_flat_mem_getN_all.
Print Assumptions x86_repN_LD_any.
Print Assumptions x86_exec_core_refines_weak.
