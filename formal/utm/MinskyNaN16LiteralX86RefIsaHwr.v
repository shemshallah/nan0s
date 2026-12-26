(** * Reference-ISA semantics for the coupled relocated hardware driver

    Mirrors the coupled guest/hardware driver with an independent
    architectural reference state.  For every relocated block the
    hardware transitions by [x64_hw_run] and the reference state by the
    same number of [x64_ref_run] steps; CALL return-slot memory writes
    are mirrored in the reference memory.  Under the explicit per-step
    reference contract, the reference state remains [X64RefRel]-related
    to the hardware state throughout the run. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86StackMemory MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RefIsaBridge
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86IpLoop
  MinskyNaN16LiteralX86IpStep MinskyNaN16LiteralX86IpAll
  MinskyNaN16LiteralX86IpProgram MinskyNaN16LiteralX86RelocProgram
  MinskyNaN16LiteralX86RelocRun.

Open Scope nat_scope.

(** ** Reference-side mirror of the CALL return-slot write *)

Definition x64_ref_call_fix (pc : nat) (r : X64RefState) : X64RefState :=
  {| ri_mem := x64_put (ri_mem r) (x64_slot 15) (N.of_nat (S pc));
     ri_rax := ri_rax r;
     ri_rcx := ri_rcx r;
     ri_zf := ri_zf r;
     ri_cf := ri_cf r;
     ri_zf_known := ri_zf_known r;
     ri_cf_known := ri_cf_known r;
     ri_rip := ri_rip r;
     ri_rsp := ri_rsp r;
     ri_limit := ri_limit r;
     ri_stack := ri_stack r;
     ri_halted := ri_halted r |}.

Definition x64_hwr_call_fix_hw (pc : nat) (h : X64HwState) : X64HwState :=
  {| hw_exec := x64_call_return_write pc (hw_exec h);
     hw_ip := hw_ip h;
     hw_stack := hw_stack h;
     hw_halted := hw_halted h |}.

Lemma x64_hwr_call_fix_hw_rel :
  forall pc h r,
    X64RefRel h r ->
    X64RefRel (x64_hwr_call_fix_hw pc h) (x64_ref_call_fix pc r).
Proof.
  intros pc h r Hrel.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk].
  constructor.
  - exact Hip.
  - exact Hhalt.
  - cbn [x64_hwr_call_fix_hw x64_ref_call_fix
         x64_call_return_write z_eax z_mem].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_eax]. exact Heax.
  - cbn [x64_hwr_call_fix_hw x64_ref_call_fix x64_call_return_write z_ecx].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_ecx]. exact Hecx.
  - cbn [x64_hwr_call_fix_hw x64_ref_call_fix x64_call_return_write z_ecx].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_ecx]. exact Hrcw.
  - cbn [x64_hwr_call_fix_hw x64_ref_call_fix x64_call_return_write z_mem].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_mem]. rewrite Hmem. reflexivity.
  - intros Hk. cbn [x64_hwr_call_fix_hw x64_ref_call_fix
      x64_call_return_write z_zf].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_zf]. exact (Hzf Hk).
  - intros Hk. cbn [x64_hwr_call_fix_hw x64_ref_call_fix
      x64_call_return_write z_cf].
    destruct (hw_exec h) as [m eax ecx zf cf].
    cbn [x64_call_return_write z_cf]. exact (Hcf Hk).
  - cbn [x64_hwr_call_fix_hw x64_ref_call_fix x64_call_return_write
      hw_stack hw_halted].
    exact Hstk.
Qed.

Lemma x64_hwr_call_fix_rel :
  forall s h r,
    X64RefRel h r ->
    X64RefRel (x64_hwr_call_fix s h)
      (x64_ref_call_fix (f_pc s) r).
Proof.
  intros s h r Hrel.
  apply x64_hwr_call_fix_hw_rel. exact Hrel.
Qed.

(** ** Mirror of the coupled hardware step on the reference state *)

Definition x64_hwr_step_len (st : X64HwRunState) (ins : InstrP) : nat :=
  match ins with
  | pJMP _ _ | pCALL _ | pRET | pHALT => 1
  | pRETP p =>
      if x86_pred_holds p
           (z_zf (f_exec (hwr_full st)))
           (z_cf (f_exec (hwr_full st)))
      then 2 else 1
  | _ => List.length (x64_block ins)
  end.

Definition x64_ref_hwr_after
    (bytes : list N) (st : X64HwRunState) (ins : InstrP)
    (r : X64RefState) : X64RefState :=
  let r' := x64_ref_run (x64_hwr_step_len st ins) bytes r in
  match ins with
  | pCALL _ => x64_ref_call_fix (f_pc (hwr_full st)) r'
  | _ => r'
  end.

Theorem x64_hwr_step_ref_rel :
  forall prog bytes st r ins,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    X64RefRel (hwr_hw st) r ->
    f_halted (hwr_full st) = false ->
    nth_error prog (f_pc (hwr_full st)) = Some ins ->
    x64_ref_run_pre (x64_hwr_step_len st ins) bytes r ->
    X64RefRel (hwr_hw (x64_hwr_step prog bytes st))
      (x64_ref_hwr_after bytes st ins r).
Proof.
  intros prog bytes st r ins Hbytes Hwf Hrel Hhalt Hnth Hpre.
  destruct ins as [a b | p target | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | target
                 | | p |].
  all: unfold x64_hwr_step;
    rewrite Hhalt, Hnth;
    cbn [x64_hwr_step_len x64_ref_hwr_after x64_hwr_call_fix
         x64_hwr_call_fix_hw hwr_hw].
  - (* pCMP *) apply x64_ref_run_rel; assumption.
  - (* pJMP *) apply x64_ref_run_rel; assumption.
  - (* pSHL *) apply x64_ref_run_rel; assumption.
  - (* pSHR *) apply x64_ref_run_rel; assumption.
  - (* pADD *) apply x64_ref_run_rel; assumption.
  - (* pSUB *) apply x64_ref_run_rel; assumption.
  - (* pLD *) apply x64_ref_run_rel; assumption.
  - (* pST *) apply x64_ref_run_rel; assumption.
  - (* pMOVI *) apply x64_ref_run_rel; assumption.
  - (* pBOOL *) apply x64_ref_run_rel; assumption.
  - (* pPUTC *) apply x64_ref_run_rel; assumption.
  - (* pCALL *)
    change (X64RefRel
      (x64_hwr_call_fix_hw (f_pc (hwr_full st))
        (x64_hw_run 1 bytes (hwr_hw st)))
      (x64_ref_call_fix (f_pc (hwr_full st))
        (x64_ref_run 1 bytes r))).
    apply x64_hwr_call_fix_hw_rel.
    apply x64_ref_run_rel; assumption.
  - (* pRET *) apply x64_ref_run_rel; assumption.
  - (* pRETP *)
    destruct (x86_pred_holds p
      (z_zf (f_exec (hwr_full st))) (z_cf (f_exec (hwr_full st))))
      eqn:Epred.
    + cbn [x64_hwr_step_len x64_ref_hwr_after] in Hpre.
      rewrite Epred in Hpre.
      change (X64RefRel (x64_hw_run 2 bytes (hwr_hw st))
        (x64_ref_run 2 bytes r)).
      apply x64_ref_run_rel; assumption.
    + cbn [x64_hwr_step_len x64_ref_hwr_after] in Hpre.
      rewrite Epred in Hpre.
      change (X64RefRel (x64_hw_run 1 bytes (hwr_hw st))
        (x64_ref_run 1 bytes r)).
      apply x64_ref_run_rel; assumption.
  - (* pHALT *) apply x64_ref_run_rel; assumption.
Qed.

(** ** Synchronized reference run and contract *)

Fixpoint x64_ref_hwr_run
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) (r : X64RefState) : X64RefState :=
  match fuel with
  | O => r
  | S f =>
      if f_halted (hwr_full st) then r
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => r
        | Some ins =>
            x64_ref_hwr_run f prog bytes
              (x64_hwr_step prog bytes st)
              (x64_ref_hwr_after bytes st ins r)
        end
  end.

Fixpoint x64_ref_hwr_ok
    (fuel : nat) (prog : list InstrP) (bytes : list N)
    (st : X64HwRunState) (r : X64RefState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if f_halted (hwr_full st) then True
      else
        match nth_error prog (f_pc (hwr_full st)) with
        | None => True
        | Some ins =>
            x64_ref_run_pre (x64_hwr_step_len st ins) bytes r /\
            x64_ref_hwr_ok f prog bytes
              (x64_hwr_step prog bytes st)
              (x64_ref_hwr_after bytes st ins r)
        end
  end.

Theorem x64_hwr_run_ref_rel :
  forall fuel prog bytes st r,
    bytes = x64_reloc_program_bytes prog ->
    Forall x64_block_wf prog ->
    X64RefRel (hwr_hw st) r ->
    x64_ref_hwr_ok fuel prog bytes st r ->
    X64RefRel (hwr_hw (x64_hwr_run fuel prog bytes st))
      (x64_ref_hwr_run fuel prog bytes st r).
Proof.
  induction fuel as [|f IH]; intros prog bytes st r
    Hbytes Hwf Hrel Hok.
  - cbn [x64_hwr_run x64_ref_hwr_run]. exact Hrel.
  - cbn [x64_hwr_run x64_ref_hwr_run x64_ref_hwr_ok].
    destruct (f_halted (hwr_full st)) eqn:Eh.
    + exact Hrel.
    + destruct (nth_error prog (f_pc (hwr_full st))) as [ins|] eqn:Hnth.
      2: exact Hrel.
      destruct Hok as [Hpre HokTail].
      apply IH; try assumption.
      apply x64_hwr_step_ref_rel with (ins := ins); try assumption.
Qed.

Print Assumptions x64_hwr_call_fix_hw_rel.
Print Assumptions x64_hwr_step_ref_rel.
Print Assumptions x64_hwr_run_ref_rel.
