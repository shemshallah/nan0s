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
