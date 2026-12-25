(** * Reference x86-64 subset semantics: control, runs and equivalence

    Extends the reference architectural data semantics with the exact
    used-subset control instructions and a fuel-indexed run:

    - [x64_ref_step_instr] executes decoded instructions against the
      reference state: byte RIP, 64-bit [RSP] over the byte stack image,
      and the explicit empty-stack RET halt rule from
      [MinskyNaN16LiteralX86StackSemantics.v];
    - [x64_ref_step_pre] records the well-formedness and liveness
      contract for a step: CALL stack bounds, flag availability for JCC,
      and non-zero shift counts;
    - [x64_ref_step_instr_rel], [x64_ref_step_rel] and
      [x64_ref_run_rel] prove byte-decoded hardware execution agrees
      with this reference semantics for the whole used x64 subset;
    - [x64_ref_run_ok_bool] and its soundness theorem provide a fast
      boolean checker for the per-step contract.

    Only ZF/CF are tracked in the reference flags; OF is fixed clear,
    so the [cc_o]/[cc_no] encodings used for the NEVER/ALWAYS predicates
    evaluate to false/true as in the hardware subset.  Flag results not
    represented by the compact hardware state are marked unknown by the
    reference data semantics and must be overwritten before a branch. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Fetch MinskyNaN16LiteralX86ByteControl
  MinskyNaN16LiteralX86StackMemory MinskyNaN16LiteralX86StackSemantics
  MinskyNaN16LiteralX86RefIsaData.

Open Scope nat_scope.

(** ** Reference condition codes and step contract *)

Definition x64_ref_cc_holds (cc : X64CC) (zf cf : bool) : bool :=
  match cc with
  | cc_o => false
  | cc_no => true
  | cc_b => cf
  | cc_ae => orb zf (negb cf)
  | cc_e => zf
  | cc_ne => negb zf
  | cc_be => orb zf cf
  | cc_a => andb (negb zf) (negb cf)
  end.

Lemma x64_ref_cc_holds_eq :
  forall cc zf cf,
    x64_ref_cc_holds cc zf cf = x64_cc_holds cc zf cf.
Proof. intros cc zf cf. destruct cc; reflexivity. Qed.

Definition x64_ref_cc_ready (cc : X64CC) (r : X64RefState) : Prop :=
  match cc with
  | cc_o | cc_no => True
  | cc_b => ri_cf_known r = true
  | cc_e | cc_ne => ri_zf_known r = true
  | cc_ae | cc_be | cc_a =>
      ri_zf_known r = true /\ ri_cf_known r = true
  end.

Definition x64_ref_cc_ready_bool (cc : X64CC) (r : X64RefState) : bool :=
  match cc with
  | cc_o | cc_no => true
  | cc_b => ri_cf_known r
  | cc_e | cc_ne => ri_zf_known r
  | cc_ae | cc_be | cc_a =>
      ri_zf_known r && ri_cf_known r
  end.

Lemma x64_ref_cc_ready_bool_sound :
  forall cc r,
    x64_ref_cc_ready_bool cc r = true ->
    x64_ref_cc_ready cc r.
Proof.
  intros cc r H.
  destruct cc; cbn [x64_ref_cc_ready_bool x64_ref_cc_ready] in *;
    try exact I; try exact H;
    apply andb_true_iff in H; destruct H as [Hz Hc]; split; assumption.
Qed.

Lemma x64_ref_cc_holds_agree :
  forall cc r h,
    X64RefRel h r ->
    x64_ref_cc_ready cc r ->
    x64_ref_cc_holds cc (ri_zf r) (ri_cf r) =
    x64_cc_holds cc (z_zf (hw_exec h)) (z_cf (hw_exec h)).
Proof.
  intros cc r h Hrel Hready.
  destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk].
  rewrite x64_ref_cc_holds_eq.
  destruct cc; cbn [x64_ref_cc_ready] in Hready; cbn [x64_ref_cc_holds x64_cc_holds].
  - reflexivity.
  - reflexivity.
  - exact (Hcf Hready).
  - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity.
  - exact (Hzf Hready).
  - rewrite (Hzf Hready). reflexivity.
  - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity.
  - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity.
Qed.

Definition x64_ref_step_pre
    (i : X64Instr) (r : X64RefState) : Prop :=
  x64_wf i /\
  match i with
  | xi_call rel =>
      8 <= ri_rsp r /\
      (N.of_nat (ri_rip r +
        List.length (x64_encode (xi_call rel))) < 2 ^ 64)%N
  | xi_jcc cc _ => x64_ref_cc_ready cc r
  | xi_shl_eax imm => N.to_nat imm mod 32 <> 0
  | xi_shr_eax imm => N.to_nat imm mod 32 <> 0
  | _ => True
  end.

Definition x64_ref_step_pre_bool
    (i : X64Instr) (r : X64RefState) : bool :=
  x64_wf_bool i &&
  match i with
  | xi_call rel =>
      Nat.leb 8 (ri_rsp r) &&
      N.ltb (N.of_nat (ri_rip r +
        List.length (x64_encode (xi_call rel)))) (2 ^ 64)
  | xi_jcc cc _ => x64_ref_cc_ready_bool cc r
  | xi_shl_eax imm => Nat.ltb 0 (N.to_nat imm mod 32)
  | xi_shr_eax imm => Nat.ltb 0 (N.to_nat imm mod 32)
  | _ => true
  end.

Lemma x64_ref_step_pre_bool_sound :
  forall i r,
    x64_ref_step_pre_bool i r = true ->
    x64_ref_step_pre i r.
Proof.
  intros i r H.
  unfold x64_ref_step_pre_bool, x64_ref_step_pre in *.
  apply andb_true_iff in H. destruct H as [Hwf Hrest].
  split; [apply x64_wf_bool_sound; exact Hwf |].
  destruct i; cbn [x64_ref_step_pre] in Hrest |- *; try exact I.
  - (* shl *) apply Nat.ltb_lt in Hrest. lia.
  - (* shr *) apply Nat.ltb_lt in Hrest. lia.
  - (* jcc *) apply x64_ref_cc_ready_bool_sound. exact Hrest.
  - (* call *) apply andb_true_iff in Hrest.
    destruct Hrest as [Hsp Hret].
    split; [apply Nat.leb_le; exact Hsp | apply N.ltb_lt; exact Hret].
Qed.

(** ** Reference instruction semantics *)

Definition x64_ref_step_instr
    (i : X64Instr) (r : X64RefState) : X64RefState :=
  let len := List.length (x64_encode i) in
  match i with
  | xi_jmp rel =>
      x64_ref_ctl r (N.to_nat rel) (ri_rsp r) (ri_stack r)
        (ri_halted r)
  | xi_jcc cc rel =>
      x64_ref_ctl r
        (if x64_ref_cc_holds cc (ri_zf r) (ri_cf r)
         then N.to_nat rel else ri_rip r + len)
        (ri_rsp r) (ri_stack r) (ri_halted r)
  | xi_call rel =>
      x64_ref_ctl r (N.to_nat rel) (ri_rsp r - 8)
        (write64_le (ri_stack r) (ri_rsp r - 8)
          (N.of_nat (ri_rip r + len)))
        (ri_halted r)
  | xi_ret =>
      if Nat.eqb (ri_rsp r) (ri_limit r) then
        x64_ref_ctl r (ri_rip r) (ri_rsp r) (ri_stack r) true
      else
        x64_ref_ctl r
          (N.to_nat (read64_le (ri_stack r) (ri_rsp r)))
          (ri_rsp r + 8) (ri_stack r) (ri_halted r)
  | xi_halt =>
      x64_ref_ctl r (ri_rip r) (ri_rsp r) (ri_stack r) true
  | _ => x64_ref_nonctl_step i r
  end.

Ltac ref_ctl_simpl :=
  unfold x64_ref_eax, x64_ref_ecx, x64_ref_step_instr, x64_hw_step_instr;
  unfold x64_ref_ctl, x64_ref_nonctl_step, x64_exec_instr;
  unfold x64_ref_apply_effect, x64_ref_data_effect,
         ref_eff_mem, ref_eff_rax, ref_eff_rcx, ref_eff_alu, ref_eff_flags,
         ref_eff_ecx_flags_dead, ref_eff_shift, ref_eff_base;
  unfold ri_mem, ri_rax, ri_rcx, ri_zf, ri_cf, ri_zf_known, ri_cf_known,
         ri_rip, ri_rsp, ri_limit, ri_stack, ri_halted,
         ef_mem, ef_rax, ef_rcx, ef_zf, ef_cf, ef_zf_known, ef_cf_known,
         z_mem, z_eax, z_ecx, z_zf, z_cf,
         hw_exec, hw_ip, hw_stack, hw_halted;
  cbn beta iota zeta.

(** ** Per-instruction equivalence *)

Theorem x64_ref_step_instr_rel :
  forall i h r,
    X64RefRel h r ->
    x64_ref_step_pre i r ->
    X64RefRel (x64_hw_step_instr i (hw_ip h) h)
              (x64_ref_step_instr i r).
Proof.
  intros i h r Hrel Hpre.
  destruct i.
  all: try (apply x64_ref_data_step_rel;
            [cbn [x64_ref_data_instr_ok]; exact I | exact Hrel]).
  all: destruct h as [he hip hstk hhalt];
       destruct he as [hm heax hecx hzf hcf];
       destruct r as [rmem rrax rrcx rzf rcf rzk rck rrip rrsp rlim rstk rha];
       destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk];
       unfold x64_ref_eax in Heax;
       unfold x64_ref_ecx in Hecx;
       unfold x64_ref_ecx in Hrcw;
       cbn [ri_mem ri_rax ri_rcx ri_zf ri_cf ri_zf_known ri_cf_known
            ri_rip ri_rsp ri_limit ri_stack ri_halted
            z_mem z_eax z_ecx z_zf z_cf
            hw_exec hw_ip hw_stack hw_halted] in *.
  - (* xi_jmp *)
    constructor; ref_ctl_simpl; try assumption; try reflexivity.
  - (* xi_jcc *)
    unfold x64_ref_step_pre in Hpre.
    unfold x64_ref_cc_ready in Hpre.
    unfold ri_zf_known, ri_cf_known in Hpre.
    cbn beta iota zeta in Hpre.
    destruct Hpre as [_ Hready].
    assert (Hcc : x64_ref_cc_holds cc rzf rcf =
                  x64_cc_holds cc hzf hcf).
    { rewrite x64_ref_cc_holds_eq.
      destruct cc; cbn [x64_ref_cc_holds x64_cc_holds].
      - reflexivity.
      - reflexivity.
      - exact (Hcf Hready).
      - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity.
      - exact (Hzf Hready).
      - rewrite (Hzf Hready). reflexivity.
      - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity.
      - destruct Hready as [Hz Hc]. rewrite (Hzf Hz), (Hcf Hc). reflexivity. }
    constructor; ref_ctl_simpl;
      try assumption; try reflexivity;
      try (rewrite Hcc;
           destruct (x64_cc_holds cc hzf hcf);
           [reflexivity | rewrite Hip; reflexivity]);
      try (destruct (x64_cc_holds cc hzf hcf);
           cbn beta iota zeta; assumption).
  - (* xi_call *)
    unfold x64_ref_step_pre in Hpre.
    unfold ri_rsp, ri_limit, ri_rip in Hpre.
    cbn beta iota zeta in Hpre.
    destruct Hpre as [_ [Hsp Hret]].
    assert (Hret' : (N.of_nat (hip +
        List.length (x64_encode (xi_call rel))) < 2 ^ 64)%N).
    { rewrite <- Hip. exact Hret. }
    pose proof (x64_stack_mem_rep_push hstk rstk
      rrsp rlim (hip + List.length (x64_encode (xi_call rel)))
      Hstk Hsp Hret') as Hpush.
    constructor; ref_ctl_simpl; try assumption; try reflexivity.
    + rewrite Hip. exact Hpush.
  - (* xi_ret *)
    ref_ctl_simpl.
    destruct (Nat.eqb rrsp rlim) eqn:E.
    + apply Nat.eqb_eq in E.
      destruct hstk as [|ret rest] eqn:Hlst.
      * constructor; ref_ctl_simpl; try assumption; try reflexivity.
      * destruct Hstk as [HspEq Hfit Hload].
        cbn [List.length] in HspEq. lia.
    + destruct hstk as [|ret rest] eqn:Hlst.
      * destruct Hstk as [HspEq Hfit Hload].
        cbn [List.length] in HspEq.
        assert (Heq : rrsp = rlim) by lia.
        rewrite Heq, Nat.eqb_refl in E. discriminate E.
      * destruct (x64_stack_mem_rep_pop ret rest rstk rrsp rlim Hstk)
          as [Hrest Htop].
        constructor; ref_ctl_simpl; try assumption; try reflexivity.
        -- rewrite Htop, Nat2N.id. reflexivity.
  - (* xi_halt *)
    constructor; ref_ctl_simpl; try assumption; try reflexivity.
Qed.

(** ** Byte-fetched reference step and run equivalence *)

Definition x64_ref_decode_pre
    (bytes : list N) (r : X64RefState) : Prop :=
  match x64_decode (skipn (ri_rip r) bytes) with
  | Some (i, _) => x64_ref_step_pre i r
  | None => True
  end.

Definition x64_ref_step
    (bytes : list N) (r : X64RefState) : X64RefState :=
  if ri_halted r then r
  else
    match x64_decode (skipn (ri_rip r) bytes) with
    | Some (i, _) => x64_ref_step_instr i r
    | None => r
    end.

Theorem x64_ref_step_rel :
  forall bytes h r,
    X64RefRel h r ->
    x64_ref_decode_pre bytes r ->
    X64RefRel (x64_hw_step bytes h) (x64_ref_step bytes r).
Proof.
  intros bytes h r Hrel Hpre.
  pose proof Hrel as HrelKeep.
  destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk].
  unfold x64_hw_step, x64_ref_step.
  assert (Hh : hw_halted h = ri_halted r) by (symmetry; exact Hhalt).
  rewrite Hh.
  destruct (ri_halted r) eqn:Eh.
  - exact HrelKeep.
  - destruct (x64_decode (skipn (hw_ip h) bytes))
      as [[i rest]|] eqn:EdH.
    + assert (Hdec : x64_decode (skipn (ri_rip r) bytes) = Some (i, rest)).
      { rewrite Hip. exact EdH. }
      rewrite Hdec.
      apply x64_ref_step_instr_rel.
      * exact HrelKeep.
      * unfold x64_ref_decode_pre in Hpre. rewrite Hdec in Hpre. exact Hpre.
    + assert (Hnone : x64_decode (skipn (ri_rip r) bytes) = None).
      { rewrite Hip. exact EdH. }
      rewrite Hnone. exact HrelKeep.
Qed.

Fixpoint x64_ref_run
    (fuel : nat) (bytes : list N) (r : X64RefState) : X64RefState :=
  match fuel with
  | O => r
  | S f =>
      if ri_halted r then r
      else x64_ref_run f bytes (x64_ref_step bytes r)
  end.

Fixpoint x64_ref_run_pre
    (fuel : nat) (bytes : list N) (r : X64RefState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if ri_halted r then True
      else x64_ref_decode_pre bytes r /\
           x64_ref_run_pre f bytes (x64_ref_step bytes r)
  end.

Theorem x64_ref_run_rel :
  forall fuel bytes h r,
    X64RefRel h r ->
    x64_ref_run_pre fuel bytes r ->
    X64RefRel (x64_hw_run fuel bytes h)
              (x64_ref_run fuel bytes r).
Proof.
  induction fuel as [|f IH]; intros bytes h r Hrel Hpre.
  - cbn [x64_hw_run x64_ref_run]. exact Hrel.
  - pose proof Hrel as HrelKeep.
    destruct Hrel as [Hip Hhalt Heax Hecx Hrcw Hmem Hzf Hcf Hstk].
    cbn [x64_hw_run x64_ref_run].
    assert (Hh : hw_halted h = ri_halted r) by (symmetry; exact Hhalt).
    rewrite Hh.
    destruct (ri_halted r) eqn:E.
    + exact HrelKeep.
    + cbn [x64_ref_run_pre] in Hpre.
      rewrite E in Hpre. cbn iota in Hpre.
      destruct Hpre as [Hstep Htail].
      apply IH with (bytes := bytes).
      * apply x64_ref_step_rel; [exact HrelKeep | exact Hstep].
      * exact Htail.
Qed.

(** ** Boolean run-contract checker *)

Fixpoint x64_ref_run_ok_bool
    (fuel : nat) (bytes : list N) (r : X64RefState) : bool :=
  match fuel with
  | O => true
  | S f =>
      if ri_halted r then true
      else
        match x64_decode (skipn (ri_rip r) bytes) with
        | Some (i, _) =>
            x64_ref_step_pre_bool i r &&
            x64_ref_run_ok_bool f bytes (x64_ref_step bytes r)
        | None => x64_ref_run_ok_bool f bytes r
        end
  end.

Lemma x64_ref_run_ok_bool_sound :
  forall fuel bytes r,
    x64_ref_run_ok_bool fuel bytes r = true ->
    x64_ref_run_pre fuel bytes r.
Proof.
  induction fuel as [|f IH]; intros bytes r H.
  - cbn [x64_ref_run_ok_bool x64_ref_run_pre]. exact I.
  - cbn [x64_ref_run_ok_bool x64_ref_run_pre] in *.
    destruct (ri_halted r) eqn:Eh.
    + exact I.
    + cbn iota in *.
      destruct (x64_decode (skipn (ri_rip r) bytes))
        as [[i rest]|] eqn:Ed.
      * cbn iota in *.
        apply andb_true_iff in H. destruct H as [Hpre Hrec].
        split.
        -- unfold x64_ref_decode_pre. rewrite Ed.
           apply x64_ref_step_pre_bool_sound. exact Hpre.
        -- apply IH. exact Hrec.
      * cbn iota in *.
        split.
        -- unfold x64_ref_decode_pre. rewrite Ed. exact I.
        -- assert (Hstep : x64_ref_step bytes r = r).
           { unfold x64_ref_step. rewrite Eh. cbn iota. rewrite Ed. reflexivity. }
           rewrite Hstep. apply IH. exact H.
Qed.

(** ** Initial reference state *)

Definition x64_ref_init : X64RefState :=
  {| ri_mem := fun _ : N => 0%N;
     ri_rax := 0%N;
     ri_rcx := 0%N;
     ri_zf := false;
     ri_cf := false;
     ri_zf_known := true;
     ri_cf_known := true;
     ri_rip := 0;
     ri_rsp := 64;
     ri_limit := 64;
     ri_stack := repeat 0%N 64;
     ri_halted := false |}.

Lemma x64_ref_init_rel :
  X64RefRel x64_hw_init x64_ref_init.
Proof.
  constructor.
  - reflexivity.
  - reflexivity.
  - vm_compute. reflexivity.
  - vm_compute. reflexivity.
  - vm_compute. reflexivity.
  - reflexivity.
  - intros _. reflexivity.
  - intros _. reflexivity.
  - apply x64_stack_mem_rep_empty.
    + reflexivity.
    + vm_compute. exact (le_n 64).
Qed.

(** ** Concrete reference run: call and return *)

Definition x64_ref_hw_call_final : X64RefState :=
  x64_ref_run 5 hw_call_bytes x64_ref_init.

Lemma x64_ref_hw_call_ok_bool :
  x64_ref_run_ok_bool 5 hw_call_bytes x64_ref_init = true.
Proof. vm_compute. reflexivity. Qed.

Theorem x64_ref_hw_call_run_rel :
  X64RefRel hw_call_final x64_ref_hw_call_final /\
  ri_rip x64_ref_hw_call_final = 10 /\
  ri_rsp x64_ref_hw_call_final = 64 /\
  ri_halted x64_ref_hw_call_final = true /\
  N.land (ri_rax x64_ref_hw_call_final) word_mask32 = 7%N /\
  N.land (ri_rcx x64_ref_hw_call_final) word_mask32 = 3%N /\
  read64_le (ri_stack x64_ref_hw_call_final) 56 = 10%N.
Proof.
  split.
  { unfold x64_ref_hw_call_final.
    apply x64_ref_run_rel.
    - exact x64_ref_init_rel.
    - apply x64_ref_run_ok_bool_sound.
      exact x64_ref_hw_call_ok_bool. }
  vm_compute. repeat split; reflexivity.
Qed.

Print Assumptions x64_ref_cc_holds_eq.
Print Assumptions x64_ref_cc_ready_bool_sound.
Print Assumptions x64_ref_cc_holds_agree.
Print Assumptions x64_ref_step_pre_bool_sound.
Print Assumptions x64_ref_step_instr_rel.
Print Assumptions x64_ref_step_rel.
Print Assumptions x64_ref_run_rel.
Print Assumptions x64_ref_run_ok_bool_sound.
Print Assumptions x64_ref_init_rel.
Print Assumptions x64_ref_hw_call_ok_bool.
Print Assumptions x64_ref_hw_call_run_rel.
