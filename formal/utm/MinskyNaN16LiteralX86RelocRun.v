(** * Coupled byte-linear execution of relocated literal programs

    [x64_reloc_program_bytes_lookup] decomposes the relocated flat byte
    stream at any instruction block.  Building on that, this module
    defines a coupled guest/hardware driver that executes each relocated
    block through [x64_hw_run], mirrors the guest CALL return-slot write
    and PUTC output byte, and proves its agreement with the guest driver
    under an explicit per-step side condition on jump bounds, flags and
    the hardware return stack. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralX86 MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpProgram
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86HwBlock
  MinskyNaN16LiteralX86RelocLayout MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocStep MinskyNaN16LiteralX86IpAll.

Open Scope nat_scope.
Open Scope list_scope.

(** ** Decomposing the relocated flat byte stream *)

Lemma x64_reloc_instrs_from_lookup :
  forall full start prog pc ins,
    nth_error prog pc = Some ins ->
    exists pre suffix,
      x64_encode_program (x64_reloc_instrs_from full prog start) =
        pre ++ (x64_encode_program
                  (x64_reloc_block full (start + pc) ins) ++ suffix) /\
      List.length pre = x64_block_offset prog pc.
Proof.
  intros full start prog pc ins Hnth.
  revert full start prog ins Hnth.
  induction pc as [|k IH]; intros full start prog ins Hnth.
  - destruct prog as [|a rest].
    + cbn [nth_error] in Hnth; discriminate Hnth.
    + cbn [nth_error] in Hnth. injection Hnth as Heq. subst ins.
      exists [], (x64_encode_program
        (x64_reloc_instrs_from full rest (S start))).
      split.
      * change (x64_encode_program
          (x64_reloc_block full start a ++
           x64_reloc_instrs_from full rest (S start)) =
          x64_encode_program (x64_reloc_block full (start + 0) a) ++
          x64_encode_program
            (x64_reloc_instrs_from full rest (S start))).
        rewrite x64_encode_program_app.
        replace (start + 0) with start by lia.
        reflexivity.
      * cbn [List.length x64_block_offset]. reflexivity.
  - destruct prog as [|a rest].
    + cbn [nth_error] in Hnth; discriminate Hnth.
    + cbn [nth_error] in Hnth.
      destruct (IH full (S start) rest ins Hnth)
        as [pre [suffix [Hbytes Hlen]]].
      exists (x64_encode_program
        (x64_reloc_block full start a) ++ pre), suffix.
      split.
      * replace (start + S k) with (S start + k) by lia.
        change (x64_encode_program
          (x64_reloc_block full start a ++
           x64_reloc_instrs_from full rest (S start)) =
          (x64_encode_program (x64_reloc_block full start a) ++ pre) ++
          (x64_encode_program
            (x64_reloc_block full (S start + k) ins) ++ suffix)).
        rewrite x64_encode_program_app, Hbytes.
        rewrite app_assoc. reflexivity.
      * rewrite List.length_app, Hlen.
        rewrite (x64_reloc_block_bytes_length full start a).
        cbn [x64_block_offset]. reflexivity.
Qed.

Lemma x64_reloc_program_bytes_lookup :
  forall prog pc ins,
    nth_error prog pc = Some ins ->
    exists pre suffix,
      x64_reloc_program_bytes prog =
        pre ++ (x64_encode_program
                  (x64_reloc_block prog pc ins) ++ suffix) /\
      List.length pre = x64_block_offset prog pc.
Proof.
  intros prog pc ins Hnth.
  unfold x64_reloc_program_bytes, x64_reloc_program, x64_reloc_instrs.
  destruct (x64_reloc_instrs_from_lookup prog 0 prog pc ins Hnth)
    as [pre [suffix [Hbytes Hlen]]].
  exists pre, suffix. split.
  - replace (0 + pc) with pc in Hbytes by lia.
    exact Hbytes.
  - exact Hlen.
Qed.

Lemma x64_full_step_all_nonctl_halted :
  forall ins s,
    x64_nonctlP ins ->
    f_halted (x64_full_step_all ins s) = f_halted s.
Proof.
  intros ins s H.
  destruct ins;
    cbn [x64_nonctlP x64_full_step_all x64_full_step f_halted] in *;
    try contradiction; reflexivity.
Qed.

(** ** Coupled hardware driver with CALL/PUTC hooks *)

Record X64HwRunState := {
  hwr_full : X64FullState;
  hwr_hw : X64HwState;
  hwr_out : string
}.

Definition x64_hwr_call_fix
    (s : X64FullState) (h : X64HwState) : X64HwState :=
  {| hw_exec := x64_call_return_write (f_pc s) (hw_exec h);
     hw_ip := hw_ip h;
     hw_stack := hw_stack h;
     hw_halted := hw_halted h |}.

Definition x64_hwr_step
    (prog : list InstrP) (bytes : list N) (st : X64HwRunState)
    : X64HwRunState :=
  if f_halted (hwr_full st) then st
  else
    match nth_error prog (f_pc (hwr_full st)) with
    | None => st
    | Some ins =>
        let s := hwr_full st in
        let h := hwr_hw st in
        let h' :=
          match ins with
          | pJMP _ _ | pCALL _ | pRET | pHALT => x64_hw_run 1 bytes h
          | pRETP p =>
              if x86_pred_holds p
                   (z_zf (f_exec s)) (z_cf (f_exec s))
              then x64_hw_run 2 bytes h
              else x64_hw_run 1 bytes h
          | _ => x64_hw_run (List.length (x64_block ins)) bytes h
          end in
        let h'' :=
          match ins with
          | pCALL _ => x64_hwr_call_fix s h'
          | _ => h'
          end in
        let s' := x64_full_step_all ins s in
        let out' :=
          match ins with
          | pPUTC _ =>
              append (hwr_out st)
                (String (Ascii.ascii_of_nat
                  (N.to_nat (N.land (z_eax (hw_exec h'')) 255%N)))
                  EmptyString)
          | _ => hwr_out st
          end in
        {| hwr_full := s'; hwr_hw := h''; hwr_out := out' |}
    end.

Fixpoint x64_hwr_run
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) : X64HwRunState :=
  match fuel with
  | O => st
  | S f =>
      if f_halted (hwr_full st) then st
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => st
        | Some _ =>
            x64_hwr_run f prog bytes (x64_hwr_step prog bytes st)
        end
  end.

Definition x64_hwr_rel (prog : list InstrP) (st : X64HwRunState) : Prop :=
  hw_ip (hwr_hw st) = x64_block_offset prog (f_pc (hwr_full st)) /\
  hw_exec (hwr_hw st) = f_exec (hwr_full st) /\
  hw_halted (hwr_hw st) = f_halted (hwr_full st) /\
  hwr_out st = f_out (hwr_full st).

Definition x64_hwr_ins_side
    (prog : list InstrP) (st : X64HwRunState) (ins : InstrP) : Prop :=
  let s := hwr_full st in
  let h := hwr_hw st in
  match ins with
  | pJMP _ target =>
      (N.of_nat (x64_block_offset prog target) < 2 ^ 32)%N /\
      (N.of_nat (x64_block_offset prog (S (f_pc s))) < 2 ^ 32)%N
  | pCALL target =>
      (N.of_nat (x64_block_offset prog target) < 2 ^ 32)%N
  | pRET =>
      exists restk,
        hw_stack h =
        x64_block_offset prog
          (N.to_nat (z_mem (f_exec s) (x64_slot 15))) :: restk
  | pRETP p =>
      (N.of_nat (x64_block_offset prog (S (f_pc s))) < 2 ^ 32)%N /\
      negb (andb (z_zf (f_exec s)) (z_cf (f_exec s))) = true /\
      (if x86_pred_holds p (z_zf (f_exec s)) (z_cf (f_exec s))
       then exists restk,
         hw_stack h =
         x64_block_offset prog
           (N.to_nat (z_mem (f_exec s) (x64_slot 15))) :: restk
       else True)
  | _ => True
  end.

Fixpoint x64_hwr_ok
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if f_halted (hwr_full st) then True
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => True
        | Some ins =>
            x64_hwr_ins_side prog st ins /\
            x64_hwr_ok f prog bytes (x64_hwr_step prog bytes st)
        end
  end.

(** ** Reducing the coupled step on each instruction class *)

Lemma x64_hwr_step_full :
  forall prog bytes st ins,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    hwr_full (x64_hwr_step prog bytes st) =
      x64_full_step_all ins (hwr_full st).
Proof.
  intros prog bytes st ins Hh Hnth.
  unfold x64_hwr_step. rewrite Hh, Hnth.
  destruct ins; reflexivity.
Qed.

Lemma x64_hwr_step_eq_nonctl :
  forall prog bytes st ins,
    x64_nonctlP ins ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all ins (hwr_full st);
       hwr_hw := x64_hw_run (List.length (x64_block ins)) bytes (hwr_hw st);
       hwr_out :=
         match ins with
         | pPUTC _ =>
             append (hwr_out st)
               (String (Ascii.ascii_of_nat
                 (N.to_nat (N.land
                   (z_eax (hw_exec
                     (x64_hw_run (List.length (x64_block ins)) bytes
                       (hwr_hw st)))) 255%N))) EmptyString)
         | _ => hwr_out st
         end |}.
Proof.
  intros prog bytes st ins Hnc Hh Hnth.
  destruct ins; cbn [x64_nonctlP] in Hnc; try contradiction;
    unfold x64_hwr_step; rewrite Hh, Hnth; cbn beta zeta;
    reflexivity.
Qed.

Lemma x64_hwr_step_eq_pjmp :
  forall prog bytes st p target,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pJMP p target) ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all (pJMP p target) (hwr_full st);
       hwr_hw := x64_hw_run 1 bytes (hwr_hw st);
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st p target Hh Hnth.
  unfold x64_hwr_step. rewrite Hh, Hnth. cbn beta zeta. reflexivity.
Qed.

Lemma x64_hwr_step_eq_pcall :
  forall prog bytes st target,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pCALL target) ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all (pCALL target) (hwr_full st);
       hwr_hw := x64_hwr_call_fix (hwr_full st)
         (x64_hw_run 1 bytes (hwr_hw st));
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st target Hh Hnth.
  unfold x64_hwr_step. rewrite Hh, Hnth. cbn beta zeta. reflexivity.
Qed.

Lemma x64_hwr_step_eq_pret :
  forall prog bytes st,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some pRET ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all pRET (hwr_full st);
       hwr_hw := x64_hw_run 1 bytes (hwr_hw st);
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st Hh Hnth.
  unfold x64_hwr_step. rewrite Hh, Hnth. cbn beta zeta. reflexivity.
Qed.

Lemma x64_hwr_step_eq_phalt :
  forall prog bytes st,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some pHALT ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all pHALT (hwr_full st);
       hwr_hw := x64_hw_run 1 bytes (hwr_hw st);
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st Hh Hnth.
  unfold x64_hwr_step. rewrite Hh, Hnth. cbn beta zeta. reflexivity.
Qed.

Lemma x64_hwr_step_eq_pretp_ft :
  forall prog bytes st p,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pRETP p) ->
    x86_pred_holds p
      (z_zf (f_exec (hwr_full st))) (z_cf (f_exec (hwr_full st))) = false ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all (pRETP p) (hwr_full st);
       hwr_hw := x64_hw_run 1 bytes (hwr_hw st);
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st p Hh Hnth Hpred.
  unfold x64_hwr_step. rewrite Hh, Hnth.
  cbn beta zeta. rewrite Hpred. reflexivity.
Qed.

Lemma x64_hwr_step_eq_pretp_tk :
  forall prog bytes st p,
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pRETP p) ->
    x86_pred_holds p
      (z_zf (f_exec (hwr_full st))) (z_cf (f_exec (hwr_full st))) = true ->
    x64_hwr_step prog bytes st =
    {| hwr_full := x64_full_step_all (pRETP p) (hwr_full st);
       hwr_hw := x64_hw_run 2 bytes (hwr_hw st);
       hwr_out := hwr_out st |}.
Proof.
  intros prog bytes st p Hh Hnth Hpred.
  unfold x64_hwr_step. rewrite Hh, Hnth.
  cbn beta zeta. rewrite Hpred. reflexivity.
Qed.

Print Assumptions x64_reloc_program_bytes_lookup.
Print Assumptions x64_full_step_all_nonctl_halted.
Print Assumptions x64_hwr_step_full.
Print Assumptions x64_hwr_step_eq_nonctl.
Print Assumptions x64_hwr_step_eq_pjmp.
Print Assumptions x64_hwr_step_eq_pcall.
Print Assumptions x64_hwr_step_eq_pret.
Print Assumptions x64_hwr_step_eq_phalt.
Print Assumptions x64_hwr_step_eq_pretp_ft.
Print Assumptions x64_hwr_step_eq_pretp_tk.

(** ** Output handling for non-control blocks *)

Lemma x64_hwr_nonctl_out :
  forall out s ins e',
    x64_nonctlP ins ->
    out = f_out s ->
    e' = f_exec (x64_full_step_all ins s) ->
    (match ins with
     | pPUTC _ =>
         append out
           (String (Ascii.ascii_of_nat
             (N.to_nat (N.land (z_eax e') 255%N))) EmptyString)
     | _ => out
     end) = f_out (x64_full_step_all ins s).
Proof.
  intros out s ins e' Hnc Hout He.
  destruct ins; cbn [x64_nonctlP] in Hnc; try contradiction;
    try (cbn [x64_full_step_all x64_full_step f_out];
         rewrite Hout; reflexivity).
  cbn [x64_full_step_all x64_full_step f_out].
  rewrite Hout, He.
  cbn [x64_full_step_all x64_full_step f_exec].
  reflexivity.
Qed.

(** ** Preservation of the guest/hardware relation *)

Lemma x64_hwr_step_rel_nonctl :
  forall prog bytes st ins,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_nonctlP ins ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st ins Hbytes Hwf Hnc Hrel Hh Hnth.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  assert (Hwfins : x64_block_wf ins).
  { rewrite Forall_forall in Hwf. apply Hwf.
    eapply nth_error_In. exact Hnth. }
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) ins Hnth) as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) ins) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  pose proof (x64_reloc_nonctl_step prog (f_pc (hwr_full st)) ins
    prefix rest (hwr_hw st) (hwr_full st) Hnc Hnth eq_refl
    Hpref HipPrefix HhwHalt Hexec Hwfins) as Hrun.
  cbn zeta in Hrun.
  rewrite <- Hbytes' in Hrun.
  destruct Hrun as [Hri [Hre [Hrh Hrs]]].
  pose proof (x64_hwr_step_eq_nonctl prog bytes st ins Hnc Hh Hnth)
    as Hstep.
  rewrite Hstep.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
  split.
  { exact Hri. }
  split.
  { exact Hre. }
  split.
  { transitivity (hw_halted (hwr_hw st)).
    - exact Hrh.
    - transitivity (f_halted (hwr_full st)).
      + exact Hhalt.
      + symmetry. apply x64_full_step_all_nonctl_halted. exact Hnc. }
  { eapply x64_hwr_nonctl_out.
    - exact Hnc.
    - exact Hout.
    - exact Hre. }
Qed.

Lemma x64_hwr_step_rel_pjmp :
  forall prog bytes st p target,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pJMP p target) ->
    x64_hwr_ins_side prog st (pJMP p target) ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st p target Hbytes Hwf Hrel Hh Hnth Hside.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct Hside as [HboundT HboundS].
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) (pJMP p target) Hnth)
    as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) (pJMP p target)) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  pose proof (x64_reloc_pjmp_step prog (f_pc (hwr_full st)) p target
    prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
    HipPrefix HhwHalt Hexec HboundT HboundS) as Hrun.
  cbn zeta in Hrun.
  rewrite <- Hbytes' in Hrun.
  destruct Hrun as [Hri [Hre [Hrh Hrs]]].
  pose proof (x64_hwr_step_eq_pjmp prog bytes st p target Hh Hnth)
    as Hstep.
  rewrite Hstep.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
  split.
  { exact Hri. }
  split.
  { transitivity (hw_exec (hwr_hw st)).
    - exact Hre.
    - exact Hexec. }
  split.
  { transitivity (hw_halted (hwr_hw st)).
    - exact Hrh.
    - exact Hhalt. }
  { exact Hout. }
Qed.

Lemma x64_hwr_step_rel_pcall :
  forall prog bytes st target,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pCALL target) ->
    x64_hwr_ins_side prog st (pCALL target) ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st target Hbytes Hwf Hrel Hh Hnth Hside.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) (pCALL target) Hnth)
    as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) (pCALL target)) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  pose proof (x64_reloc_pcall_step prog (f_pc (hwr_full st)) target
    prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
    HipPrefix HhwHalt Hexec Hside) as Hrun.
  cbn zeta in Hrun.
  rewrite <- Hbytes' in Hrun.
  destruct Hrun as [Hri [Hre [Hrh Hrs]]].
  pose proof (x64_hwr_step_eq_pcall prog bytes st target Hh Hnth)
    as Hstep.
  rewrite Hstep.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted x64_hwr_call_fix].
  split.
  { exact Hri. }
  split.
  { rewrite Hre, Hexec. cbn [x64_full_step_all x64_full_step f_exec].
    reflexivity. }
  split.
  { transitivity (hw_halted (hwr_hw st)).
    - exact Hrh.
    - exact Hhalt. }
  { exact Hout. }
Qed.

Lemma x64_hwr_step_rel_pret :
  forall prog bytes st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some pRET ->
    x64_hwr_ins_side prog st pRET ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st Hbytes Hwf Hrel Hh Hnth Hside.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct Hside as [restk Hstack].
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) pRET Hnth) as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) pRET) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  pose proof (x64_reloc_pret_step prog (f_pc (hwr_full st))
    prefix rest (hwr_hw st) (hwr_full st) restk Hnth eq_refl Hpref
    HipPrefix HhwHalt Hexec Hstack) as Hrun.
  cbn zeta in Hrun.
  rewrite <- Hbytes' in Hrun.
  destruct Hrun as [Hri [Hre [Hrh Hrs]]].
  pose proof (x64_hwr_step_eq_pret prog bytes st Hh Hnth) as Hstep.
  rewrite Hstep.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
  split.
  { exact Hri. }
  split.
  { transitivity (hw_exec (hwr_hw st)).
    - exact Hre.
    - exact Hexec. }
  split.
  { transitivity (hw_halted (hwr_hw st)).
    - exact Hrh.
    - exact Hhalt. }
  { exact Hout. }
Qed.

Lemma x64_hwr_step_rel_phalt :
  forall prog bytes st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some pHALT ->
    x64_hwr_ins_side prog st pHALT ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st Hbytes Hwf Hrel Hh Hnth Hside.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) pHALT Hnth) as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) pHALT) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  pose proof (x64_reloc_phalt_step prog (f_pc (hwr_full st))
    prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl Hpref
    HipPrefix HhwHalt Hexec) as Hrun.
  cbn zeta in Hrun.
  rewrite <- Hbytes' in Hrun.
  destruct Hrun as [Hri [Hre [Hrh Hrs]]].
  pose proof (x64_hwr_step_eq_phalt prog bytes st Hh Hnth) as Hstep.
  rewrite Hstep.
  unfold x64_hwr_rel.
  cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
  split.
  { exact Hri. }
  split.
  { exact Hre. }
  split.
  { exact Hrh. }
  { exact Hout. }
Qed.

Lemma x64_hwr_step_rel_pretp :
  forall prog bytes st p,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some (pRETP p) ->
    x64_hwr_ins_side prog st (pRETP p) ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st p Hbytes Hwf Hrel Hh Hnth Hside.
  destruct Hrel as [Hip [Hexec [Hhalt Hout]]].
  destruct Hside as [HboundS [HflagG HstackCond]].
  destruct (x64_reloc_program_bytes_lookup prog
    (f_pc (hwr_full st)) (pRETP p) Hnth)
    as [prefix [rest [HbytesEq Hpref]]].
  assert (Hbytes' : bytes =
      prefix ++ (x64_encode_program
        (x64_reloc_block prog (f_pc (hwr_full st)) (pRETP p)) ++ rest)).
  { rewrite Hbytes, HbytesEq. reflexivity. }
  assert (HipPrefix : hw_ip (hwr_hw st) = List.length prefix).
  { rewrite Hip. symmetry. exact Hpref. }
  assert (HhwHalt : hw_halted (hwr_hw st) = false).
  { rewrite Hhalt. exact Hh. }
  assert (HflagH : negb (andb
      (z_zf (hw_exec (hwr_hw st)))
      (z_cf (hw_exec (hwr_hw st)))) = true).
  { rewrite Hexec. exact HflagG. }
  destruct (x86_pred_holds p
    (z_zf (f_exec (hwr_full st)))
    (z_cf (f_exec (hwr_full st)))) eqn:Hpred.
  - (* predicate true: conditional return taken *)
    cbn iota in HstackCond.
    destruct HstackCond as [restk Hstack].
    pose proof (x64_reloc_pretp_tk_step prog (f_pc (hwr_full st)) p
      prefix rest (hwr_hw st) (hwr_full st) restk Hnth eq_refl
      Hpref HipPrefix HhwHalt Hexec HflagH Hpred Hstack HboundS)
      as Hrun.
    cbn zeta in Hrun.
    rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_pretp_tk prog bytes st p
      Hh Hnth Hpred) as Hstep.
    rewrite Hstep.
    unfold x64_hwr_rel.
    cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
    split.
    { exact Hri. }
    split.
    { transitivity (hw_exec (hwr_hw st)).
      - exact Hre.
      - exact Hexec. }
    split.
    { transitivity (hw_halted (hwr_hw st)).
      - exact Hrh.
      - exact Hhalt. }
    { exact Hout. }
  - (* predicate false: skip the return *)
    pose proof (x64_reloc_pretp_ft_step prog (f_pc (hwr_full st)) p
      prefix rest (hwr_hw st) (hwr_full st) Hnth eq_refl
      Hpref HipPrefix HhwHalt Hexec HflagH Hpred HboundS)
      as Hrun.
    cbn zeta in Hrun.
    rewrite <- Hbytes' in Hrun.
    destruct Hrun as [Hri [Hre [Hrh Hrs]]].
    pose proof (x64_hwr_step_eq_pretp_ft prog bytes st p
      Hh Hnth Hpred) as Hstep.
    rewrite Hstep.
    unfold x64_hwr_rel.
    cbn [hwr_full hwr_hw hwr_out hw_ip hw_exec hw_halted].
    split.
    { exact Hri. }
    split.
    { transitivity (hw_exec (hwr_hw st)).
      - exact Hre.
      - exact Hexec. }
    split.
    { transitivity (hw_halted (hwr_hw st)).
      - exact Hrh.
      - exact Hhalt. }
    { exact Hout. }
Qed.

Lemma x64_hwr_step_rel :
  forall prog bytes st ins,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_hwr_ins_side prog st ins ->
    x64_hwr_rel prog (x64_hwr_step prog bytes st).
Proof.
  intros prog bytes st ins Hbytes Hwf Hrel Hh Hnth Hside.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |].
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pCMP a b)).
    all: assumption.
  - apply (x64_hwr_step_rel_pjmp prog bytes st p t).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pSHL d a imm)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pSHR d a imm)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pADD d a b)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pSUB d a b)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pLD d a imm)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pST d a imm)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pMOVI d imm)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pBOOL tbl d a b)).
    all: assumption.
  - apply (x64_hwr_step_rel_nonctl prog bytes st (pPUTC d)).
    all: assumption.
  - apply (x64_hwr_step_rel_pcall prog bytes st t).
    all: assumption.
  - apply x64_hwr_step_rel_pret.
    all: assumption.
  - apply (x64_hwr_step_rel_pretp prog bytes st p).
    all: assumption.
  - apply x64_hwr_step_rel_phalt.
    all: assumption.
Qed.

(** ** Coupled run agrees with the guest driver *)

Lemma x64_hwr_run_full_eq_driver :
  forall fuel prog bytes st,
    hwr_full (x64_hwr_run fuel prog bytes st) =
    x64_driver_run fuel prog (hwr_full st).
Proof.
  induction fuel as [|f IH]; intros prog bytes st.
  - cbn [x64_hwr_run x64_driver_run]. reflexivity.
  - cbn [x64_hwr_run x64_driver_run].
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + reflexivity.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      * cbn iota. rewrite IH.
        rewrite (x64_hwr_step_full prog bytes st ins Eh Hnth).
        reflexivity.
      * reflexivity.
Qed.

Lemma x64_hwr_run_rel :
  forall fuel prog bytes st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    x64_hwr_ok fuel prog bytes st ->
    x64_hwr_rel prog (x64_hwr_run fuel prog bytes st).
Proof.
  induction fuel as [|f IH]; intros prog bytes st Hbytes Hwf Hrel Hok.
  - cbn [x64_hwr_run]. exact Hrel.
  - cbn [x64_hwr_run]. cbn [x64_hwr_ok] in Hok.
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + exact Hrel.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      * destruct Hok as [Hside Hoktail].
        apply IH with (bytes := bytes); try assumption.
        apply x64_hwr_step_rel with (ins := ins); try assumption.
      * exact Hrel.
Qed.

Theorem x64_hwr_run_agreement :
  forall fuel prog bytes st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    x64_hwr_ok fuel prog bytes st ->
    x64_hwr_rel prog (x64_hwr_run fuel prog bytes st) /\
    hwr_full (x64_hwr_run fuel prog bytes st) =
      x64_driver_run fuel prog (hwr_full st).
Proof.
  intros fuel prog bytes st Hbytes Hwf Hrel Hok.
  split.
  - apply x64_hwr_run_rel; assumption.
  - apply x64_hwr_run_full_eq_driver.
Qed.

Print Assumptions x64_hwr_nonctl_out.
Print Assumptions x64_hwr_step_rel_nonctl.
Print Assumptions x64_hwr_step_rel_pjmp.
Print Assumptions x64_hwr_step_rel_pcall.
Print Assumptions x64_hwr_step_rel_pret.
Print Assumptions x64_hwr_step_rel_phalt.
Print Assumptions x64_hwr_step_rel_pretp.
Print Assumptions x64_hwr_step_rel.
Print Assumptions x64_hwr_run_full_eq_driver.
Print Assumptions x64_hwr_run_rel.
Print Assumptions x64_hwr_run_agreement.

(** ** Boolean checker for the run side condition *)

Definition x64_nat_lt_two32 (n : nat) : bool :=
  N.ltb (N.of_nat n) (2 ^ 32)%N.

Definition x64_hwr_stack_top_matches
    (prog : list InstrP) (s : X64FullState) (h : X64HwState) : bool :=
  match hw_stack h with
  | [] => false
  | top :: _ =>
      Nat.eqb top
        (x64_block_offset prog
          (N.to_nat (z_mem (f_exec s) (x64_slot 15))))
  end.

Definition x64_hwr_ins_side_bool
    (prog : list InstrP) (st : X64HwRunState) (ins : InstrP) : bool :=
  let s := hwr_full st in
  let h := hwr_hw st in
  match ins with
  | pJMP _ target =>
      x64_nat_lt_two32 (x64_block_offset prog target) &&
      x64_nat_lt_two32 (x64_block_offset prog (S (f_pc s)))
  | pCALL target =>
      x64_nat_lt_two32 (x64_block_offset prog target)
  | pRET =>
      x64_hwr_stack_top_matches prog s h
  | pRETP p =>
      x64_nat_lt_two32 (x64_block_offset prog (S (f_pc s))) &&
      negb (andb (z_zf (f_exec s)) (z_cf (f_exec s))) &&
      (if x86_pred_holds p (z_zf (f_exec s)) (z_cf (f_exec s))
       then x64_hwr_stack_top_matches prog s h
       else true)
  | _ => true
  end.

Fixpoint x64_hwr_ok_bool
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) : bool :=
  match fuel with
  | O => true
  | S f =>
      if f_halted (hwr_full st) then true
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => true
        | Some ins =>
            x64_hwr_ins_side_bool prog st ins &&
            x64_hwr_ok_bool f prog bytes (x64_hwr_step prog bytes st)
        end
  end.

Lemma andb3_true_1 :
  forall a b c : bool, (a && b && c) = true -> a = true.
Proof. intros [] [] [] H; cbn in *; try discriminate; reflexivity. Qed.

Lemma andb3_true_2 :
  forall a b c : bool, (a && b && c) = true -> b = true.
Proof. intros [] [] [] H; cbn in *; try discriminate; reflexivity. Qed.

Lemma andb3_true_3 :
  forall a b c : bool, (a && b && c) = true -> c = true.
Proof. intros [] [] [] H; cbn in *; try discriminate; reflexivity. Qed.

Lemma x64_hwr_stack_top_sound :
  forall prog s h,
    x64_hwr_stack_top_matches prog s h = true ->
    exists restk,
      hw_stack h =
        x64_block_offset prog
          (N.to_nat (z_mem (f_exec s) (x64_slot 15))) :: restk.
Proof.
  intros prog s h H.
  unfold x64_hwr_stack_top_matches in H.
  destruct (hw_stack h) as [|top restk].
  - discriminate H.
  - apply Nat.eqb_eq in H.
    exists restk. rewrite <- H. reflexivity.
Qed.

Lemma x64_hwr_ins_side_bool_sound :
  forall prog st ins,
    x64_hwr_ins_side_bool prog st ins = true ->
    x64_hwr_ins_side prog st ins.
Proof.
  intros prog st ins H.
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_hwr_ins_side_bool x64_hwr_ins_side] in *; try exact I.
  - (* pJMP *)
    apply andb_true_iff in H. destruct H as [Ht Hs].
    split; apply N.ltb_lt; assumption.
  - (* pCALL *)
    apply N.ltb_lt. exact H.
  - (* pRET *)
    apply x64_hwr_stack_top_sound. exact H.
  - (* pRETP *)
    assert (Hbound := andb3_true_1 _ _ _ H).
    assert (Hflag := andb3_true_2 _ _ _ H).
    assert (Hstack := andb3_true_3 _ _ _ H).
    split.
    + apply N.ltb_lt. exact Hbound.
    + split.
      * exact Hflag.
      * destruct (x86_pred_holds p
          (z_zf (f_exec (hwr_full st)))
          (z_cf (f_exec (hwr_full st)))) eqn:Ep;
          cbn iota in Hstack; [apply x64_hwr_stack_top_sound; exact Hstack | exact I].
Qed.

Lemma x64_hwr_ok_bool_sound :
  forall fuel prog bytes st,
    x64_hwr_ok_bool fuel prog bytes st = true ->
    x64_hwr_ok fuel prog bytes st.
Proof.
  induction fuel as [|f IH]; intros prog bytes st H.
  - cbn [x64_hwr_ok_bool x64_hwr_ok]. exact I.
  - cbn [x64_hwr_ok_bool x64_hwr_ok] in *.
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + exact I.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      * apply andb_true_iff in H. destruct H as [Hside Hrec].
        split.
        -- apply x64_hwr_ins_side_bool_sound. exact Hside.
        -- apply IH. exact Hrec.
      * exact I.
Qed.

Theorem x64_hwr_run_agreement_bool :
  forall fuel prog bytes st,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    x64_hwr_rel prog st ->
    x64_hwr_ok_bool fuel prog bytes st = true ->
    x64_hwr_rel prog (x64_hwr_run fuel prog bytes st) /\
    hwr_full (x64_hwr_run fuel prog bytes st) =
      x64_driver_run fuel prog (hwr_full st).
Proof.
  intros fuel prog bytes st Hbytes Hwf Hrel Hok.
  apply x64_hwr_run_agreement; try assumption.
  apply x64_hwr_ok_bool_sound. exact Hok.
Qed.

Print Assumptions x64_hwr_stack_top_sound.
Print Assumptions x64_hwr_ins_side_bool_sound.
Print Assumptions x64_hwr_ok_bool_sound.
Print Assumptions x64_hwr_run_agreement_bool.
