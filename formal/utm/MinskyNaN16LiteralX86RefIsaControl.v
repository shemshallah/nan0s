(** * Control-block reference contracts and combined block property

    Proves the per-block [x64_ref_run_pre] contract and known-flag shadow
    update for every relocated guest instruction, including conditional
    jumps, calls, returns, predicated returns and HALT. *)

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
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86RelocRun
  MinskyNaN16LiteralX86RelocFixture MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RefIsaHwr
  MinskyNaN16LiteralX86RefIsaShadow
  MinskyNaN16LiteralX86RefIsaBlock.

Open Scope nat_scope.

Lemma two32_lt_two64 : (2 ^ 32 < 2 ^ 64)%N.
Proof. vm_compute. reflexivity. Qed.

Lemma x64_encode_call_length :
  forall rel, List.length (x64_encode (xi_call rel)) = 5.
Proof.
  intro rel.
  unfold x64_encode.
  cbn [List.length app].
  rewrite le32_length.
  reflexivity.
Qed.

Definition x64_ctl_instr (i : X64Instr) : Prop :=
  match i with
  | xi_jmp _ | xi_jcc _ _ | xi_call _ | xi_ret | xi_halt => True
  | _ => False
  end.

Lemma x64_ref_step_instr_ctl_known :
  forall i r,
    x64_ctl_instr i ->
    (ri_zf_known (x64_ref_step_instr i r),
     ri_cf_known (x64_ref_step_instr i r)) =
    (ri_zf_known r, ri_cf_known r).
Proof.
  intros i r Hctl.
  destruct i; cbn [x64_ctl_instr] in Hctl; try contradiction;
    unfold x64_ref_step_instr, x64_ref_ctl;
    cbn beta iota zeta;
    try destruct (Nat.eqb (ri_rsp r) (ri_limit r));
    reflexivity.
Qed.

Lemma x64_ref_run_succ :
  forall fuel bytes r,
    x64_ref_run (S fuel) bytes r =
    if ri_halted r then r
    else x64_ref_run fuel bytes (x64_ref_step bytes r).
Proof. reflexivity. Qed.

Lemma x64_ref_run_one_eq_step :
  forall bytes r,
    ri_halted r = false ->
    x64_ref_run 1 bytes r = x64_ref_step bytes r.
Proof.
  intros bytes r Hhalt.
  cbn [x64_ref_run]. rewrite Hhalt. reflexivity.
Qed.

Lemma x64_ref_step_decode_eq :
  forall bytes r i rest,
    ri_halted r = false ->
    x64_decode (skipn (ri_rip r) bytes) = Some (i, rest) ->
    x64_ref_step bytes r = x64_ref_step_instr i r.
Proof.
  intros bytes r i rest Hhalt Hdec.
  unfold x64_ref_step. rewrite Hhalt. cbn iota. rewrite Hdec.
  reflexivity.
Qed.

Lemma x64_ref_run_one_ctl_known :
  forall bytes r i rest,
    ri_halted r = false ->
    x64_decode (skipn (ri_rip r) bytes) = Some (i, rest) ->
    x64_ctl_instr i ->
    (ri_zf_known (x64_ref_run 1 bytes r),
     ri_cf_known (x64_ref_run 1 bytes r)) =
    (ri_zf_known r, ri_cf_known r).
Proof.
  intros bytes r i rest Hhalt Hdec Hctl.
  rewrite (x64_ref_run_one_eq_step bytes r Hhalt).
  rewrite (x64_ref_step_decode_eq bytes r i rest Hhalt Hdec).
  apply x64_ref_step_instr_ctl_known. exact Hctl.
Qed.

Lemma x64_ref_call_fix_known :
  forall pc r,
    (ri_zf_known (x64_ref_call_fix pc r),
     ri_cf_known (x64_ref_call_fix pc r)) =
    (ri_zf_known r, ri_cf_known r).
Proof. intros pc r. reflexivity. Qed.

Lemma x64_ref_step_instr_jcc_not_taken_shape :
  forall cc rel r,
    x64_ref_cc_holds cc (ri_zf r) (ri_cf r) = false ->
    ri_rip (x64_ref_step_instr (xi_jcc cc rel) r) =
      ri_rip r + List.length (x64_encode (xi_jcc cc rel)) /\
    ri_halted (x64_ref_step_instr (xi_jcc cc rel) r) = ri_halted r /\
    ri_limit (x64_ref_step_instr (xi_jcc cc rel) r) = ri_limit r.
Proof.
  intros cc rel r Hcond.
  unfold x64_ref_step_instr, x64_ref_ctl.
  cbn beta iota zeta.
  rewrite Hcond.
  cbn beta iota zeta.
  repeat split; reflexivity.
Qed.

Lemma x64_ref_run_jcc_ret_props :
  forall bytes prefix rest cc rel r,
    bytes = prefix ++
      (x64_encode (xi_jcc cc rel) ++
       (x64_encode xi_ret ++ rest)) ->
    ri_rip r = List.length prefix ->
    ri_halted r = false ->
    x64_ref_step_pre (xi_jcc cc rel) r ->
    x64_ref_cc_holds cc (ri_zf r) (ri_cf r) = false ->
    x64_ref_run_pre 2 bytes r /\
    (ri_zf_known (x64_ref_run 2 bytes r),
     ri_cf_known (x64_ref_run 2 bytes r)) =
    (ri_zf_known r, ri_cf_known r).
Proof.
  intros bytes prefix rest cc rel r Hbytes Hrip Hhalt Hpre Hcond.
  subst bytes.
  assert (Hwf : x64_wf (xi_jcc cc rel)) by exact (proj1 Hpre).
  assert (Hshape := x64_ref_step_instr_jcc_not_taken_shape cc rel r Hcond).
  destruct Hshape as [Hrip1 [Hhalt1 Hlimit1]].
  assert (Hhalt1F :
    ri_halted (x64_ref_step_instr (xi_jcc cc rel) r) = false).
  { rewrite Hhalt1. exact Hhalt. }
  assert (Hdec : x64_decode (skipn (ri_rip r)
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)))) =
      Some (xi_jcc cc rel, x64_encode xi_ret ++ rest)).
  { rewrite Hrip, skipn_prefix_bytes. apply x64_decode_encode. exact Hwf. }
  assert (Hstep : x64_ref_step
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest))) r =
      x64_ref_step_instr (xi_jcc cc rel) r).
  { unfold x64_ref_step. rewrite Hhalt. cbn iota. rewrite Hdec.
    reflexivity. }
  assert (Htail : x64_ref_run_pre 1
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)))
      (x64_ref_step_instr (xi_jcc cc rel) r)).
  { apply x64_ref_run_pre_one_decode with
      (prefix := prefix ++ x64_encode (xi_jcc cc rel))
      (rest := rest) (i := xi_ret).
    - rewrite app_assoc. reflexivity.
    - rewrite Hrip1, Hrip, List.length_app. reflexivity.
    - rewrite Hhalt1. exact Hhalt.
    - cbn [x64_ref_step_pre x64_wf]. split; exact I. }
  assert (HrunPre : x64_ref_run_pre 2
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest))) r).
  { rewrite x64_ref_run_pre_succ. rewrite Hhalt. cbn iota. split.
    - unfold x64_ref_decode_pre. rewrite Hdec. exact Hpre.
    - rewrite Hstep. exact Htail. }
  split; [exact HrunPre|].
  assert (HdecRet : x64_decode (skipn
      (ri_rip (x64_ref_step_instr (xi_jcc cc rel) r))
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)))) =
      Some (xi_ret, rest)).
  { assert (HripEq :
      ri_rip (x64_ref_step_instr (xi_jcc cc rel) r) =
      List.length (prefix ++ x64_encode (xi_jcc cc rel))).
    { rewrite Hrip1, Hrip, List.length_app. reflexivity. }
    rewrite HripEq.
    assert (Hassoc :
      prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)) =
      (prefix ++ x64_encode (xi_jcc cc rel)) ++
        (x64_encode xi_ret ++ rest)).
    { rewrite app_assoc. reflexivity. }
    rewrite Hassoc.
    rewrite skipn_prefix_bytes.
    apply x64_decode_encode. cbn [x64_wf]. exact I. }
  assert (Hrun2 :
    x64_ref_run 2
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest))) r =
    x64_ref_step_instr xi_ret
      (x64_ref_step_instr (xi_jcc cc rel) r)).
  { rewrite x64_ref_run_succ, Hhalt. cbn iota.
    rewrite Hstep.
    rewrite (x64_ref_run_one_eq_step
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)))
      (x64_ref_step_instr (xi_jcc cc rel) r) Hhalt1F).
    rewrite (x64_ref_step_decode_eq
      (prefix ++ (x64_encode (xi_jcc cc rel) ++
        (x64_encode xi_ret ++ rest)))
      (x64_ref_step_instr (xi_jcc cc rel) r) xi_ret rest
      Hhalt1F HdecRet).
    reflexivity. }
  rewrite Hrun2.
  rewrite (x64_ref_step_instr_ctl_known xi_ret
    (x64_ref_step_instr (xi_jcc cc rel) r) I).
  rewrite (x64_ref_step_instr_ctl_known (xi_jcc cc rel) r I).
  reflexivity.
Qed.

Lemma x64_ref_single_noncall_block_prop :
  forall prog bytes st r ins i (stack : list nat) (zk ck : bool),
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_hwr_step_len st ins = 1 ->
    x64_reloc_block prog (f_pc (hwr_full st)) ins = [i] ->
    x64_ref_step_pre i r ->
    x64_ctl_instr i ->
    x64_ref_next_known ins (ri_zf_known r, ri_cf_known r) =
      (ri_zf_known r, ri_cf_known r) ->
    (match ins with pCALL _ => False | _ => True end) ->
    x64_ref_run_pre (x64_hwr_step_len st ins) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st ins r),
     ri_cf_known (x64_ref_hwr_after bytes st ins r)) =
    x64_ref_next_known ins (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r ins i stack zk ck
    Hbytes Hnth Hwrel Hrel Hhalt HstepLen Hreloc Hpre Hctl
    HnextKnown Hnotcall.
  destruct (x64_ref_block_context prog bytes st r ins
    Hbytes Hnth Hwrel Hrel Hhalt)
    as [prefix [suffix [HbytesEq [Hrip HhaltR]]]].
  assert (HbytesIns :
    bytes = prefix ++ (x64_encode i ++ suffix)).
  { rewrite HbytesEq, Hreloc.
    rewrite x64_encode_single. reflexivity. }
  assert (Hwf : x64_wf i) by exact (proj1 Hpre).
  assert (Hdec : x64_decode (skipn (ri_rip r) bytes) =
      Some (i, suffix)).
  { rewrite HbytesIns, Hrip, skipn_prefix_bytes.
    apply x64_decode_encode. exact Hwf. }
  split.
  - rewrite HstepLen.
    apply x64_ref_run_pre_one_decode with
      (prefix := prefix) (rest := suffix) (i := i);
      assumption.
  - assert (Hafter :
      x64_ref_hwr_after bytes st ins r = x64_ref_run 1 bytes r).
    { unfold x64_ref_hwr_after. rewrite HstepLen.
      destruct ins; cbn in Hnotcall; try contradiction; reflexivity. }
    rewrite Hafter.
    rewrite (x64_ref_run_one_ctl_known bytes r i suffix HhaltR Hdec Hctl).
    symmetry. exact HnextKnown.
Qed.

Lemma x64_ref_pjmp_block_prop :
  forall prog bytes st r p target stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some (pJMP p target) ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_hwr_ins_side prog st (pJMP p target) ->
    x64_ref_lp_shadow_ins_bool prog (f_pc (hwr_full st))
      stack zk ck (pJMP p target) = true ->
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    x64_ref_run_pre (x64_hwr_step_len st (pJMP p target)) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st (pJMP p target) r),
     ri_cf_known (x64_ref_hwr_after bytes st (pJMP p target) r)) =
    x64_ref_next_known (pJMP p target)
      (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r p target stack zk ck
    Hbytes Hnth Hwrel Hrel Hhalt Hside Hshadow Hzk Hck.
  cbn [x64_hwr_ins_side] in Hside.
  destruct Hside as [HboundT HboundN].
  destruct p.
  - (* pEQ *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pEQ) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pEQ)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pEQ target)
      (xi_jcc (x64_cc_of_preg pEQ)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pNE *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pNE) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pNE)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pNE target)
      (xi_jcc (x64_cc_of_preg pNE)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pLT *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pLT) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pLT)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pLT target)
      (xi_jcc (x64_cc_of_preg pLT)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pGE *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pGE) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pGE)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pGE target)
      (xi_jcc (x64_cc_of_preg pGE)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pGT *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pGT) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pGT)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pGT target)
      (xi_jcc (x64_cc_of_preg pGT)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pLE *)
    assert (Hready : x64_ref_cc_ready (x64_cc_of_preg pLE) r).
    { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
        try assumption.
      cbn [x64_cc_of_preg x64_ref_ready_pair
           x64_ref_lp_shadow_ins_bool] in Hshadow.
      exact Hshadow. }
    assert (Hpre : x64_ref_step_pre
      (xi_jcc (x64_cc_of_preg pLE)
        (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact Hready. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pLE target)
      (xi_jcc (x64_cc_of_preg pLE)
        (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pALWAYS *)
    assert (Hpre : x64_ref_step_pre
      (xi_jmp (N.of_nat (x64_block_offset prog target))) r).
    { split.
      - cbn [x64_wf]. exact HboundT.
      - exact I. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pALWAYS target)
      (xi_jmp (N.of_nat (x64_block_offset prog target)))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
  - (* pNEVER *)
    assert (Hpre : x64_ref_step_pre
      (xi_jmp (N.of_nat
        (x64_block_offset prog (S (f_pc (hwr_full st)))))) r).
    { split.
      - cbn [x64_wf]. exact HboundN.
      - exact I. }
    exact (x64_ref_single_noncall_block_prop prog bytes st r
      (pJMP pNEVER target)
      (xi_jmp (N.of_nat
        (x64_block_offset prog (S (f_pc (hwr_full st))))))
      stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
      eq_refl eq_refl Hpre I eq_refl I).
Qed.

Lemma x64_ref_pret_block_prop :
  forall prog bytes st r (stack : list nat) (zk ck : bool),
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some pRET ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_ref_run_pre (x64_hwr_step_len st pRET) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st pRET r),
     ri_cf_known (x64_ref_hwr_after bytes st pRET r)) =
    x64_ref_next_known pRET (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r stack zk ck Hbytes Hnth Hwrel Hrel Hhalt.
  assert (Hpre : x64_ref_step_pre xi_ret r).
  { cbn [x64_ref_step_pre x64_wf]. split; exact I. }
  exact (x64_ref_single_noncall_block_prop prog bytes st r pRET xi_ret
    stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
    eq_refl eq_refl Hpre I eq_refl I).
Qed.

Lemma x64_ref_phalt_block_prop :
  forall prog bytes st r (stack : list nat) (zk ck : bool),
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some pHALT ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_ref_run_pre (x64_hwr_step_len st pHALT) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st pHALT r),
     ri_cf_known (x64_ref_hwr_after bytes st pHALT r)) =
    x64_ref_next_known pHALT (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r stack zk ck Hbytes Hnth Hwrel Hrel Hhalt.
  assert (Hpre : x64_ref_step_pre xi_halt r).
  { cbn [x64_ref_step_pre x64_wf]. split; exact I. }
  exact (x64_ref_single_noncall_block_prop prog bytes st r pHALT xi_halt
    stack zk ck Hbytes Hnth Hwrel Hrel Hhalt
    eq_refl eq_refl Hpre I eq_refl I).
Qed.

Lemma x64_ref_pcall_block_prop :
  forall prog bytes st r target stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some (pCALL target) ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    ri_limit r = 64 ->
    hw_stack (hwr_hw st) =
      map (x64_block_offset prog) stack ->
    x64_hwr_ins_side prog st (pCALL target) ->
    x64_ref_lp_shadow_ins_bool prog (f_pc (hwr_full st))
      stack zk ck (pCALL target) = true ->
    x64_ref_run_pre (x64_hwr_step_len st (pCALL target)) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st (pCALL target) r),
     ri_cf_known (x64_ref_hwr_after bytes st (pCALL target) r)) =
    x64_ref_next_known (pCALL target)
      (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r target stack zk ck
    Hbytes Hnth Hwrel Hrel Hhalt Hlimit Hstack Hside Hshadow.
  destruct (x64_ref_block_context prog bytes st r (pCALL target)
    Hbytes Hnth Hwrel Hrel Hhalt)
    as [prefix [suffix [HbytesEq [Hrip HhaltR]]]].
  destruct Hwrel as [Hwip [Hwexec [Hwhalt Hwout]]].
  cbn [x64_hwr_ins_side] in Hside.
  cbn [x64_ref_lp_shadow_ins_bool] in Hshadow.
  apply andb_true_iff in Hshadow. destruct Hshadow as [HstackB HnextB].
  cbn [x64_nat_lt_two32] in HnextB.
  apply Nat.ltb_lt in HstackB.
  apply N.ltb_lt in HnextB.
  set (rel := N.of_nat (x64_block_offset prog target)).
  assert (HwfCall : x64_wf (xi_call rel)).
  { cbn [x64_wf]. exact Hside. }
  assert (HipOff : ri_rip r = x64_block_offset prog
      (f_pc (hwr_full st))).
  { rewrite (@rr_ip (hwr_hw st) r Hrel), Hwip. reflexivity. }
  assert (Hrsp : 8 <= ri_rsp r).
  { pose proof (@rr_stack (hwr_hw st) r Hrel) as Hsr.
    destruct Hsr as [Hbounds _ _].
    rewrite Hstack, map_length, Hlimit in Hbounds.
    lia. }
  assert (HcallLen : List.length (x64_encode (xi_call rel)) = 5).
  { apply x64_encode_call_length. }
  assert (HblockLen :
    List.length (x64_block_bytes (pCALL target)) =
    List.length (x64_encode (xi_call rel))).
  { cbn [x64_block_bytes x64_block].
    rewrite x64_encode_single.
    rewrite !x64_encode_call_length. reflexivity. }
  assert (HretNat :
    ri_rip r + List.length (x64_encode (xi_call rel)) =
    x64_block_offset prog (S (f_pc (hwr_full st)))).
  { rewrite HipOff,
      (x64_block_offset_succ prog (f_pc (hwr_full st))
        (pCALL target) Hnth).
    rewrite <- HblockLen. reflexivity. }
  assert (Hret : (N.of_nat (ri_rip r +
      List.length (x64_encode (xi_call rel))) < 2 ^ 64)%N).
  { rewrite HretNat.
    eapply N.lt_trans.
    - exact HnextB.
    - exact two32_lt_two64. }
  assert (Hpre : x64_ref_step_pre (xi_call rel) r).
  { split; [exact HwfCall|].
    split; [exact Hrsp|exact Hret]. }
  assert (HbytesIns :
    bytes = prefix ++ (x64_encode (xi_call rel) ++ suffix)).
  { rewrite HbytesEq. cbn [x64_reloc_block].
    rewrite x64_encode_single. reflexivity. }
  assert (Hdec : x64_decode (skipn (ri_rip r) bytes) =
      Some (xi_call rel, suffix)).
  { rewrite HbytesIns, Hrip, skipn_prefix_bytes.
    apply x64_decode_encode. exact HwfCall. }
  split.
  - change (x64_ref_run_pre 1 bytes r).
    apply x64_ref_run_pre_one_decode with
      (prefix := prefix) (rest := suffix) (i := xi_call rel);
      assumption.
  - assert (Hafter :
      x64_ref_hwr_after bytes st (pCALL target) r =
      x64_ref_call_fix (f_pc (hwr_full st))
        (x64_ref_run 1 bytes r)).
    { unfold x64_ref_hwr_after. cbn [x64_hwr_step_len].
      reflexivity. }
    rewrite Hafter, x64_ref_call_fix_known.
    rewrite (x64_ref_run_one_ctl_known bytes r (xi_call rel) suffix
      HhaltR Hdec I).
    cbn [x64_ref_next_known]. reflexivity.
Qed.

Lemma x64_ref_pretp_block_prop :
  forall prog bytes st r p stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some (pRETP p) ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_hwr_ins_side prog st (pRETP p) ->
    x64_ref_lp_shadow_ins_bool prog (f_pc (hwr_full st))
      stack zk ck (pRETP p) = true ->
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    x64_ref_run_pre (x64_hwr_step_len st (pRETP p)) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st (pRETP p) r),
     ri_cf_known (x64_ref_hwr_after bytes st (pRETP p) r)) =
    x64_ref_next_known (pRETP p)
      (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r p stack zk ck
    Hbytes Hnth Hwrel Hrel Hhalt Hside Hshadow Hzk Hck.
  destruct (x64_ref_block_context prog bytes st r (pRETP p)
    Hbytes Hnth Hwrel Hrel Hhalt)
    as [prefix [suffix [HbytesEq [Hrip HhaltR]]]].
  destruct Hwrel as [Hwip [Hwexec [Hwhalt Hwout]]].
  cbn [x64_hwr_ins_side] in Hside.
  destruct Hside as [HboundN [HflagH HstackCond]].
  cbn [x64_ref_lp_shadow_ins_bool] in Hshadow.
  assert (Hready : x64_ref_cc_ready (x64_cc_not_of_preg p) r).
  { apply x64_ref_ready_pair_sound with (zk := zk) (ck := ck);
      try assumption. exact Hshadow. }
  assert (HwfJcc : x64_wf (xi_jcc (x64_cc_not_of_preg p)
      (N.of_nat (x64_block_offset prog
        (S (f_pc (hwr_full st))))))).
  { cbn [x64_wf]. exact HboundN. }
  assert (HpreJcc : x64_ref_step_pre
      (xi_jcc (x64_cc_not_of_preg p)
        (N.of_nat (x64_block_offset prog
          (S (f_pc (hwr_full st)))))) r).
  { split; assumption. }
  assert (HbytesIns : bytes = prefix ++
      (x64_encode (xi_jcc (x64_cc_not_of_preg p)
        (N.of_nat (x64_block_offset prog
          (S (f_pc (hwr_full st)))))) ++
       (x64_encode xi_ret ++ suffix))).
  { rewrite HbytesEq. cbn [x64_reloc_block].
    rewrite x64_encode_pair.
    rewrite <- app_assoc. reflexivity. }
  assert (HstepLen :
    x64_hwr_step_len st (pRETP p) =
    if x86_pred_holds p (z_zf (f_exec (hwr_full st)))
         (z_cf (f_exec (hwr_full st)))
    then 2 else 1) by reflexivity.
  rewrite HstepLen.
  destruct (x86_pred_holds p (z_zf (f_exec (hwr_full st)))
    (z_cf (f_exec (hwr_full st)))) eqn:Hpred.
  - (* predicate holds: branch not taken by the complemented jump *)
    cbn iota.
    assert (HflagHw : negb (andb (z_zf (hw_exec (hwr_hw st)))
        (z_cf (hw_exec (hwr_hw st)))) = true).
    { rewrite Hwexec. exact HflagH. }
    assert (HpredHw : x86_pred_holds p
        (z_zf (hw_exec (hwr_hw st)))
        (z_cf (hw_exec (hwr_hw st))) = true).
    { rewrite Hwexec. exact Hpred. }
    assert (HcondFalse :
      x64_ref_cc_holds (x64_cc_not_of_preg p)
        (ri_zf r) (ri_cf r) = false).
    { rewrite (x64_ref_cc_holds_agree
        (x64_cc_not_of_preg p) r (hwr_hw st) Hrel Hready).
      rewrite (x64_cc_not_holds_of_preg p _ _ HflagHw), HpredHw.
      reflexivity. }
    destruct (x64_ref_run_jcc_ret_props bytes prefix suffix
      (x64_cc_not_of_preg p)
      (N.of_nat (x64_block_offset prog
        (S (f_pc (hwr_full st))))) r
      HbytesIns Hrip HhaltR HpreJcc HcondFalse)
      as [Hpre2 Hknown2].
    split; [exact Hpre2|].
    assert (Hafter :
      x64_ref_hwr_after bytes st (pRETP p) r =
      x64_ref_run 2 bytes r).
    { unfold x64_ref_hwr_after. rewrite HstepLen. rewrite Hpred.
      reflexivity. }
    rewrite Hafter, Hknown2.
    cbn [x64_ref_next_known]. reflexivity.
  - (* predicate fails: only the complemented jump executes *)
    cbn iota.
    assert (Hdec : x64_decode (skipn (ri_rip r) bytes) =
      Some (xi_jcc (x64_cc_not_of_preg p)
        (N.of_nat (x64_block_offset prog
          (S (f_pc (hwr_full st))))), x64_encode xi_ret ++ suffix)).
    { rewrite HbytesIns, Hrip, skipn_prefix_bytes.
      apply x64_decode_encode. exact HwfJcc. }
    split.
    + change (x64_ref_run_pre 1 bytes r).
      apply x64_ref_run_pre_one_decode with
        (prefix := prefix)
        (rest := x64_encode xi_ret ++ suffix)
        (i := xi_jcc (x64_cc_not_of_preg p)
          (N.of_nat (x64_block_offset prog
            (S (f_pc (hwr_full st))))));
        assumption.
    + assert (Hafter :
        x64_ref_hwr_after bytes st (pRETP p) r =
        x64_ref_run 1 bytes r).
      { unfold x64_ref_hwr_after. rewrite HstepLen. rewrite Hpred.
        reflexivity. }
      rewrite Hafter.
      rewrite (x64_ref_run_one_ctl_known bytes r
        (xi_jcc (x64_cc_not_of_preg p)
          (N.of_nat (x64_block_offset prog
            (S (f_pc (hwr_full st)))))) (x64_encode xi_ret ++ suffix)
        HhaltR Hdec I).
      cbn [x64_ref_next_known]. reflexivity.
Qed.

Theorem x64_ref_hwr_block_prop :
  forall prog bytes st r ins stack zk ck,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    ri_limit r = 64 ->
    hw_stack (hwr_hw st) =
      map (x64_block_offset prog) stack ->
    ri_zf_known r = zk ->
    ri_cf_known r = ck ->
    x64_hwr_ins_side prog st ins ->
    x64_ref_lp_shadow_ins_bool prog (f_pc (hwr_full st))
      stack zk ck ins = true ->
    x64_ref_run_pre (x64_hwr_step_len st ins) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st ins r),
     ri_cf_known (x64_ref_hwr_after bytes st ins r)) =
    x64_ref_next_known ins (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r ins stack zk ck
    Hbytes Hwfprog Hnth Hwrel Hrel Hhalt Hlimit Hstack
    Hzk Hck Hside Hshadow.
  assert (HwfIns : x64_block_wf ins).
  { rewrite Forall_forall in Hwfprog. apply Hwfprog.
    eapply nth_error_In. exact Hnth. }
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d
                 | target | | p |].
  - (* pCMP *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pCMP a b)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pJMP *)
    exact (x64_ref_pjmp_block_prop prog bytes st r p target stack zk ck
      Hbytes Hnth Hwrel Hrel Hhalt Hside Hshadow Hzk Hck).
  - (* pSHL *)
    assert (Hsh : x64_ref_ins_shift_ok (pSHL d a imm)).
    { apply x64_ref_ins_shift_ok_of_shadow with
        (prog := prog) (pc := f_pc (hwr_full st))
        (stack := stack) (zk := zk) (ck := ck).
      exact Hshadow. }
    exact (x64_ref_nonctl_block_prop prog bytes st r (pSHL d a imm)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I Hsh).
  - (* pSHR *)
    assert (Hsh : x64_ref_ins_shift_ok (pSHR d a imm)).
    { apply x64_ref_ins_shift_ok_of_shadow with
        (prog := prog) (pc := f_pc (hwr_full st))
        (stack := stack) (zk := zk) (ck := ck).
      exact Hshadow. }
    exact (x64_ref_nonctl_block_prop prog bytes st r (pSHR d a imm)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I Hsh).
  - (* pADD *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pADD d a b)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pSUB *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pSUB d a b)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pLD *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pLD d a imm)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pST *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pST d a imm)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pMOVI *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pMOVI d imm)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pBOOL *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pBOOL tbl d a b)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pPUTC *)
    exact (x64_ref_nonctl_block_prop prog bytes st r (pPUTC d)
      Hbytes Hnth Hwrel Hrel Hhalt HwfIns I I).
  - (* pCALL *)
    exact (x64_ref_pcall_block_prop prog bytes st r target stack zk ck
      Hbytes Hnth Hwrel Hrel Hhalt Hlimit Hstack Hside Hshadow).
  - (* pRET *)
    exact (x64_ref_pret_block_prop prog bytes st r stack zk ck
      Hbytes Hnth Hwrel Hrel Hhalt).
  - (* pRETP *)
    exact (x64_ref_pretp_block_prop prog bytes st r p stack zk ck
      Hbytes Hnth Hwrel Hrel Hhalt Hside Hshadow Hzk Hck).
  - (* pHALT *)
    exact (x64_ref_phalt_block_prop prog bytes st r stack zk ck
      Hbytes Hnth Hwrel Hrel Hhalt).
Qed.

Print Assumptions two32_lt_two64.
Print Assumptions x64_encode_call_length.
Print Assumptions x64_ref_step_instr_ctl_known.
Print Assumptions x64_ref_run_succ.
Print Assumptions x64_ref_run_one_eq_step.
Print Assumptions x64_ref_step_decode_eq.
Print Assumptions x64_ref_run_one_ctl_known.
Print Assumptions x64_ref_call_fix_known.
Print Assumptions x64_ref_step_instr_jcc_not_taken_shape.
Print Assumptions x64_ref_run_jcc_ret_props.
Print Assumptions x64_ref_single_noncall_block_prop.
Print Assumptions x64_ref_pjmp_block_prop.
Print Assumptions x64_ref_pret_block_prop.
Print Assumptions x64_ref_phalt_block_prop.
Print Assumptions x64_ref_pcall_block_prop.
Print Assumptions x64_ref_pretp_block_prop.
Print Assumptions x64_ref_hwr_block_prop.
