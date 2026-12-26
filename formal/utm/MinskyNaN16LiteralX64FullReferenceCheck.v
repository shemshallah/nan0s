(** * Combined full reference-ISA checker for embedded runs

    Extends the exact extra-bound/halting checker with the coupled
    hardware side checker and the known-flag shadow checker.  A single
    boolean run of [x64_embedded_full_check] therefore certifies that
    an embedded LP run halts with all extra bounds, all coupled hardware
    side conditions and all synchronous reference-ISA side conditions.
    From this combined certificate and any halting run witness we
    derive the halted synchronized reference-ISA certificate. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86RefIsaData MinskyNaN16LiteralX86RefIsa
  MinskyNaN16LiteralX86RefIsaBridge MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow MinskyNaN16LiteralX86RefIsaBlock
  MinskyNaN16LiteralX86RefIsaControl MinskyNaN16LiteralX86RefIsaHwrLp
  MinskyNaN16LiteralX86RefIsaCapstone
  MinskyNaN16LiteralX86RefIsaInitial
  MinskyNaN16LiteralX86RefIsaEmbedded
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality
  MinskyNaN16LiteralLoopInitN.

Open Scope nat_scope.

Fixpoint x64_embedded_full_check
    (tn : nat) (fuel : nat) (L : LPState)
    (stack : list nat) (zk ck : bool) : bool :=
  match fuel with
  | O => lp_halted L
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | None => false
        | Some ins =>
            andb (x64_step_extra_check_exact L ins)
              (andb (x64_hwr_lp_ins_bool fixture_prog_full L stack ins)
                (andb (x64_ref_lp_shadow_ins_bool fixture_prog_full
                         (lp_pc L) stack zk ck ins)
                  (x64_embedded_full_check tn f (lp_execN tn L ins)
                    (x64_hwr_lp_next_stack L ins stack)
                    (fst (x64_ref_next_known ins (zk, ck)))
                    (snd (x64_ref_next_known ins (zk, ck))))))
        end
  end.

Lemma x64_embedded_full_check_old :
  forall tn fuel L stack zk ck,
    x64_embedded_full_check tn fuel L stack zk ck = true ->
    x64_run_extra_halted_check_exact tn fuel L = true.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L stack zk ck H.
  - cbn [x64_embedded_full_check] in H.
    cbn [x64_run_extra_halted_check_exact]. exact H.
  - cbn [x64_embedded_full_check] in H.
    destruct (lp_halted L) eqn:Eh.
    + cbn [x64_run_extra_halted_check_exact]. rewrite Eh. reflexivity.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate H. }
      apply andb_true_iff in H. destruct H as [Hstep Hrest].
      apply andb_true_iff in Hrest. destruct Hrest as [_ Hrest].
      apply andb_true_iff in Hrest. destruct Hrest as [_ Htail].
      cbn [x64_run_extra_halted_check_exact]. rewrite Eh, Hdec. cbn iota.
      apply andb_true_iff. split; [exact Hstep|].
      apply IH with (stack := x64_hwr_lp_next_stack L ins stack)
        (zk := fst (x64_ref_next_known ins (zk, ck)))
        (ck := snd (x64_ref_next_known ins (zk, ck))).
      exact Htail.
Qed.

Lemma x64_embedded_full_check_prefix :
  forall tn bound k L stack zk ck,
    x64_embedded_full_check tn bound L stack zk ck = true ->
    lp_halted (lp_runN tn k L) = true ->
    x64_hwr_lp_ok_check tn fixture_prog_full k L stack = true /\
    x64_ref_lp_shadow_check tn fixture_prog_full k L stack zk ck = true.
Proof.
  intros tn bound k.
  revert bound.
  induction k as [|k' IH]; intros bound L stack zk ck Hfull Hhalt.
  - cbn [x64_hwr_lp_ok_check x64_ref_lp_shadow_check].
    split; reflexivity.
  - destruct (lp_halted L) eqn:Eh.
    + cbn [x64_hwr_lp_ok_check x64_ref_lp_shadow_check].
      rewrite Eh. split; reflexivity.
    + destruct bound as [|b].
      { cbn [x64_embedded_full_check] in Hfull.
        rewrite Eh in Hfull. discriminate Hfull. }
      cbn [x64_embedded_full_check] in Hfull.
      rewrite Eh in Hfull.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate Hfull. }
      apply andb_true_iff in Hfull. destruct Hfull as [_ Hrest].
      apply andb_true_iff in Hrest. destruct Hrest as [Hhwr Hrest].
      apply andb_true_iff in Hrest. destruct Hrest as [Hshadow Htail].
      assert (HstepEq : lp_stepN tn L = lp_execN tn L ins).
      { unfold lp_stepN. rewrite Hdec. reflexivity. }
      rewrite (lp_run_succN tn k' L Eh), HstepEq in Hhalt.
      destruct (IH b (lp_execN tn L ins)
        (x64_hwr_lp_next_stack L ins stack)
        (fst (x64_ref_next_known ins (zk, ck)))
        (snd (x64_ref_next_known ins (zk, ck))) Htail Hhalt)
        as [IHhwr IHshadow].
      split.
      * cbn [x64_hwr_lp_ok_check]. rewrite Eh, Hdec. cbn iota.
        apply andb_true_iff. split; [exact Hhwr|exact IHhwr].
      * cbn [x64_ref_lp_shadow_check]. rewrite Eh, Hdec.
        cbn zeta iota.
        apply andb_true_iff. split; [exact Hshadow|exact IHshadow].
Qed.

Theorem x64_embedded_full_check_reference_certificate :
  forall tn rows c Kw m bound k X,
    (S m < 2 ^ 32)%nat ->
    x64_embedded_full_check tn bound
      (x64_embedded_loop_init tn rows c Kw m) [] true true = true ->
    lp_runN tn k (x64_embedded_loop_init tn rows c Kw m) = X ->
    lp_run_safeN tn k (x64_embedded_loop_init tn rows c Kw m)
      fixture_prog_full ->
    lp_halted X = true ->
    X64RefRel
      (hwr_hw (x64_hwr_run k fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_hwr_init_of_lp fixture_prog_full tn
          (x64_embedded_loop_init tn rows c Kw m))))
      (x64_ref_hwr_run k fixture_prog_full
        (x64_reloc_program_bytes fixture_prog_full)
        (x64_hwr_init_of_lp fixture_prog_full tn
          (x64_embedded_loop_init tn rows c Kw m))
        (x64_ref_init_of_lp fixture_prog_full tn
          (x64_embedded_loop_init tn rows c Kw m))) /\
    hwr_full (x64_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_driver_run k fixture_prog_full
        (x64_full_state_of_lp tn
          (x64_embedded_loop_init tn rows c Kw m)) /\
    ri_rip (x64_ref_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_ref_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))) =
      x64_block_offset fixture_prog_full (lp_pc X) /\
    ri_halted (x64_ref_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))
      (x64_ref_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))) = true /\
    f_halted (x64_driver_run k fixture_prog_full
      (x64_full_state_of_lp tn
        (x64_embedded_loop_init tn rows c Kw m))) = true /\
    hwr_out (x64_hwr_run k fixture_prog_full
      (x64_reloc_program_bytes fixture_prog_full)
      (x64_hwr_init_of_lp fixture_prog_full tn
        (x64_embedded_loop_init tn rows c Kw m))) = lp_out X.
Proof.
  intros tn rows c Kw m bound k X HSm Hfull Hrun Hsafe HhaltX.
  set (L0 := x64_embedded_loop_init tn rows c Kw m).
  change (x64_embedded_full_check tn bound L0 [] true true = true)
    in Hfull.
  change (lp_runN tn k L0 = X) in Hrun.
  change (lp_run_safeN tn k L0 fixture_prog_full) in Hsafe.
  pose proof (x64_embedded_full_check_old tn bound L0 [] true true
    Hfull) as Hold.
  destruct (x64_run_extra_halted_check_exact_sound tn bound L0 Hold)
    as [HhaltBound HextraBound].
  assert (Hhaltk : lp_halted (lp_runN tn k L0) = true).
  { rewrite Hrun. exact HhaltX. }
  assert (Hextrak : x64_run_extra tn k L0).
  { exact (x64_run_extra_halted_eq tn bound k L0
      HhaltBound HextraBound Hhaltk). }
  destruct (x64_embedded_full_check_prefix tn bound k L0 [] true true
    Hfull Hhaltk) as [Hhwr Hshadow].
  pose proof
    (x64_ref_hwr_run_loop_halted_certificate tn rows c Kw m k X
      HSm Hrun Hsafe HhaltX Hextrak Hhwr Hshadow) as Hres.
  exact Hres.
Qed.

Print Assumptions x64_embedded_full_check_old.
Print Assumptions x64_embedded_full_check_prefix.
Print Assumptions x64_embedded_full_check_reference_certificate.
