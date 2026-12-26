(** * LP-level shadow checker for reference x86-64 step contracts

    The full byte-level reference contract [x64_ref_run_pre] only needs
    three kinds of dynamic facts at each relocated block:

    - the two known-flag bits at conditional jumps;
    - the return-stack depth at CALL instructions;
    - the shift counts of SHL/SHR instructions.

    This module tracks the two known-flag bits with a tiny shadow state
    and proves that straight-line blocks of non-control instructions
    satisfy [x64_ref_run_pre] from block well-formedness plus the shift
    side conditions.  All proofs are constructive and closed. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86HwBlock
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86RelocLayout
  MinskyNaN16LiteralX86RelocProgram MinskyNaN16LiteralX86RelocStep
  MinskyNaN16LiteralX86RelocRun MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RelocFixture.

Open Scope nat_scope.

(** ** Known-flag shadow transitions *)

Definition x64_ref_known_next
    (i : X64Instr) (p : bool * bool) : bool * bool :=
  match i with
  | xi_add_eax_ecx | xi_sub_eax_ecx | xi_cmp_eax_ecx
  | xi_and_eax_ecx => (true, true)
  | xi_add_ecx_imm _ => (false, false)
  | xi_shl_eax _ | xi_shr_eax _ => (true, false)
  | _ => p
  end.

Definition x64_ref_next_known
    (ins : InstrP) (p : bool * bool) : bool * bool :=
  match ins with
  | pCMP _ _ | pADD _ _ _ | pSUB _ _ _ | pBOOL _ _ _ _ => (true, true)
  | pSHL _ _ _ | pSHR _ _ _ => (true, false)
  | pLD _ _ _ | pST _ _ _ => (false, false)
  | _ => p
  end.

Lemma x64_ref_next_known_fold :
  forall ins p,
    x64_ref_next_known ins p =
    fold_left (fun acc i => x64_ref_known_next i acc) (x64_block ins) p.
Proof.
  intros ins p.
  destruct ins;
    cbn [x64_ref_next_known x64_block x64_jmp_block];
    try destruct p0; cbn [fold_left x64_ref_known_next];
    reflexivity.
Qed.

Definition x64_ref_ready_pair (cc : X64CC) (zk ck : bool) : bool :=
  match cc with
  | cc_o | cc_no => true
  | cc_b => ck
  | cc_e | cc_ne => zk
  | cc_ae | cc_be | cc_a => zk && ck
  end.

Lemma x64_ref_ready_pair_eq_bool :
  forall cc r,
    x64_ref_ready_pair cc (ri_zf_known r) (ri_cf_known r) =
    x64_ref_cc_ready_bool cc r.
Proof. intros cc r. destruct cc; reflexivity. Qed.

Lemma x64_ref_ready_pair_sound :
  forall cc r zk ck,
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    x64_ref_ready_pair cc zk ck = true ->
    x64_ref_cc_ready cc r.
Proof.
  intros cc r zk ck Hzk Hck H.
  apply x64_ref_cc_ready_bool_sound.
  rewrite <- (x64_ref_ready_pair_eq_bool cc r).
  rewrite Hzk, Hck.
  exact H.
Qed.

(** ** Shadow block-side checker *)

Definition x64_ref_lp_shadow_ins_bool
    (prog : list InstrP) (pc : nat) (stack : list nat)
    (zk ck : bool) (ins : InstrP) : bool :=
  match ins with
  | pJMP p _ =>
      match p with
      | pALWAYS | pNEVER => true
      | _ => x64_ref_ready_pair (x64_cc_of_preg p) zk ck
      end
  | pRETP p => x64_ref_ready_pair (x64_cc_not_of_preg p) zk ck
  | pCALL _ =>
      Nat.ltb (List.length stack) 8 &&
      x64_nat_lt_two32 (x64_block_offset prog (S pc))
  | pSHL _ _ imm | pSHR _ _ imm => Nat.ltb 0 (imm mod 32)
  | _ => true
  end.

Fixpoint x64_ref_lp_shadow_check
    (tn : nat) (prog : list InstrP) (fuel : nat) (L : LPState)
    (stack : list nat) (zk ck : bool) : bool :=
  match fuel with
  | O => true
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | None => false
        | Some ins =>
            x64_ref_lp_shadow_ins_bool prog (lp_pc L) stack zk ck ins &&
            let p := x64_ref_next_known ins (zk, ck) in
            x64_ref_lp_shadow_check tn prog f
              (lp_execN tn L ins)
              (x64_hwr_lp_next_stack L ins stack)
              (fst p) (snd p)
        end
  end.

(** ** Straight-line reference blocks *)

Definition x64_ref_shift_ok (i : X64Instr) : Prop :=
  match i with
  | xi_shl_eax imm | xi_shr_eax imm => N.to_nat imm mod 32 <> 0
  | _ => True
  end.

Lemma x64_ref_step_instr_no_ctl_shape :
  forall i r,
    x64_no_ctl_instr i ->
    ri_rip (x64_ref_step_instr i r) =
      ri_rip r + List.length (x64_encode i) /\
    ri_halted (x64_ref_step_instr i r) = ri_halted r /\
    ri_limit (x64_ref_step_instr i r) = ri_limit r.
Proof.
  intros i r Hnc.
  destruct i; cbn [x64_no_ctl_instr] in Hnc; try contradiction;
    unfold x64_ref_step_instr, x64_ref_nonctl_step, x64_ref_ctl,
      x64_ref_apply_effect, x64_ref_data_effect,
      ref_eff_mem, ref_eff_rax, ref_eff_rcx, ref_eff_alu,
      ref_eff_flags, ref_eff_ecx_flags_dead, ref_eff_shift,
      ref_eff_base;
    cbn beta iota zeta;
    repeat split; reflexivity.
Qed.

Lemma x64_ref_step_instr_no_ctl_known :
  forall i r,
    x64_no_ctl_instr i ->
    (ri_zf_known (x64_ref_step_instr i r),
     ri_cf_known (x64_ref_step_instr i r)) =
    x64_ref_known_next i (ri_zf_known r, ri_cf_known r).
Proof.
  intros i r Hnc.
  destruct i; cbn [x64_no_ctl_instr] in Hnc; try contradiction;
    unfold x64_ref_step_instr, x64_ref_nonctl_step, x64_ref_ctl,
      x64_ref_apply_effect, x64_ref_data_effect, x64_ref_known_next,
      ref_eff_mem, ref_eff_rax, ref_eff_rcx, ref_eff_alu,
      ref_eff_flags, ref_eff_ecx_flags_dead, ref_eff_shift,
      ref_eff_base;
    cbn beta iota zeta;
    reflexivity.
Qed.

Lemma x64_ref_step_pre_of_data :
  forall i r,
    x64_no_ctl_instr i ->
    x64_wf i ->
    x64_ref_shift_ok i ->
    x64_ref_step_pre i r.
Proof.
  intros i r Hnc Hwf Hsh.
  destruct i; cbn [x64_no_ctl_instr] in Hnc; try contradiction.
  all: cbn [x64_ref_step_pre].
  all: try solve [split; [exact Hwf | exact I]].
  all: split; [exact Hwf | exact Hsh].
Qed.

Lemma x64_ref_run_pre_one_decode :
  forall bytes prefix rest i r,
    bytes = prefix ++ (x64_encode i ++ rest) ->
    ri_rip r = List.length prefix ->
    ri_halted r = false ->
    x64_ref_step_pre i r ->
    x64_ref_run_pre 1 bytes r.
Proof.
  intros bytes prefix rest i r Hbytes Hrip Hhalt Hpre.
  subst bytes.
  cbn [x64_ref_run_pre].
  rewrite Hhalt. cbn iota.
  split.
  - unfold x64_ref_decode_pre.
    rewrite Hrip, skipn_prefix_bytes.
    rewrite (x64_decode_encode i rest (proj1 Hpre)).
    exact Hpre.
  - cbn [x64_ref_run_pre]. exact I.
Qed.

Lemma x64_ref_run_pre_succ :
  forall fuel bytes r,
    x64_ref_run_pre (S fuel) bytes r =
    if ri_halted r then True
    else x64_ref_decode_pre bytes r /\
         x64_ref_run_pre fuel bytes (x64_ref_step bytes r).
Proof.
  intros fuel bytes r.
  cbn [x64_ref_run_pre].
  destruct (ri_halted r); reflexivity.
Qed.

Lemma x64_ref_run_straight_encode :
  forall is prefix rest r,
    ri_rip r = List.length prefix ->
    ri_halted r = false ->
    Forall x64_no_ctl_instr is ->
    Forall x64_wf is ->
    Forall x64_ref_shift_ok is ->
    x64_ref_run_pre (List.length is)
      (prefix ++ (x64_encode_program is ++ rest)) r /\
    ri_rip (x64_ref_run (List.length is)
      (prefix ++ (x64_encode_program is ++ rest)) r) =
      List.length prefix + List.length (x64_encode_program is) /\
    ri_halted (x64_ref_run (List.length is)
      (prefix ++ (x64_encode_program is ++ rest)) r) = false /\
    (ri_zf_known (x64_ref_run (List.length is)
       (prefix ++ (x64_encode_program is ++ rest)) r),
     ri_cf_known (x64_ref_run (List.length is)
       (prefix ++ (x64_encode_program is ++ rest)) r)) =
    fold_left (fun acc i => x64_ref_known_next i acc) is
      (ri_zf_known r, ri_cf_known r).
Proof.
  induction is as [|i is IH]; intros prefix rest r
    Hrip Hhalt Hnc Hwf Hsh.
  - cbn [List.length x64_encode_program map concat x64_ref_run_pre
        x64_ref_run fold_left].
    repeat split; try exact I; try exact Hhalt; try reflexivity.
    rewrite Hrip. rewrite Nat.add_0_r. reflexivity.
  - inversion Hnc as [|? ? Hnci Hncis]; subst.
    inversion Hwf as [|? ? Hwfi Hwfis]; subst.
    inversion Hsh as [|? ? Hshi Hshis]; subst.
    assert (Hpre : x64_ref_step_pre i r).
    { apply x64_ref_step_pre_of_data; assumption. }
    assert (Hprog :
      x64_encode_program (i :: is) =
      x64_encode i ++ x64_encode_program is).
    { change (x64_encode_program ([i] ++ is) =
        x64_encode i ++ x64_encode_program is).
      rewrite x64_encode_program_app, x64_encode_single.
      reflexivity. }
    assert (Hdecode :
      x64_decode (skipn (ri_rip r)
        (prefix ++ (x64_encode_program (i :: is) ++ rest))) =
      Some (i, x64_encode_program is ++ rest)).
    { rewrite Hrip, skipn_prefix_bytes.
      rewrite Hprog.
      rewrite <- app_assoc.
      apply x64_decode_encode. exact Hwfi. }
    assert (Hstep : x64_ref_step
      (prefix ++ (x64_encode_program (i :: is) ++ rest)) r =
      x64_ref_step_instr i r).
    { unfold x64_ref_step. rewrite Hhalt. cbn iota. rewrite Hdecode.
      reflexivity. }
    assert (Hshape := x64_ref_step_instr_no_ctl_shape i r Hnci).
    assert (Hknown := x64_ref_step_instr_no_ctl_known i r Hnci).
    destruct Hshape as [HripS [HhaltS HlimitS]].
    assert (HbytesTail :
      prefix ++ (x64_encode_program (i :: is) ++ rest) =
      (prefix ++ x64_encode i) ++
        (x64_encode_program is ++ rest)).
    { rewrite Hprog.
      rewrite <- app_assoc.
      rewrite app_assoc. reflexivity. }
    assert (Hrip1 :
      ri_rip (x64_ref_step_instr i r) =
      List.length (prefix ++ x64_encode i)).
    { rewrite HripS, Hrip, List.length_app. reflexivity. }
    assert (Hhalt1 : ri_halted (x64_ref_step_instr i r) = false).
    { rewrite HhaltS. exact Hhalt. }
    destruct (IH (prefix ++ x64_encode i) rest
      (x64_ref_step_instr i r) Hrip1 Hhalt1 Hncis Hwfis Hshis)
      as [IHpre [IHrip [IHhalt IHknown]]].
    assert (HrunS :
      x64_ref_run (S (List.length is))
        (prefix ++ (x64_encode_program (i :: is) ++ rest)) r =
      x64_ref_run (List.length is)
        ((prefix ++ x64_encode i) ++
          (x64_encode_program is ++ rest))
        (x64_ref_step_instr i r)).
    { cbn [x64_ref_run]. rewrite Hhalt. cbn iota.
      rewrite (Hstep). rewrite (HbytesTail). reflexivity. }
    cbn [List.length].
    split.
    + change (x64_ref_run_pre (S (List.length is))
        (prefix ++ (x64_encode_program (i :: is) ++ rest)) r).
      rewrite x64_ref_run_pre_succ, Hhalt. cbn iota. split.
      * unfold x64_ref_decode_pre. rewrite Hdecode. exact Hpre.
      * rewrite Hstep, HbytesTail. exact IHpre.
    + split.
      * rewrite HrunS, IHrip.
        assert (Henclen :
          List.length (x64_encode_program (i :: is)) =
          List.length (x64_encode i) +
          List.length (x64_encode_program is)).
        { rewrite Hprog, List.length_app. reflexivity. }
        rewrite Henclen, List.length_app.
        rewrite <- Nat.add_assoc. reflexivity.
      * split.
        -- rewrite HrunS, IHhalt. reflexivity.
        -- rewrite HrunS, IHknown, Hknown.
           cbn [fold_left]. reflexivity.
Qed.

Print Assumptions x64_ref_next_known_fold.
Print Assumptions x64_ref_ready_pair_eq_bool.
Print Assumptions x64_ref_ready_pair_sound.
Print Assumptions x64_ref_step_instr_no_ctl_shape.
Print Assumptions x64_ref_step_instr_no_ctl_known.
Print Assumptions x64_ref_step_pre_of_data.
Print Assumptions x64_ref_run_pre_one_decode.
Print Assumptions x64_ref_run_pre_succ.
Print Assumptions x64_ref_run_straight_encode.
