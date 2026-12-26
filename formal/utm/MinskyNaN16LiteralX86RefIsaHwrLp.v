(** * From LP shadow checkers to the coupled reference-driver contract

    Combines the existing LP side-condition checker with the new
    known-flag shadow checker and the per-block reference soundness
    theorem.  The induction constructs [x64_ref_hwr_ok] directly along
    the LP-executed run, preserving relation to the hardware driver,
    the 64-byte stack limit and the shadow state. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Driver MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86HwBlock
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl.

Open Scope nat_scope.

(** ** Reference-run limit preservation *)

Lemma x64_ref_limit_step_instr :
  forall i r,
    ri_limit (x64_ref_step_instr i r) = ri_limit r.
Proof.
  intros i r.
  destruct i;
    unfold x64_ref_step_instr, x64_ref_nonctl_step, x64_ref_ctl,
      x64_ref_apply_effect, x64_ref_data_effect,
      ref_eff_mem, ref_eff_rax, ref_eff_rcx, ref_eff_alu,
      ref_eff_flags, ref_eff_ecx_flags_dead, ref_eff_shift,
      ref_eff_base;
    cbn beta iota zeta;
    try destruct (Nat.eqb (ri_rsp r) (ri_limit r));
    reflexivity.
Qed.

Lemma x64_ref_limit_step :
  forall bytes r,
    ri_limit (x64_ref_step bytes r) = ri_limit r.
Proof.
  intros bytes r.
  unfold x64_ref_step.
  destruct (ri_halted r); [reflexivity|].
  destruct (x64_decode (skipn (ri_rip r) bytes)) as [[i rest]|];
    [apply x64_ref_limit_step_instr | reflexivity].
Qed.

Lemma x64_ref_run_limit :
  forall fuel bytes r,
    ri_limit (x64_ref_run fuel bytes r) = ri_limit r.
Proof.
  induction fuel as [|f IH]; intros bytes r.
  - reflexivity.
  - rewrite x64_ref_run_succ.
    destruct (ri_halted r); [reflexivity|].
    rewrite IH, x64_ref_limit_step. reflexivity.
Qed.

Lemma x64_ref_hwr_after_limit :
  forall bytes st ins r,
    ri_limit (x64_ref_hwr_after bytes st ins r) = ri_limit r.
Proof.
  intros bytes st ins r.
  destruct ins; unfold x64_ref_hwr_after;
    cbn iota;
    try (rewrite x64_ref_run_limit; reflexivity).
  (* pCALL *)
  unfold x64_ref_call_fix.
  rewrite x64_ref_run_limit. reflexivity.
Qed.

(** ** Successor unfolding of the reference-driver contract *)

Lemma x64_ref_hwr_ok_succ :
  forall fuel prog bytes st r,
    x64_ref_hwr_ok (S fuel) prog bytes st r =
    if f_halted (hwr_full st) then True
    else
      match nth_error prog (f_pc (hwr_full st)) with
      | None => True
      | Some ins =>
          x64_ref_run_pre (x64_hwr_step_len st ins) bytes r /\
          x64_ref_hwr_ok fuel prog bytes
            (x64_hwr_step prog bytes st)
            (x64_ref_hwr_after bytes st ins r)
      end.
Proof. reflexivity. Qed.

(** ** LP-checker soundness *)

Theorem x64_ref_hwr_ok_of_lp_check :
  forall tn fuel prog bytes st r L stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    LPReadyN tn L ->
    Z64FullRep tn L (hwr_full st) ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    ri_limit r = 64 ->
    hw_stack (hwr_hw st) =
      map (x64_block_offset prog) stack ->
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    x64_hwr_lp_ok_check tn prog fuel L stack = true ->
    x64_ref_lp_shadow_check tn prog fuel L stack zk ck = true ->
    x64_ref_hwr_ok fuel prog bytes st r.
Proof.
  induction fuel as [|f IH]; intros tn prog bytes st r L stack zk ck
    Hbytes Hwf Hready Hrep Hwrel Hrel Hlimit Hstack Hzk Hck
    Hsafe Hextra Hcheck Hshadow.
  - cbn [x64_ref_hwr_ok]. exact I.
  - rewrite x64_ref_hwr_ok_succ.
    destruct (f_halted (hwr_full st)) eqn:Ehf.
    + cbn iota. exact I.
    + destruct (nth_error prog (f_pc (hwr_full st)))
        as [ins|] eqn:Hfetch.
      2: { cbn iota. exact I. }
      cbn iota.
      pose proof Hrep as HrepKeep.
      destruct Hrep as [Hmem Hpc Hhalt Hout].
      assert (EhL : lp_halted L = false).
      { rewrite <- Hhalt. exact Ehf. }
      cbn [lp_run_safeN] in Hsafe.
      rewrite EhL in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins0|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn iota in Hsafe.
      destruct Hsafe as [HnthL [HsideL HsafeTail]].
      assert (HnthF : nth_error prog (f_pc (hwr_full st)) = Some ins0).
      { rewrite Hpc. exact HnthL. }
      rewrite Hfetch in HnthF.
      injection HnthF as HeqIns. subst ins0.
      assert (HfetchL : nth_error prog (f_pc (hwr_full st)) = Some ins).
      { exact Hfetch. }
      cbn [x64_run_extra] in Hextra.
      rewrite EhL in Hextra.
      rewrite Hdec in Hextra.
      cbn iota in Hextra.
      destruct Hextra as [HextraIns HextraTail].
      cbn [x64_hwr_lp_ok_check] in Hcheck.
      rewrite EhL in Hcheck.
      rewrite Hdec in Hcheck.
      cbn iota in Hcheck.
      apply andb_true_iff in Hcheck.
      destruct Hcheck as [HsideBool HcheckTail].
      assert (Hside : x64_hwr_ins_side prog st ins).
      { apply x64_hwr_ins_side_bool_sound.
        apply x64_hwr_lp_ins_bool_sound with
          (tn := tn) (L := L) (stack := stack);
          assumption. }
      cbn [x64_ref_lp_shadow_check] in Hshadow.
      rewrite EhL in Hshadow.
      rewrite Hdec in Hshadow.
      cbn iota in Hshadow.
      apply andb_true_iff in Hshadow.
      destruct Hshadow as [HshadowIns HshadowTail].
      rewrite <- Hpc in HshadowIns.
      destruct (x64_ref_hwr_block_prop prog bytes st r ins stack zk ck
        Hbytes Hwf HfetchL Hwrel Hrel Ehf Hlimit Hstack Hzk Hck
        Hside HshadowIns) as [HblockPre HblockKnown].
      split; [exact HblockPre|].
      assert (HnewRep :
        Z64FullRep tn (lp_execN tn L ins)
          (hwr_full (x64_hwr_step prog bytes st))).
      { rewrite (x64_hwr_step_full prog bytes st ins Ehf HfetchL).
        apply (x64_full_step_all_refines tn L (hwr_full st) ins HrepKeep).
        apply x64_full_side_of_LPInstrSideN; assumption. }
      assert (HnewRel :
        x64_hwr_rel prog (x64_hwr_step prog bytes st)).
      { apply x64_hwr_step_rel with (ins := ins); assumption. }
      assert (HnewRelRef :
        X64RefRel (hwr_hw (x64_hwr_step prog bytes st))
          (x64_ref_hwr_after bytes st ins r)).
      { apply (x64_hwr_step_ref_rel prog bytes st r ins
          Hbytes Hwf Hrel Ehf HfetchL HblockPre). }
      assert (HstackNew :
        hw_stack (hwr_hw (x64_hwr_step prog bytes st)) =
        map (x64_block_offset prog)
          (x64_hwr_lp_next_stack L ins stack)).
      { pose proof (x64_hwr_step_stack prog bytes st ins stack
          Hbytes Hwf Hwrel Ehf HfetchL Hside Hstack) as Hstk.
        rewrite Hstk.
        rewrite (x64_hwr_next_stack_eq_lp tn L (hwr_full st)
          ins stack HrepKeep).
        reflexivity. }
      assert (Hzk' :
        ri_zf_known (x64_ref_hwr_after bytes st ins r) =
        fst (x64_ref_next_known ins (zk, ck))).
      { rewrite Hzk, Hck in HblockKnown.
        exact (f_equal fst HblockKnown). }
      assert (Hck' :
        ri_cf_known (x64_ref_hwr_after bytes st ins r) =
        snd (x64_ref_next_known ins (zk, ck))).
      { rewrite Hzk, Hck in HblockKnown.
        exact (f_equal snd HblockKnown). }
      eapply IH with (tn := tn) (prog := prog) (bytes := bytes)
        (st := x64_hwr_step prog bytes st)
        (r := x64_ref_hwr_after bytes st ins r)
        (L := lp_execN tn L ins)
        (stack := x64_hwr_lp_next_stack L ins stack)
        (zk := fst (x64_ref_next_known ins (zk, ck)))
        (ck := snd (x64_ref_next_known ins (zk, ck))).
      * exact Hbytes.
      * exact Hwf.
      * apply LPReadyN_lp_execN; assumption.
      * exact HnewRep.
      * exact HnewRel.
      * exact HnewRelRef.
      * rewrite x64_ref_hwr_after_limit. exact Hlimit.
      * exact HstackNew.
      * exact Hzk'.
      * exact Hck'.
      * exact HsafeTail.
      * exact HextraTail.
      * exact HcheckTail.
      * exact HshadowTail.
Qed.

Print Assumptions x64_ref_limit_step_instr.
Print Assumptions x64_ref_limit_step.
Print Assumptions x64_ref_run_limit.
Print Assumptions x64_ref_hwr_after_limit.
Print Assumptions x64_ref_hwr_ok_succ.
Print Assumptions x64_ref_hwr_ok_of_lp_check.
