(** * Full-state byte-level execution through PUTC

    Extends the payload-memory semantics with the guest program counter,
    halted bit and output buffer.  [Z64FullRep] relates an
    [X64FullState] to a literal [LPState] by the payload-memory relation
    [Z64MemRep] together with equal PC, halted flag and output string.
    [x64_full_step] executes the byte-level block for each non-control
    literal instruction, updates the PC, and for [PUTC] appends the
    low output byte from the x86 block execution.

    The theorem [x64_full_step_refines] proves that every non-control
    literal instruction (the seven register blocks, [LD], [ST] and
    [PUTC]) preserves [Z64FullRep].  Control-flow blocks remain outside
    this module. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem.

Open Scope nat_scope.

(** ** Non-memory instruction side conditions and data framing *)

Definition x64_lim32 : nat := 2 ^ 32.
Lemma x64_lim32_eq : x64_lim32 = 2 ^ 32.
Proof. unfold x64_lim32. reflexivity. Qed.
Opaque x64_lim32.

Definition x64_nonmem_ok (ins : InstrP) : Prop :=
  match ins with
  | pMOVI d imm => d < 16 /\ imm < x64_lim32
  | pCMP a b => a < 16 /\ b < 16
  | pSHL d a imm => d < 16 /\ a < 16
  | pSHR d a imm => d < 16 /\ a < 16
  | pADD d a b => d < 16 /\ a < 16 /\ b < 16
  | pSUB d a b => d < 16 /\ a < 16 /\ b < 16
  | pBOOL tbl d a b =>
      tbl = 8 /\ d < 16 /\ a < 16 /\ b < 16
  | pPUTC d => d < 16
  | _ => False
  end.

Lemma x64_data_neq_slot :
  forall d a, d < 16 -> x64_data_addr a <> x64_slot d.
Proof.
  intros d a Hd H. apply (x64_slot_neq_data d a Hd). symmetry. exact H.
Qed.

Lemma x64_block_nonmem_frame :
  forall ins s a,
    x64_nonmem_ok ins ->
    z_mem (x64_block_exec ins s) (x64_data_addr a) =
    z_mem s (x64_data_addr a).
Proof.
  intros ins s a Hok.
  destruct ins as [a0 b0 | p t | d a0 imm | d a0 imm | d a0 b0 | d a0 b0
                 | d a0 imm | d a0 imm | d imm | tbl d a0 b0 | d | t | | p |];
    simpl in Hok; try contradiction.
  - (* pCMP *)
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf]. reflexivity.
  - (* pSHL *) destruct Hok as [Hd Ha].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pSHR *) destruct Hok as [Hd Ha].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pADD *) destruct Hok as [Hd [Ha Hb]].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pSUB *) destruct Hok as [Hd [Ha Hb]].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pMOVI *) destruct Hok as [Hd Himm].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pBOOL *) destruct Hok as [Htbl [Hd [Ha Hb]]].
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf].
    rewrite (x64_put_neq _ (x64_slot d) _ (x64_data_addr a)
      (x64_data_neq_slot d a Hd)). reflexivity.
  - (* pPUTC *)
    cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
         z_mem z_eax z_ecx z_zf z_cf]. reflexivity.
Qed.

Lemma Z64MemRep_after_nonmem :
  forall tn L s ins,
    Z64MemRep tn L s ->
    x64_nonmem_ok ins ->
    Z64Rep (lp_reg (lp_execN tn L ins)) (lp_k (lp_execN tn L ins))
      (x64_block_exec ins s) ->
    Z64MemRep tn (lp_execN tn L ins) (x64_block_exec ins s).
Proof.
  intros tn L s ins Hmem Hok HregNew.
  destruct Hmem as [Hzreg Hzdata].
  constructor.
  - exact HregNew.
  - intros a.
    rewrite (x64_block_nonmem_frame ins s a Hok).
    destruct ins; simpl in Hok; try contradiction;
      cbn [lp_execN lp_mem]; apply Hzdata.
Qed.

(** ** Full execution state *)

Record X64FullState := {
  f_exec : X64ExecState;
  f_pc : nat;
  f_halted : bool;
  f_out : string
}.

Record Z64FullRep (tn : nat) (L : LPState) (s : X64FullState) : Prop := {
  fz_mem : Z64MemRep tn L (f_exec s);
  fz_pc : f_pc s = lp_pc L;
  fz_halted : f_halted s = lp_halted L;
  fz_out : f_out s = lp_out L
}.

Definition x64_full_side (tn : nat) (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pMOVI d imm => d < 16 /\ imm < x64_lim32
  | pCMP a b => a < 16 /\ b < 16
  | pSHL d a imm => d < 16 /\ a < 16
  | pSHR d a imm => d < 16 /\ a < 16
  | pADD d a b => d < 16 /\ a < 16 /\ b < 16
  | pSUB d a b => d < 16 /\ a < 16 /\ b < 16
  | pLD d a imm =>
      d < 16 /\ a < 16 /\
      N.to_nat (lget_regN (lp_reg L) a) + imm < x64_lim32
  | pST d a imm =>
      d < 16 /\ a < 16 /\
      N.to_nat (lget_regN (lp_reg L) a) + imm < image_len_of tn /\
      N.to_nat (lget_regN (lp_reg L) a) + imm < x64_lim32 /\
      MemP_wfN tn (lp_mem L)
  | pBOOL tbl d a b =>
      tbl = 8 /\ d < 16 /\ a < 16 /\ b < 16
  | pPUTC d => d < 16
  | _ => False
  end.

Definition x64_full_step (ins : InstrP) (s : X64FullState) : X64FullState :=
  match ins with
  | pPUTC d =>
      let e := x64_block_exec (pPUTC d) (f_exec s) in
      {| f_exec := e;
         f_pc := S (f_pc s);
         f_halted := f_halted s;
         f_out := append (f_out s)
           (String (Ascii.ascii_of_nat
             (N.to_nat (N.land (z_eax e) 255%N))) EmptyString) |}
  | _ =>
      {| f_exec := x64_block_exec ins (f_exec s);
         f_pc := S (f_pc s);
         f_halted := f_halted s;
         f_out := f_out s |}
  end.

Definition x64_advance_ins (ins : InstrP) : Prop :=
  match ins with
  | pMOVI _ _ | pCMP _ _ | pSHL _ _ _ | pSHR _ _ _
  | pADD _ _ _ | pSUB _ _ _ | pLD _ _ _ | pST _ _ _
  | pBOOL _ _ _ _ => True
  | _ => False
  end.

Lemma Z64FullRep_of_advance_step :
  forall tn L s ins,
    x64_advance_ins ins ->
    Z64MemRep tn (lp_execN tn L ins) (f_exec (x64_full_step ins s)) ->
    Z64FullRep tn L s ->
    Z64FullRep tn (lp_execN tn L ins) (x64_full_step ins s).
Proof.
  intros tn L s ins Hadv HmemNew Hrep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  destruct ins; simpl in Hadv; try contradiction;
    constructor; try exact HmemNew;
    try (cbn [x64_full_step lp_execN lp_pc]; rewrite Hpc; reflexivity);
    try (cbn [x64_full_step lp_execN lp_halted]; rewrite Hhalt; reflexivity);
    cbn [x64_full_step lp_execN lp_out]; rewrite Hout; reflexivity.
Qed.

Lemma x64_full_step_refines :
  forall tn L s ins,
    Z64FullRep tn L s ->
    x64_full_side tn L ins ->
    Z64FullRep tn (lp_execN tn L ins) (x64_full_step ins s).
Proof.
  intros tn L s ins Hrep Hside.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  pose proof Hmem as HmemOld.
  destruct Hmem as [Hzreg Hzdata].
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    simpl in Hside; try contradiction.
  - (* pCMP *) destruct Hside as [Ha Hb].
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pCMP a b)))
        (lp_k (lp_execN tn L (pCMP a b)))
        (x64_block_exec (pCMP a b) (f_exec s)))
      by (apply (x64_exec_CMP tn L (f_exec s) a b); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pCMP a b))
        (x64_block_exec (pCMP a b) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pCMP a b));
        [constructor; assumption | change (a < 16 /\ b < 16); split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pCMP a b)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pSHL *) destruct Hside as [Hd Ha].
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pSHL d a imm)))
        (lp_k (lp_execN tn L (pSHL d a imm)))
        (x64_block_exec (pSHL d a imm) (f_exec s)))
      by (apply (x64_exec_SHL tn L (f_exec s) d a imm); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pSHL d a imm))
        (x64_block_exec (pSHL d a imm) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pSHL d a imm));
        [constructor; assumption | change (d < 16 /\ a < 16); split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pSHL d a imm)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pSHR *) destruct Hside as [Hd Ha].
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pSHR d a imm)))
        (lp_k (lp_execN tn L (pSHR d a imm)))
        (x64_block_exec (pSHR d a imm) (f_exec s)))
      by (apply (x64_exec_SHR tn L (f_exec s) d a imm); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pSHR d a imm))
        (x64_block_exec (pSHR d a imm) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pSHR d a imm));
        [constructor; assumption | change (d < 16 /\ a < 16); split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pSHR d a imm)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pADD *) destruct Hside as [Hd [Ha Hb]].
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pADD d a b)))
        (lp_k (lp_execN tn L (pADD d a b)))
        (x64_block_exec (pADD d a b) (f_exec s)))
      by (apply (x64_exec_ADD tn L (f_exec s) d a b); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pADD d a b))
        (x64_block_exec (pADD d a b) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pADD d a b));
        [constructor; assumption | change (d < 16 /\ a < 16 /\ b < 16); repeat split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pADD d a b)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pSUB *) destruct Hside as [Hd [Ha Hb]].
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pSUB d a b)))
        (lp_k (lp_execN tn L (pSUB d a b)))
        (x64_block_exec (pSUB d a b) (f_exec s)))
      by (apply (x64_exec_SUB tn L (f_exec s) d a b); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pSUB d a b))
        (x64_block_exec (pSUB d a b) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pSUB d a b));
        [constructor; assumption | change (d < 16 /\ a < 16 /\ b < 16); repeat split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pSUB d a b)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pLD *) destruct Hside as [Hd [Ha Haddr]].
    assert (Haddr32 := Haddr). rewrite x64_lim32_eq in Haddr32.
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pLD d a imm))
        (x64_block_exec (pLD d a imm) (f_exec s))).
    { apply (x64_exec_LD tn L (f_exec s) d a imm);
        [constructor; assumption | assumption | assumption | exact Haddr32]. }
    apply (Z64FullRep_of_advance_step tn L s (pLD d a imm)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pST *) destruct Hside as [Hd [Ha [Hlen [Haddr Hwf]]]].
    assert (Haddr32 := Haddr). rewrite x64_lim32_eq in Haddr32.
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pST d a imm))
        (x64_block_exec (pST d a imm) (f_exec s))).
    { apply (x64_exec_ST tn L (f_exec s) d a imm);
        [constructor; assumption | exact Hwf | exact Hd | exact Ha
        | exact Hlen | exact Haddr32]. }
    apply (Z64FullRep_of_advance_step tn L s (pST d a imm)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pMOVI *) destruct Hside as [Hd Himm].
    assert (Himm32 := Himm). rewrite x64_lim32_eq in Himm32.
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pMOVI d imm)))
        (lp_k (lp_execN tn L (pMOVI d imm)))
        (x64_block_exec (pMOVI d imm) (f_exec s)))
      by (apply (x64_exec_MOVI tn L (f_exec s) d imm);
          [exact Hzreg | exact Hd | exact Himm32]).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pMOVI d imm))
        (x64_block_exec (pMOVI d imm) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pMOVI d imm));
        [constructor; assumption | change (d < 16 /\ imm < x64_lim32); split; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pMOVI d imm)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pBOOL *) destruct Hside as [Htbl [Hd [Ha Hb]]].
    subst tbl.
    assert (HregNew : Z64Rep (lp_reg (lp_execN tn L (pBOOL 8 d a b)))
        (lp_k (lp_execN tn L (pBOOL 8 d a b)))
        (x64_block_exec (pBOOL 8 d a b) (f_exec s)))
      by (apply (x64_exec_BOOL8 tn L (f_exec s) d a b); assumption).
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pBOOL 8 d a b))
        (x64_block_exec (pBOOL 8 d a b) (f_exec s))).
    { apply (Z64MemRep_after_nonmem tn L (f_exec s) (pBOOL 8 d a b));
        [constructor; assumption | change (8 = 8 /\ d < 16 /\ a < 16 /\ b < 16); repeat split; try reflexivity; assumption | exact HregNew]. }
    apply (Z64FullRep_of_advance_step tn L s (pBOOL 8 d a b)).
    + simpl; exact I.
    + exact HmemNew.
    + constructor; assumption.
  - (* pPUTC *) rename Hside into Hd.
    assert (Hload : z_eax (x64_block_exec (pPUTC d) (f_exec s)) =
        lget_regN (lp_reg L) d).
    { cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
           z_mem z_eax z_ecx z_zf z_cf].
      change (mod32N (z_mem (f_exec s) (x64_slot d)) =
        lget_regN (lp_reg L) d).
      apply (x64_slot_load (lp_reg L) (lp_k L) (f_exec s) d Hzreg Hd). }
    assert (HmemNew : Z64MemRep tn (lp_execN tn L (pPUTC d))
        (x64_block_exec (pPUTC d) (f_exec s))).
    { constructor.
      - change (Z64Rep (lp_reg L) (lp_k L)
          (x64_block_exec (pPUTC d) (f_exec s))).
        destruct Hzreg as [Hlen Hbound Hslot Hk].
        constructor.
        + exact Hlen.
        + exact Hbound.
        + intros r Hr.
          cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
               z_mem z_eax z_ecx z_zf z_cf].
          apply Hslot. exact Hr.
        + cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
               z_mem z_eax z_ecx z_zf z_cf].
          exact Hk.
      - intros a.
        change (z_mem (x64_block_exec (pPUTC d) (f_exec s))
            (x64_data_addr a) =
          word_payload (mem_getN tn (lp_mem L) a)).
        cbn [x64_block_exec x64_block x64_exec_list x64_exec_instr
             z_mem z_eax z_ecx z_zf z_cf].
        apply Hzdata. }
    assert (Hfull : Z64FullRep tn (lp_execN tn L (pPUTC d))
        (x64_full_step (pPUTC d) s)).
    { unfold x64_full_step. fold (x64_block_exec (pPUTC d) (f_exec s)).
      constructor.
      - exact HmemNew.
      - cbn [f_pc lp_execN lp_pc]. rewrite Hpc. reflexivity.
      - cbn [f_halted lp_execN lp_halted]. rewrite Hhalt. reflexivity.
      - cbn [f_out lp_execN lp_out]. rewrite Hout, Hload. reflexivity. }
    exact Hfull.
Qed.

Print Assumptions x64_block_nonmem_frame.
Print Assumptions Z64MemRep_after_nonmem.
Print Assumptions Z64FullRep_of_advance_step.
Print Assumptions x64_full_step_refines.
