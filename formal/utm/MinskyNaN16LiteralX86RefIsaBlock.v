(** * Block-level reference contract for non-control guest instructions

    Packages the straight-line reference execution theorem into the exact
    per-block contract used by the synchronized hardware driver.  For a
    non-control guest instruction it proves both the full
    [x64_ref_run_pre] contract and the known-flag shadow update after
    [x64_ref_hwr_after]. *)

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
  MinskyNaN16LiteralX86RefIsaShadow.

Open Scope nat_scope.

(** ** Shared block-context facts *)

Lemma x64_ref_block_context :
  forall prog bytes st r ins,
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    exists prefix suffix,
      bytes = prefix ++
        (x64_encode_program
          (x64_reloc_block prog (f_pc (hwr_full st)) ins) ++ suffix) /\
      ri_rip r = List.length prefix /\
      ri_halted r = false.
Proof.
  intros prog bytes st r ins Hbytes Hnth Hwrel Hrel Hhalt.
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) ins Hnth) as [prefix [suffix [HbytesEq Hpref]]].
  destruct Hwrel as [Hwip [Hwexec [Hwhalt Hwout]]].
  exists prefix, suffix.
  split; [|split].
  - rewrite Hbytes, HbytesEq. reflexivity.
  - rewrite (@rr_ip (hwr_hw st) r Hrel), Hwip. symmetry. exact Hpref.
  - rewrite (@rr_halted (hwr_hw st) r Hrel), Hwhalt. exact Hhalt.
Qed.

(** ** Guest-level shift side condition *)

Definition x64_ref_ins_shift_ok (ins : InstrP) : Prop :=
  match ins with
  | pSHL _ _ imm | pSHR _ _ imm => imm mod 32 <> 0
  | _ => True
  end.

Lemma x64_ref_ins_shift_ok_of_shadow :
  forall prog pc stack zk ck ins,
    x64_ref_lp_shadow_ins_bool prog pc stack zk ck ins = true ->
    x64_ref_ins_shift_ok ins.
Proof.
  intros prog pc stack zk ck ins H.
  destruct ins;
    cbn [x64_ref_lp_shadow_ins_bool x64_ref_ins_shift_ok] in *;
    try exact I.
  - (* pSHL *) apply Nat.ltb_lt in H. lia.
  - (* pSHR *) apply Nat.ltb_lt in H. lia.
Qed.

Lemma x64_ref_ins_shift_ok_of_block :
  forall ins,
    x64_nonctlP ins ->
    x64_ref_ins_shift_ok ins ->
    Forall x64_ref_shift_ok (x64_block ins).
Proof.
  intros ins Hnc Hsh.
  destruct ins; cbn [x64_nonctlP] in Hnc; try contradiction.
  all: try solve [repeat constructor; cbn [x64_ref_shift_ok]; exact I].
  - (* pSHL *)
    cbn [x64_ref_ins_shift_ok] in Hsh.
    cbn [x64_block].
    constructor.
    { exact I. }
    constructor.
    { cbn [x64_ref_shift_ok]. rewrite Nat2N.id. exact Hsh. }
    constructor.
    { exact I. }
    constructor.
  - (* pSHR *)
    cbn [x64_ref_ins_shift_ok] in Hsh.
    cbn [x64_block].
    constructor.
    { exact I. }
    constructor.
    { cbn [x64_ref_shift_ok]. rewrite Nat2N.id. exact Hsh. }
    constructor.
    { exact I. }
    constructor.
Qed.

Lemma x64_hwr_step_len_nonctl :
  forall st ins,
    x64_nonctlP ins ->
    x64_hwr_step_len st ins = List.length (x64_block ins).
Proof.
  intros st ins Hnc.
  destruct ins; cbn [x64_nonctlP x64_hwr_step_len] in *;
    try contradiction; reflexivity.
Qed.

Lemma x64_ref_hwr_after_nonctl :
  forall bytes st ins r,
    x64_nonctlP ins ->
    x64_ref_hwr_after bytes st ins r =
    x64_ref_run (x64_hwr_step_len st ins) bytes r.
Proof.
  intros bytes st ins r Hnc.
  destruct ins; cbn [x64_nonctlP x64_ref_hwr_after] in *;
    try contradiction; reflexivity.
Qed.

(** ** Straight-line guest block contract *)

Lemma x64_ref_nonctl_block_prop :
  forall prog bytes st r ins,
    bytes = x64_reloc_program_bytes prog ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_rel prog st ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    x64_block_wf ins ->
    x64_nonctlP ins ->
    x64_ref_ins_shift_ok ins ->
    x64_ref_run_pre (x64_hwr_step_len st ins) bytes r /\
    (ri_zf_known (x64_ref_hwr_after bytes st ins r),
     ri_cf_known (x64_ref_hwr_after bytes st ins r)) =
    x64_ref_next_known ins (ri_zf_known r, ri_cf_known r).
Proof.
  intros prog bytes st r ins Hbytes Hnth Hwrel Hrel Hhalt
    Hwf Hnc Hsh.
  destruct (x64_ref_block_context prog bytes st r ins
    Hbytes Hnth Hwrel Hrel Hhalt)
    as [prefix [suffix [HbytesEq [Hrip HhaltR]]]].
  assert (HbytesIns :
    bytes = prefix ++ (x64_encode_program (x64_block ins) ++ suffix)).
  { rewrite HbytesEq.
    rewrite (x64_reloc_block_nonctl prog (f_pc (hwr_full st)) ins Hnc).
    reflexivity. }
  assert (Hnoctl : Forall x64_no_ctl_instr (x64_block ins)).
  { apply x64_block_no_ctl_of_nonctl. exact Hnc. }
  assert (Hshins : Forall x64_ref_shift_ok (x64_block ins)).
  { apply x64_ref_ins_shift_ok_of_block; assumption. }
  destruct (x64_ref_run_straight_encode (x64_block ins) prefix suffix r
    Hrip HhaltR Hnoctl Hwf Hshins)
    as [Hpre [HripRun [HhaltRun HknownRun]]].
  rewrite <- HbytesIns in Hpre, HknownRun.
  rewrite (x64_ref_hwr_after_nonctl bytes st ins r Hnc).
  rewrite (x64_hwr_step_len_nonctl st ins Hnc).
  split; [exact Hpre|].
  rewrite HknownRun.
  rewrite <- x64_ref_next_known_fold.
  reflexivity.
Qed.

Print Assumptions x64_ref_block_context.
Print Assumptions x64_ref_ins_shift_ok_of_shadow.
Print Assumptions x64_ref_ins_shift_ok_of_block.
Print Assumptions x64_hwr_step_len_nonctl.
Print Assumptions x64_ref_hwr_after_nonctl.
Print Assumptions x64_ref_nonctl_block_prop.
