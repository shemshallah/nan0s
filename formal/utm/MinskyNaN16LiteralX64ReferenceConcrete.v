(** * Concrete reference-augmented x86-64 universality certificate

    Instantiates the reference-augmented universality package for the
    concrete one-row boundary source [p1].  In addition to
    [p1_x64_binary_halt], this module produces an explicit
    [p1_x64_reference_halted_run : X64ReferenceHaltedRunN 1 [p1_row]
    p1_start] with the full combined checker bit and the synchronized
    independent reference/hardware halted certificate.

    A small run-safety boolean checker for the tape-size-parameterized
    machine is proved sound here and evaluated by computation on the
    concrete p1 loop run. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralStepBridge
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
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
  MinskyNaN16LiteralX86RefIsaFullCheckFixture
  MinskyNaN16LiteralX86Concrete MinskyNaN16LiteralX86Fetch
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX64FullRun
  MinskyNaN16LiteralX64RunProjection MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Universality MinskyNaN16LiteralX64FullReferenceCheck
  MinskyNaN16LiteralX64ReferenceUniversality
  MinskyNaN16LiteralX86RelocFixture
  MinskyNaN16LiteralUnifiedP1
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

(** ** Tape-size-parameterized instruction side-condition checker *)

Definition lp_instr_side_boolN
    (tn : nat) (L : LPState) (ins : InstrP) : bool :=
  match ins with
  | pCMP a b => (a <? 16) && (b <? 16)
  | pJMP p target => negb (lp_k L =? 3)
  | pSHL d a imm =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (imm <? 32) &&
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) * 2 ^ imm) (2 ^ 32)
  | pSHR d a imm =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (imm <? 32)
  | pADD d a b =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (b <? 16) &&
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) +
               N.to_nat (lget_regN (lp_reg L) b)) (2 ^ 32)
  | pSUB d a b =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (b <? 16) &&
      Nat.leb (N.to_nat (lget_regN (lp_reg L) b))
              (N.to_nat (lget_regN (lp_reg L) a))
  | pLD d a imm => (d <? 16) && (a <? 16)
  | pST d a imm =>
      (d <? 16) && (a <? 16) &&
      Nat.ltb (lget_reg (lp_reg L) a + imm) (image_len_of tn)
  | pMOVI d imm =>
      (d <? 16) && negb (d =? 15) && Nat.ltb imm (2 ^ 32)
  | pBOOL tbl d a b =>
      (tbl =? 8) && (d <? 16) && negb (d =? 15) && (a <? 16) &&
      (b <? 16) && N.eqb (lget_regN (lp_reg L) b) 255%N
  | pPUTC d => true
  | pCALL target => Nat.ltb (lp_pc L) 99
  | pRET => true
  | pRETP p => negb (lp_k L =? 3)
  | pHALT => true
  end.

Ltac solve_lp_sideN H :=
  repeat rewrite andb_true_iff in H;
  repeat match goal with H0 : _ /\ _ |- _ => destruct H0 end;
  repeat match goal with
  | H0 : Nat.ltb ?a ?b = true |- _ => apply Nat.ltb_lt in H0
  | H0 : Nat.leb ?a ?b = true |- _ => apply Nat.leb_le in H0
  | H0 : Nat.eqb ?a ?b = true |- _ => apply Nat.eqb_eq in H0
  | H0 : negb (Nat.eqb ?a ?b) = true |- _ =>
      apply negb_true_iff in H0; apply Nat.eqb_neq in H0
  | H0 : N.eqb ?a ?b = true |- _ => apply N.eqb_eq in H0
  end;
  repeat split; try assumption; try exact I.

Lemma lp_instr_side_boolN_sound :
  forall tn L ins,
    lp_instr_side_boolN tn L ins = true ->
    LPInstrSideN tn L ins.
Proof.
  intros tn L ins H.
  destruct ins;
    cbn [lp_instr_side_boolN LPInstrSideN] in H |- *;
    try solve [solve_lp_sideN H].
Qed.

Fixpoint lp_run_safe_checkN
    (tn : nat) (fuel : nat) (L : LPState) (prog : list InstrP) : bool :=
  match fuel with
  | 0 => true
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            match nth_error prog (lp_pc L) with
            | Some ins' =>
                instr_eqb ins' ins &&
                lp_instr_side_boolN tn L ins &&
                lp_run_safe_checkN tn f (lp_execN tn L ins) prog
            | None => false
            end
        | None => false
        end
  end.

Lemma lp_run_safeN_of_checkN :
  forall tn fuel L prog,
    lp_run_safe_checkN tn fuel L prog = true ->
    lp_run_safeN tn fuel L prog.
Proof.
  induction fuel as [|f IH]; intros L prog H.
  - cbn. exact I.
  - cbn [lp_run_safe_checkN] in H.
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_run_safeN]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate H. }
      destruct (nth_error prog (lp_pc L)) as [ins'|] eqn:Hnth.
      2: { discriminate H. }
      cbn iota in H.
      apply andb_true_iff in H. destruct H as [Hhead Hrec].
      apply andb_true_iff in Hhead. destruct Hhead as [Heq Hside].
      apply instr_eqb_eq in Heq. subst ins'.
      apply lp_instr_side_boolN_sound in Hside.
      cbn [lp_run_safeN]. rewrite Eh, Hdec. cbn.
      split; [exact Hnth|split; [exact Hside|apply IH; exact Hrec]].
Qed.

(** ** Prefix and halted-extension lemmas for safe runs *)

Lemma lp_run_safeN_prefix :
  forall tn a b L prog,
    a <= b ->
    lp_run_safeN tn b L prog ->
    lp_run_safeN tn a L prog.
Proof.
  intros tn a.
  induction a as [|a IH]; intros b L prog Hle Hb.
  - cbn. exact I.
  - destruct b as [|b']; [lia|].
    cbn [lp_run_safeN] in Hb.
    destruct (lp_halted L) eqn:Eh.
    + cbn [lp_run_safeN]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hb. contradiction. }
      cbn in Hb. destruct Hb as [Hn [Hs Htail]].
      cbn [lp_run_safeN]. rewrite Eh, Hdec. cbn.
      split; [exact Hn|split; [exact Hs|]].
      apply IH with (b := b') (L := lp_execN tn L ins); [lia|exact Htail].
Qed.

Lemma lp_run_safeN_extend_halted :
  forall tn a d L prog,
    lp_run_safeN tn a L prog ->
    lp_halted (lp_runN tn a L) = true ->
    lp_run_safeN tn (a + d) L prog.
Proof.
  intros tn a d L prog Hsafe Hhalt.
  assert (Htail : lp_run_safeN tn d (lp_runN tn a L) prog).
  { destruct d as [|d'].
    - cbn. exact I.
    - cbn [lp_run_safeN]. rewrite Hhalt. exact I. }
  eapply lp_run_safe_appendN; [exact Hsafe|exact Htail].
Qed.

(** ** Concrete p1 run checkers *)

Lemma p1_safe_check_bound :
  lp_run_safe_checkN p1_x64_tn p1_x64_bound
    p1_x64_loop0 fixture_prog_full = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1_hwr_lp_ok_check_bound :
  x64_hwr_lp_ok_check p1_x64_tn fixture_prog_full p1_x64_bound
    p1_x64_loop0 [] = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1_ref_lp_shadow_check_bound :
  x64_ref_lp_shadow_check p1_x64_tn fixture_prog_full p1_x64_bound
    p1_x64_loop0 [] true true = true.
Proof. vm_compute. reflexivity. Qed.

Lemma p1_safeN_bound :
  lp_run_safeN p1_x64_tn p1_x64_bound
    p1_x64_loop0 fixture_prog_full.
Proof.
  apply lp_run_safeN_of_checkN. exact p1_safe_check_bound.
Qed.

(** ** Concrete reference-augmented halt theorem *)

Theorem p1_x64_reference_halted_run :
  X64ReferenceHaltedRunN 1 [p1_row] p1_start.
Proof.
  split; [exact p1_x64_binary_halt|].
  assert (Hhalt0 : lic_halted p1_start = false).
  { unfold p1_start, p1_shift_start. reflexivity. }
  destruct (embed_x86_binary_halt_pc_of_wanderN
    p1_x64_tn [p1_row] p1_start p1_native_m p1_native_m
    p1_x64_tn_bound p1_native_m_lt Hhalt0 p1_native_halted
    p1_x64_no_halt_before p1_native_m_pos (Nat.le_refl p1_native_m)
    p1_x64_sum p1_x64_tn_ge264)
    as [k0 [X0 (Hrun0 & Hsafe0 & Hhalt0X & _)]].
  assert (HL0 : lp_loop_initN p1_x64_tn
      (embed_config (lic_native_init [p1_row] p1_start p1_native_m) 0)
      p1_native_m (S p1_native_m) p1_native_m = p1_x64_loop0).
  { unfold p1_x64_loop0, x64_embedded_loop_init. reflexivity. }
  rewrite HL0 in Hrun0, Hsafe0.
  assert (Hsafe_bound :
      lp_run_safeN p1_x64_tn p1_x64_bound p1_x64_loop0 fixture_prog_full).
  { destruct (le_lt_dec p1_x64_bound k0) as [Hle | Hgt].
    - eapply lp_run_safeN_prefix; [exact Hle|exact Hsafe0].
    - assert (Hk0le : k0 <= p1_x64_bound) by lia.
      assert (Hbound_eq :
        p1_x64_bound = k0 + (p1_x64_bound - k0)) by lia.
      rewrite Hbound_eq.
      eapply lp_run_safeN_extend_halted; [exact Hsafe0|].
      rewrite Hrun0. exact Hhalt0X. }
  destruct (x64_run_extra_halted_check_sound p1_x64_tn p1_x64_bound
    p1_x64_loop0 p1_x64_check) as [HhaltBound HextraBound].
  assert (HchkExact :
      x64_run_extra_halted_check_exact p1_x64_tn p1_x64_bound
        p1_x64_loop0 = true).
  { apply x64_run_extra_halted_check_exact_complete;
      [exact HhaltBound|exact HextraBound]. }
  assert (Hfull :
      x64_embedded_full_check p1_x64_tn p1_x64_bound p1_x64_loop0
        [] true true = true).
  { apply (x64_embedded_full_check_of_components p1_x64_tn p1_x64_bound
      p1_x64_loop0 [] true true);
      [exact p1_hwr_lp_ok_check_bound
      | exact p1_ref_lp_shadow_check_bound
      | exact HchkExact]. }
  assert (HSm : S p1_native_m < 2 ^ 32).
  { pose proof p1_x64_tn_bound as Htn.
    pose proof p1_native_m_pos as Hpos.
    unfold p1_x64_tn, tape_lo in *. lia. }
  assert (Hcert :
      X64RefHaltedCertificate p1_x64_tn [p1_row] p1_start
        p1_native_m p1_native_m p1_x64_bound
        (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0)).
  { unfold X64RefHaltedCertificate.
    apply (x64_ref_hwr_run_loop_halted_certificate
      p1_x64_tn [p1_row] p1_start p1_native_m p1_native_m
      p1_x64_bound (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0)
      HSm eq_refl Hsafe_bound HhaltBound HextraBound
      p1_hwr_lp_ok_check_bound p1_ref_lp_shadow_check_bound). }
  exists p1_x64_tn, p1_native_m, p1_native_m, p1_x64_bound,
    (lp_runN p1_x64_tn p1_x64_bound p1_x64_loop0).
  split; [exact p1_native_m_pos|].
  split; [apply Nat.le_refl|].
  split; [exact p1_native_m_lt|].
  split; [exact p1_x64_sum|].
  split; [exact p1_x64_tn_ge264|].
  split; [exact p1_x64_tn_bound|].
  split; [reflexivity|].
  split; [exact Hsafe_bound|].
  split; [exact HhaltBound|].
  split; [exact Hfull|exact Hcert].
Qed.

Print Assumptions lp_instr_side_boolN_sound.
Print Assumptions lp_run_safeN_of_checkN.
Print Assumptions lp_run_safeN_prefix.
Print Assumptions lp_run_safeN_extend_halted.
Print Assumptions p1_safe_check_bound.
Print Assumptions p1_hwr_lp_ok_check_bound.
Print Assumptions p1_ref_lp_shadow_check_bound.
Print Assumptions p1_safeN_bound.
Print Assumptions p1_x64_reference_halted_run.
