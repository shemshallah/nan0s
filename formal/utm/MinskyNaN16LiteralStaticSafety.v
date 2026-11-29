(** * Static instruction safety for the fixture program

    [lp_run_safe] checks fixed fields (register indices, immediates,
    jump/call targets) and data-dependent fields (addresses, overflow,
    flags).  This module closes the fixed half once for the whole
    program: every instruction in [fixture_prog_full] satisfies the
    static bounds, independent of the loaded tape window. *)

From Coq Require Import List Arith Bool Lia NArith String.
Import ListNotations.
Open Scope nat_scope.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralBridge
  MinskyNaN16LiteralStepBridge MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralLoader.

Definition two16_nat : nat := 2 ^ 16.
Definition two32_nat : nat := 2 ^ 32.

Lemma two16_le_two32 : two16_nat <= two32_nat.
Proof. unfold two16_nat, two32_nat. apply Nat.pow_le_mono_r; lia. Qed.

Definition instr_static_ok (ins : InstrP) : bool :=
  match ins with
  | pCMP a b => (a <? 16) && (b <? 16)
  | pJMP p target => target <? 99
  | pSHL d a imm =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (imm <? 32)
  | pSHR d a imm =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (imm <? 32)
  | pADD d a b =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (b <? 16)
  | pSUB d a b =>
      (d <? 16) && negb (d =? 15) && (a <? 16) && (b <? 16)
  | pLD d a imm => (d <? 16) && (a <? 16)
  | pST d a imm => (d <? 16) && (a <? 16)
  | pMOVI d imm =>
      (d <? 16) && negb (d =? 15) && (imm <? two16_nat)
  | pBOOL tbl d a b =>
      (tbl =? 8) && (d <? 16) && negb (d =? 15) && (a <? 16) && (b <? 16)
  | pPUTC d => d <? 16
  | pCALL target => target <? 99
  | pRET => true
  | pRETP p => true
  | pHALT => true
  end.

Definition LPInstrStatic (ins : InstrP) : Prop :=
  match ins with
  | pCMP a b => a < 16 /\ b < 16
  | pJMP p target => target < 99
  | pSHL d a imm => d < 16 /\ d <> 15 /\ a < 16 /\ imm < 32
  | pSHR d a imm => d < 16 /\ d <> 15 /\ a < 16 /\ imm < 32
  | pADD d a b => d < 16 /\ d <> 15 /\ a < 16 /\ b < 16
  | pSUB d a b => d < 16 /\ d <> 15 /\ a < 16 /\ b < 16
  | pLD d a imm => d < 16 /\ a < 16
  | pST d a imm => d < 16 /\ a < 16
  | pMOVI d imm => d < 16 /\ d <> 15 /\ imm < two32_nat
  | pBOOL tbl d a b =>
      tbl = 8 /\ d < 16 /\ d <> 15 /\ a < 16 /\ b < 16
  | pPUTC d => d < 16
  | pCALL target => target < 99
  | pRET => True
  | pRETP p => True
  | pHALT => True
  end.

Ltac solve_static H :=
  repeat rewrite andb_true_iff in H;
  repeat match goal with H0 : _ /\ _ |- _ => destruct H0 end;
  repeat match goal with
  | H0 : Nat.ltb ?a ?b = true |- _ => apply Nat.ltb_lt in H0
  | H0 : Nat.eqb ?a ?b = true |- _ => apply Nat.eqb_eq in H0
  | H0 : negb (Nat.eqb ?a ?b) = true |- _ =>
      apply negb_true_iff in H0; apply Nat.eqb_neq in H0
  end;
  repeat split; try assumption; try exact I;
  repeat match goal with
  | H0 : ?a < two16_nat |- ?a < two32_nat =>
      apply Nat.lt_le_trans with two16_nat;
      [exact H0 | apply two16_le_two32]
  end.

Lemma static_cmp : forall a b,
  instr_static_ok (pCMP a b) = true -> LPInstrStatic (pCMP a b).
Proof. intros a b H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_jmp : forall p target,
  instr_static_ok (pJMP p target) = true -> LPInstrStatic (pJMP p target).
Proof. intros p target H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_shl : forall d a imm,
  instr_static_ok (pSHL d a imm) = true -> LPInstrStatic (pSHL d a imm).
Proof. intros d a imm H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_shr : forall d a imm,
  instr_static_ok (pSHR d a imm) = true -> LPInstrStatic (pSHR d a imm).
Proof. intros d a imm H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_add : forall d a b,
  instr_static_ok (pADD d a b) = true -> LPInstrStatic (pADD d a b).
Proof. intros d a b H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_sub : forall d a b,
  instr_static_ok (pSUB d a b) = true -> LPInstrStatic (pSUB d a b).
Proof. intros d a b H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_ld : forall d a imm,
  instr_static_ok (pLD d a imm) = true -> LPInstrStatic (pLD d a imm).
Proof. intros d a imm H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_st : forall d a imm,
  instr_static_ok (pST d a imm) = true -> LPInstrStatic (pST d a imm).
Proof. intros d a imm H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_movi : forall d imm,
  instr_static_ok (pMOVI d imm) = true -> LPInstrStatic (pMOVI d imm).
Proof. intros d imm H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_bool : forall tbl d a b,
  instr_static_ok (pBOOL tbl d a b) = true -> LPInstrStatic (pBOOL tbl d a b).
Proof. intros tbl d a b H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_putc : forall d,
  instr_static_ok (pPUTC d) = true -> LPInstrStatic (pPUTC d).
Proof. intros d H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_call : forall target,
  instr_static_ok (pCALL target) = true -> LPInstrStatic (pCALL target).
Proof. intros target H. unfold instr_static_ok in H. unfold LPInstrStatic. solve_static H. Qed.

Lemma static_ret : instr_static_ok pRET = true -> LPInstrStatic pRET.
Proof. intros H. unfold LPInstrStatic. exact I. Qed.

Lemma static_retp : forall p,
  instr_static_ok (pRETP p) = true -> LPInstrStatic (pRETP p).
Proof. intros p H. unfold LPInstrStatic. exact I. Qed.

Lemma static_halt : instr_static_ok pHALT = true -> LPInstrStatic pHALT.
Proof. intros H. unfold LPInstrStatic. exact I. Qed.

Lemma instr_static_ok_sound :
  forall ins, instr_static_ok ins = true -> LPInstrStatic ins.
Proof.
  intros ins. destruct ins.
  - apply static_cmp.
  - apply static_jmp.
  - apply static_shl.
  - apply static_shr.
  - apply static_add.
  - apply static_sub.
  - apply static_ld.
  - apply static_st.
  - apply static_movi.
  - apply static_bool.
  - apply static_putc.
  - apply static_call.
  - apply static_ret.
  - apply static_retp.
  - apply static_halt.
Qed.

Definition fixture_static_ok : bool :=
  forallb instr_static_ok fixture_prog_full.

Lemma fixture_static_ok_true : fixture_static_ok = true.
Proof. vm_compute. reflexivity. Qed.

Lemma forallb_static_nth :
  forall (l : list InstrP) pc,
    forallb instr_static_ok l = true ->
    forall ins, nth_error l pc = Some ins -> instr_static_ok ins = true.
Proof.
  induction l as [|x xs IH]; intros pc H ins Hnth.
  - destruct pc; simpl in Hnth; discriminate.
  - simpl in H. apply andb_true_iff in H. destruct H as [Hx Hxs].
    destruct pc as [|pc].
    + simpl in Hnth. injection Hnth as ->. exact Hx.
    + simpl in Hnth. eapply IH; [exact Hxs | exact Hnth].
Qed.

Theorem fixture_instructions_static :
  forall pc ins,
    nth_error fixture_prog_full pc = Some ins ->
    LPInstrStatic ins.
Proof.
  intros pc ins Hnth.
  apply instr_static_ok_sound.
  eapply forallb_static_nth.
  - exact fixture_static_ok_true.
  - exact Hnth.
Qed.

Print Assumptions fixture_instructions_static.

(** ** One dynamic step

    The side condition is proved on an abstract state, so no tactic
    reduces the symbolic loaded tape. *)

Lemma LPInstrSide_movi :
  forall L d imm,
    d < 16 -> d <> 15 -> imm < 2 ^ 32 ->
    LPInstrSide L (pMOVI d imm).
Proof.
  intros L d imm Hd Hd15 Himm.
  unfold LPInstrSide. repeat split; assumption.
Qed.

Lemma lp_run_safe_one_step :
  forall L prog ins,
    lp_halted L = false ->
    decode_word_p (mem_get (lp_mem L) (lp_pc L)) = Some ins ->
    nth_error prog (lp_pc L) = Some ins ->
    LPInstrSide L ins ->
    lp_run_safe 1 L prog.
Proof.
  intros L prog ins Hh Hd Hn Hs.
  cbn [lp_run_safe].
  rewrite Hh, Hd.
  cbn.
  split; [exact Hn | split; [exact Hs | exact I]].
Qed.

Lemma lp_run_safe_one :
  forall c K,
    lp_run_safe 1 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  eapply lp_run_safe_one_step.
  - reflexivity.
  - assert (Hpc0 : lp_pc (lp_load_window c K) = 0) by reflexivity.
    rewrite Hpc0.
    rewrite lp_load_window_decode by lia.
    reflexivity.
  - assert (Hpc0 : lp_pc (lp_load_window c K) = 0) by reflexivity.
    rewrite Hpc0. reflexivity.
  - apply LPInstrSide_movi; [lia | lia | exact one_lt_two32].
Qed.

Print Assumptions lp_run_safe_one.

(** ** Composition and the second startup step *)

Lemma lp_run_safe_S :
  forall fuel L prog ins,
    lp_halted L = false ->
    decode_word_p (mem_get (lp_mem L) (lp_pc L)) = Some ins ->
    nth_error prog (lp_pc L) = Some ins ->
    LPInstrSide L ins ->
    lp_run_safe fuel (lp_exec L ins) prog ->
    lp_run_safe (S fuel) L prog.
Proof.
  intros fuel L prog ins Hh Hd Hn Hs Hrec.
  cbn [lp_run_safe].
  rewrite Hh, Hd.
  cbn.
  split; [exact Hn | split; [exact Hs | exact Hrec]].
Qed.

Lemma loaded_pc0 :
  forall c K, lp_pc (lp_load_window c K) = 0.
Proof. reflexivity. Qed.

Lemma loaded_decode0 :
  forall c K,
    decode_word_p (mem_get (lp_mem (lp_load_window c K)) 0) =
    Some (pMOVI 13 1).
Proof.
  intros. rewrite lp_load_window_decode by lia. reflexivity.
Qed.

Lemma after_movi_pc1 :
  forall c K,
    lp_pc (lp_exec (lp_load_window c K) (pMOVI 13 1)) = 1.
Proof. reflexivity. Qed.

Lemma after_movi_mem :
  forall c K,
    lp_mem (lp_exec (lp_load_window c K) (pMOVI 13 1)) =
    lp_mem (lp_load_window c K).
Proof. reflexivity. Qed.

Lemma after_movi_decode1 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec (lp_load_window c K) (pMOVI 13 1)))
        (lp_pc (lp_exec (lp_load_window c K) (pMOVI 13 1)))) =
    Some (pMOVI 1 5).
Proof.
  intros.
  rewrite after_movi_pc1, after_movi_mem.
  rewrite lp_load_window_decode by lia.
  reflexivity.
Qed.

Lemma lp_run_safe_two :
  forall c K,
    lp_run_safe 2 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (loaded_pc0 c K). exact (loaded_decode0 c K).
  - rewrite (loaded_pc0 c K). reflexivity.
  - apply LPInstrSide_movi; [lia | lia | exact one_lt_two32].
  - eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_movi_decode1 c K).
    + rewrite (after_movi_pc1 c K). reflexivity.
    + apply LPInstrSide_movi;
        [lia | lia | pose proof le_256_two32; lia].
Qed.

Print Assumptions lp_run_safe_two.

(** ** The first store step *)

Lemma lget_reg_lset_word_neq :
  forall (r : list N) i v j,
    j <> i ->
    lget_reg (lset_word r i v) j = lget_reg r j.
Proof.
  intros. unfold lget_reg.
  rewrite lget_regN_lset_word_neq by exact H.
  reflexivity.
Qed.

Lemma lp_run_safe_three :
  forall c K,
    lp_run_safe 3 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 2) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (loaded_pc0 c K). exact (loaded_decode0 c K).
  - rewrite (loaded_pc0 c K). reflexivity.
  - apply LPInstrSide_movi; [lia | lia | exact one_lt_two32].
  - change (lp_run_safe (S 1)
      (lp_exec (lp_load_window c K) (pMOVI 13 1)) fixture_prog_full).
    eapply lp_run_safe_S.
    + reflexivity.
    + exact (after_movi_decode1 c K).
    + rewrite (after_movi_pc1 c K). reflexivity.
    + apply LPInstrSide_movi;
        [lia | lia | pose proof le_256_two32; lia].
    + change (lp_run_safe (S 0)
        (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                 (pMOVI 1 5)) fixture_prog_full).
      eapply lp_run_safe_S.
      * reflexivity.
      * assert (Hpc2 :
          lp_pc (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                         (pMOVI 1 5)) = 2) by reflexivity.
        assert (Hmem2 :
          lp_mem (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5)) =
          lp_mem (lp_load_window c K)) by reflexivity.
        rewrite Hpc2, Hmem2.
        rewrite lp_load_window_decode by lia.
        reflexivity.
      * assert (Hpc2 :
          lp_pc (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                         (pMOVI 1 5)) = 2) by reflexivity.
        rewrite Hpc2. reflexivity.
      * change (1 < 16 /\ 0 < 16 /\
                lget_reg
                  (lp_reg (lp_exec
                    (lp_exec (lp_load_window c K) (pMOVI 13 1))
                    (pMOVI 1 5))) 0 + 100 < 4366).
        split; [lia | split; [lia |]].
        assert (Hreg :
          lget_reg
            (lp_reg (lp_exec
              (lp_exec (lp_load_window c K) (pMOVI 13 1))
              (pMOVI 1 5))) 0 = 0).
        { change (lget_reg
            (lset_word (lset_word regs0 13 (N.of_nat 1))
                       1 (N.of_nat 5)) 0 = 0).
          rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
          rewrite (lget_reg_lset_word_neq _ 13 _ 0) by lia.
          unfold lget_reg. rewrite lget_regN_regs0. reflexivity. }
        rewrite Hreg. lia.
      * cbn. exact I.
Qed.

Print Assumptions lp_run_safe_three.

(** ** Code preservation for out-of-window stores *)

Lemma mem_get_mem_set_code :
  forall (m : MemP) a v pc,
    MemP_wf m -> a < 4366 -> pc < 99 -> pc <> a ->
    mem_get (mem_set m a v) pc = mem_get m pc.
Proof.
  intros. apply mem_get_mem_set_neq_all; auto; lia.
Qed.

Lemma lp_exec_code_preserved :
  forall L ins pc,
    MemP_wf (lp_mem L) ->
    pc < 99 ->
    (forall d a imm,
       ins = pST d a imm ->
       99 <= lget_reg (lp_reg L) a + imm /\
       lget_reg (lp_reg L) a + imm < 4366) ->
    mem_get (lp_mem (lp_exec L ins)) pc = mem_get (lp_mem L) pc.
Proof.
  intros L ins pc Hwf Hpc Hst.
  destruct ins; cbn; try reflexivity.
  specialize (Hst d a imm eq_refl).
  destruct Hst as (Hlo & Hhi).
  apply mem_get_mem_set_code.
  - exact Hwf.
  - exact Hhi.
  - exact Hpc.
  - lia.
Qed.

Print Assumptions lp_exec_code_preserved.

(** ** Post-store decoding

    After the first store to address 100, the code block is unchanged
    and the next instruction still decodes. *)

Lemma after_two_movi_pc2 :
  forall c K,
    lp_pc (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                   (pMOVI 1 5)) = 2.
Proof. reflexivity. Qed.

Lemma after_two_movi_mem :
  forall c K,
    lp_mem (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                    (pMOVI 1 5)) =
    lp_mem (lp_load_window c K).
Proof. reflexivity. Qed.

Lemma after_two_movi_reg0 :
  forall c K,
    lget_reg
      (lp_reg (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                       (pMOVI 1 5))) 0 = 0.
Proof.
  intros.
  change (lget_reg
    (lset_word (lset_word regs0 13 (N.of_nat 1))
               1 (N.of_nat 5)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  rewrite (lget_reg_lset_word_neq _ 13 _ 0) by lia.
  unfold lget_reg. rewrite lget_regN_regs0. reflexivity.
Qed.

Lemma after_st_pc3 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
               (pMOVI 1 5))
      (pST 1 0 100)) = 3.
Proof. reflexivity. Qed.

Lemma after_st_decode3 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                   (pMOVI 1 5))
          (pST 1 0 100)))
        (lp_pc (lp_exec
          (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                   (pMOVI 1 5))
          (pST 1 0 100)))) =
    Some (pMOVI 1 166).
Proof.
  intros.
  rewrite (after_st_pc3 c K).
  assert (Hcode :
    mem_get
      (lp_mem (lp_exec
        (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                 (pMOVI 1 5))
        (pST 1 0 100))) 3 =
    mem_get
      (lp_mem (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                       (pMOVI 1 5))) 3).
  { eapply (lp_exec_code_preserved
      (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1)) (pMOVI 1 5))
      (pST 1 0 100) 3).
    - rewrite (after_two_movi_mem c K). apply MemP_wf_lp_load_tape.
    - lia.
    - intros d a imm Heq. inversion Heq; subst.
      split; rewrite (after_two_movi_reg0 c K); lia. }
  rewrite Hcode.
  rewrite (after_two_movi_mem c K).
  rewrite lp_load_window_decode by lia.
  reflexivity.
Qed.

Print Assumptions after_st_decode3.

Lemma lp_run_safe_four :
  forall c K,
    lp_run_safe 4 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (S 3) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_S.
  - reflexivity.
  - rewrite (loaded_pc0 c K). exact (loaded_decode0 c K).
  - rewrite (loaded_pc0 c K). reflexivity.
  - apply LPInstrSide_movi; [lia | lia | exact one_lt_two32].
  - change (lp_run_safe (S 2)
      (lp_exec (lp_load_window c K) (pMOVI 13 1)) fixture_prog_full).
    eapply lp_run_safe_S.
    + reflexivity.
    + exact (after_movi_decode1 c K).
    + rewrite (after_movi_pc1 c K). reflexivity.
    + apply LPInstrSide_movi;
        [lia | lia | pose proof le_256_two32; lia].
    + change (lp_run_safe (S 1)
        (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                 (pMOVI 1 5)) fixture_prog_full).
      eapply lp_run_safe_S.
      * reflexivity.
      * assert (Hpc2 :
          lp_pc (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                         (pMOVI 1 5)) = 2) by reflexivity.
        assert (Hmem2 :
          lp_mem (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5)) =
          lp_mem (lp_load_window c K)) by reflexivity.
        rewrite Hpc2, Hmem2.
        rewrite lp_load_window_decode by lia.
        reflexivity.
      * assert (Hpc2 :
          lp_pc (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                         (pMOVI 1 5)) = 2) by reflexivity.
        rewrite Hpc2. reflexivity.
      * change (1 < 16 /\ 0 < 16 /\
                lget_reg
                  (lp_reg (lp_exec
                    (lp_exec (lp_load_window c K) (pMOVI 13 1))
                    (pMOVI 1 5))) 0 + 100 < 4366).
        split; [lia | split; [lia |]].
        assert (Hreg :
          lget_reg
            (lp_reg (lp_exec
              (lp_exec (lp_load_window c K) (pMOVI 13 1))
              (pMOVI 1 5))) 0 = 0).
        { change (lget_reg
            (lset_word (lset_word regs0 13 (N.of_nat 1))
                       1 (N.of_nat 5)) 0 = 0).
          rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
          rewrite (lget_reg_lset_word_neq _ 13 _ 0) by lia.
          unfold lget_reg. rewrite lget_regN_regs0. reflexivity. }
        rewrite Hreg. lia.
      * change (lp_run_safe (S 0)
          (lp_exec
            (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                     (pMOVI 1 5))
            (pST 1 0 100)) fixture_prog_full).
        eapply lp_run_safe_S.
        -- reflexivity.
        -- exact (after_st_decode3 c K).
        -- rewrite (after_st_pc3 c K). reflexivity.
        -- apply LPInstrSide_movi;
             [lia | lia | pose proof le_256_two32; lia].
        -- cbn. exact I.
Qed.

Print Assumptions lp_run_safe_four.

(** ** Preparing the fifth startup step *)

Lemma lp_exec_st_code :
  forall L d a imm pc,
    MemP_wf (lp_mem L) ->
    pc < 99 ->
    99 <= lget_reg (lp_reg L) a + imm ->
    lget_reg (lp_reg L) a + imm < 4366 ->
    mem_get (lp_mem (lp_exec L (pST d a imm))) pc = mem_get (lp_mem L) pc.
Proof.
  intros L d a imm pc Hwf Hpc Hlo Hhi.
  eapply (lp_exec_code_preserved L (pST d a imm) pc).
  - exact Hwf.
  - exact Hpc.
  - intros d0 a0 imm0 Heq. inversion Heq; subst.
    split; assumption.
Qed.

Lemma after_movi166_pc4 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                        (pMOVI 1 5))
               (pST 1 0 100))
      (pMOVI 1 166)) = 4.
Proof. reflexivity. Qed.

Lemma after_movi166_mem :
  forall c K,
    lp_mem (lp_exec
      (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                        (pMOVI 1 5))
               (pST 1 0 100))
      (pMOVI 1 166)) =
    lp_mem (lp_exec
      (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
               (pMOVI 1 5))
      (pST 1 0 100)).
Proof. reflexivity. Qed.

Lemma after_movi166_reg0 :
  forall c K,
    lget_reg
      (lp_reg (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))) 0 = 0.
Proof.
  intros.
  change (lget_reg
    (lset_word
      (lset_word (lset_word regs0 13 (N.of_nat 1)) 1 (N.of_nat 5))
      1 (N.of_nat 166)) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  rewrite (lget_reg_lset_word_neq _ 1 _ 0) by lia.
  rewrite (lget_reg_lset_word_neq _ 13 _ 0) by lia.
  unfold lget_reg. rewrite lget_regN_regs0. reflexivity.
Qed.

Lemma st100_code :
  forall c K pc,
    pc < 99 ->
    mem_get (lp_mem (lp_exec
      (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
               (pMOVI 1 5))
      (pST 1 0 100))) pc =
    mem_get (lp_mem (lp_exec
      (lp_exec (lp_load_window c K) (pMOVI 13 1))
      (pMOVI 1 5))) pc.
Proof.
  intros c K pc Hpc.
  eapply lp_exec_st_code.
  - rewrite (after_two_movi_mem c K). apply MemP_wf_lp_load_tape.
  - exact Hpc.
  - rewrite (after_two_movi_reg0 c K). lia.
  - rewrite (after_two_movi_reg0 c K). lia.
Qed.

Lemma after_movi166_decode4 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166)))
        (lp_pc (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166)))) =
    Some (pST 1 0 101).
Proof.
  intros.
  rewrite after_movi166_pc4, after_movi166_mem.
  assert (H4 : 4 < 99) by lia.
  rewrite (st100_code c K 4 H4).
  rewrite (after_two_movi_mem c K).
  rewrite lp_load_window_decode by lia.
  reflexivity.
Qed.

Print Assumptions after_movi166_decode4.

(** ** Composing safety certificates *)

Lemma lp_run_safe_append :
  forall a b L prog,
    lp_run_safe a L prog ->
    lp_run_safe b (lp_run a L) prog ->
    lp_run_safe (a + b) L prog.
Proof.
  induction a as [|a IH]; intros b L prog Ha Hb.
  - cbn. exact Hb.
  - cbn [lp_run_safe] in Ha.
    change (lp_run_safe (S (a + b)) L prog).
    cbn [lp_run_safe].
    destruct (lp_halted L) eqn:Hh.
    + exact I.
    + destruct (decode_word_p (mem_get (lp_mem L) (lp_pc L))) as [ins|] eqn:Hd.
      2: { cbn in Ha. contradiction. }
      cbn in Ha.
      destruct Ha as (Hn & Hs & Htail).
      assert (Hstep : lp_step L = lp_exec L ins).
      { unfold lp_step. rewrite Hd. reflexivity. }
      assert (Hrun : lp_run (S a) L = lp_run a (lp_exec L ins)).
      { cbn [lp_run]. rewrite Hh. rewrite Hstep. reflexivity. }
      rewrite Hrun in Hb.
      split; [exact Hn | split; [exact Hs |]].
      apply IH with (b := b) (L := lp_exec L ins) (prog := prog).
      * exact Htail.
      * exact Hb.
Qed.

Lemma lp_run_four_eq :
  forall c K,
    lp_run 4 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_load_window c K) (pMOVI 13 1))
          (pMOVI 1 5))
        (pST 1 0 100))
      (pMOVI 1 166).
Proof. reflexivity. Qed.

Lemma LPInstrSide_st :
  forall L d a imm,
    d < 16 -> a < 16 ->
    lget_reg (lp_reg L) a + imm < 4366 ->
    LPInstrSide L (pST d a imm).
Proof.
  intros. unfold LPInstrSide. repeat split; assumption.
Qed.

Lemma lp_run_safe_five :
  forall c K,
    lp_run_safe 5 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (4 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_four.
  - rewrite (lp_run_four_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_movi166_decode4 c K).
    + rewrite (after_movi166_pc4 c K). reflexivity.
    + apply LPInstrSide_st;
        [lia | lia | rewrite (after_movi166_reg0 c K); lia].
Qed.

Print Assumptions lp_run_safe_five.

(** ** The sixth startup step *)

Lemma MemP_wf_after_four :
  forall c K,
    MemP_wf
      (lp_mem (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))).
Proof.
  intros. apply lp_exec_mem_wf.
  apply lp_exec_mem_wf.
  apply lp_exec_mem_wf.
  apply lp_exec_mem_wf.
  apply MemP_wf_lp_load_tape.
Qed.

Lemma after_st101_pc5 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))
      (pST 1 0 101)) = 5.
Proof. reflexivity. Qed.

Lemma after_st101_reg0 :
  forall c K,
    lget_reg
      (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0 = 0.
Proof.
  intros.
  change (lget_reg
    (lp_reg (lp_exec
      (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                        (pMOVI 1 5))
               (pST 1 0 100))
      (pMOVI 1 166))) 0 = 0).
  apply after_movi166_reg0.
Qed.

Lemma after_st101_decode5 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101)))
        (lp_pc (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101)))) =
    Some (pST 0 0 102).
Proof.
  intros.
  rewrite (after_st101_pc5 c K).
  assert (Hcode :
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 5 =
    mem_get
      (lp_mem (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))) 5).
  { eapply lp_exec_st_code.
    - apply MemP_wf_after_four.
    - lia.
    - rewrite (after_movi166_reg0 c K). lia.
    - rewrite (after_movi166_reg0 c K). lia. }
  rewrite Hcode.
  rewrite (after_movi166_mem c K).
  assert (H5 : 5 < 99) by lia.
  rewrite (st100_code c K 5 H5).
  rewrite (after_two_movi_mem c K).
  rewrite lp_load_window_decode by lia.
  reflexivity.
Qed.

Lemma lp_run_five_eq :
  forall c K,
    lp_run 5 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))
      (pST 1 0 101).
Proof. reflexivity. Qed.

Lemma lp_run_safe_six :
  forall c K,
    lp_run_safe 6 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (5 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_five.
  - rewrite (lp_run_five_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_st101_decode5 c K).
    + rewrite (after_st101_pc5 c K). reflexivity.
    + apply LPInstrSide_st;
        [lia | lia | rewrite (after_st101_reg0 c K); lia].
Qed.

Print Assumptions lp_run_safe_six.

(** ** The CALL step *)

Lemma MemP_wf_after_five :
  forall c K,
    MemP_wf
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))).
Proof.
  intros. apply lp_exec_mem_wf. apply MemP_wf_after_four.
Qed.

Lemma st101_code :
  forall c K pc,
    pc < 99 ->
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) pc =
    mem_get
      (lp_mem (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))) pc.
Proof.
  intros. eapply lp_exec_st_code.
  - apply MemP_wf_after_four.
  - exact H.
  - rewrite (after_movi166_reg0 c K). lia.
  - rewrite (after_movi166_reg0 c K). lia.
Qed.

Lemma after_st102_pc6 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))
      (pST 0 0 102)) = 6.
Proof. reflexivity. Qed.

Lemma after_st102_decode6 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102)))
        (lp_pc (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102)))) =
    Some (pCALL 29).
Proof.
  intros.
  rewrite (after_st102_pc6 c K).
  assert (Hcode :
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))) 6 =
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 6).
  { eapply lp_exec_st_code.
    - apply MemP_wf_after_five.
    - lia.
    - rewrite (after_st101_reg0 c K). lia.
    - rewrite (after_st101_reg0 c K). lia. }
  rewrite Hcode.
  assert (H6 : 6 < 99) by lia.
  rewrite (st101_code c K 6 H6).
  rewrite (after_movi166_mem c K).
  rewrite (st100_code c K 6 H6).
  rewrite (after_two_movi_mem c K).
  rewrite lp_load_window_decode by lia.
  reflexivity.
Qed.

Lemma LPInstrSide_call :
  forall L target,
    lp_pc L < 99 ->
    LPInstrSide L (pCALL target).
Proof.
  intros. unfold LPInstrSide. assumption.
Qed.

Lemma lp_run_six_eq :
  forall c K,
    lp_run 6 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))
      (pST 0 0 102).
Proof. reflexivity. Qed.

Lemma lp_run_safe_seven :
  forall c K,
    lp_run_safe 7 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (6 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_six.
  - rewrite (lp_run_six_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_st102_decode6 c K).
    + rewrite (after_st102_pc6 c K). reflexivity.
    + apply LPInstrSide_call.
      rewrite (after_st102_pc6 c K). lia.
Qed.

Print Assumptions lp_run_safe_seven.

(** ** The run100 entry: save the link *)

Lemma MemP_wf_after_six :
  forall c K,
    MemP_wf
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))).
Proof.
  intros. apply lp_exec_mem_wf. apply MemP_wf_after_five.
Qed.

Lemma st102_code :
  forall c K pc,
    pc < 99 ->
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))) pc =
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) pc.
Proof.
  intros. eapply lp_exec_st_code.
  - apply MemP_wf_after_five.
  - exact H.
  - rewrite (after_st101_reg0 c K). lia.
  - rewrite (after_st101_reg0 c K). lia.
Qed.

Lemma prefix_mem_code :
  forall c K pc,
    pc < 99 ->
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))) pc =
    mem_get (lp_mem (lp_load_window c K)) pc.
Proof.
  intros.
  rewrite (st102_code c K pc H).
  rewrite (st101_code c K pc H).
  rewrite (after_movi166_mem c K).
  rewrite (st100_code c K pc H).
  rewrite (after_two_movi_mem c K).
  reflexivity.
Qed.

Lemma after_call_pc29 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))
      (pCALL 29)) = 29.
Proof. reflexivity. Qed.

Lemma after_call_mem :
  forall c K,
    lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))
      (pCALL 29)) =
    lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))
      (pST 0 0 102)).
Proof. reflexivity. Qed.

Lemma prefix_decode_after_call :
  forall c K pc,
    pc < 99 ->
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros.
  rewrite (after_call_mem c K).
  rewrite (prefix_mem_code c K pc H).
  rewrite lp_load_window_decode by exact H.
  reflexivity.
Qed.

Lemma after_call_reg0 :
  forall c K,
    lget_reg
      (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))) 0 = 0.
Proof.
  intros.
  change (lget_reg
    (lset_word
      (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102)))
      15
      (N.of_nat (S (lp_pc (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102)))))) 0 = 0).
  rewrite (lget_reg_lset_word_neq _ 15 _ 0) by lia.
  change (lget_reg
    (lp_reg (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))
      (pST 0 0 102))) 0 = 0).
  change (lget_reg
    (lp_reg (lp_exec
      (lp_exec
        (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                          (pMOVI 1 5))
                 (pST 1 0 100))
        (pMOVI 1 166))
      (pST 1 0 101))) 0 = 0).
  apply after_st101_reg0.
Qed.

Lemma lp_run_seven_eq :
  forall c K,
    lp_run 7 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                              (pMOVI 1 5))
                     (pST 1 0 100))
            (pMOVI 1 166))
          (pST 1 0 101))
        (pST 0 0 102))
      (pCALL 29).
Proof. reflexivity. Qed.

Lemma lp_run_safe_eight :
  forall c K,
    lp_run_safe 8 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (7 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_seven.
  - rewrite (lp_run_seven_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + assert (H29 : 29 < 99) by lia.
      rewrite (after_call_pc29 c K).
      rewrite (prefix_decode_after_call c K 29 H29).
      reflexivity.
    + rewrite (after_call_pc29 c K). reflexivity.
    + apply LPInstrSide_st;
        [lia | lia | rewrite (after_call_reg0 c K); lia].
Qed.

Print Assumptions lp_run_safe_eight.

(** ** pc 30: MOVI 11 100 *)

Lemma MemP_wf_after_seven :
  forall c K,
    MemP_wf
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))).
Proof.
  intros. change (MemP_wf
    (lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))
      (pST 0 0 102)))).
  apply MemP_wf_after_six.
Qed.

Lemma after_st103_pc30 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))
      (pST 15 0 103)) = 30.
Proof. reflexivity. Qed.

Lemma after_st103_decode30 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec
                  (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                    (pMOVI 1 5))
                           (pST 1 0 100))
                  (pMOVI 1 166))
                (pST 1 0 101))
              (pST 0 0 102))
            (pCALL 29))
          (pST 15 0 103)))
        (lp_pc (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec
                  (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                    (pMOVI 1 5))
                           (pST 1 0 100))
                  (pMOVI 1 166))
                (pST 1 0 101))
              (pST 0 0 102))
            (pCALL 29))
          (pST 15 0 103)))) =
    Some (pMOVI 11 100).
Proof.
  intros.
  rewrite (after_st103_pc30 c K).
  assert (Hcode :
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 30 =
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))) 30).
  { eapply lp_exec_st_code.
    - apply MemP_wf_after_seven.
    - lia.
    - rewrite (after_call_reg0 c K). lia.
    - rewrite (after_call_reg0 c K). lia. }
  rewrite Hcode.
  rewrite (after_call_mem c K).
  assert (H30 : 30 < 99) by lia.
  rewrite (prefix_mem_code c K 30 H30).
  rewrite lp_load_window_decode by exact H30.
  reflexivity.
Qed.

Lemma lp_run_eight_eq :
  forall c K,
    lp_run 8 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))
      (pST 15 0 103).
Proof. reflexivity. Qed.

Lemma lp_run_safe_nine :
  forall c K,
    lp_run_safe 9 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (8 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_eight.
  - rewrite (lp_run_eight_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_st103_decode30 c K).
    + rewrite (after_st103_pc30 c K). reflexivity.
    + apply LPInstrSide_movi;
        [lia | lia | pose proof le_256_two32; lia].
Qed.

Print Assumptions lp_run_safe_nine.

(** ** pc 31: CALL 36 *)

Lemma st103_code :
  forall c K pc,
    pc < 99 ->
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) pc =
    mem_get
      (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                (pMOVI 1 5))
                       (pST 1 0 100))
              (pMOVI 1 166))
            (pST 1 0 101))
          (pST 0 0 102))
        (pCALL 29))) pc.
Proof.
  intros. eapply lp_exec_st_code.
  - apply MemP_wf_after_seven.
  - exact H.
  - rewrite (after_call_reg0 c K). lia.
  - rewrite (after_call_reg0 c K). lia.
Qed.

Lemma after_movi11100_mem :
  forall c K,
    lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100)) =
    lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103)).
Proof. reflexivity. Qed.

Lemma run100_entry_decode :
  forall c K pc,
    pc < 99 ->
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))) pc) =
    nth_error fixture_prog_full pc.
Proof.
  intros.
  rewrite (after_movi11100_mem c K).
  rewrite (st103_code c K pc H).
  rewrite (after_call_mem c K).
  rewrite (prefix_mem_code c K pc H).
  rewrite lp_load_window_decode by exact H.
  reflexivity.
Qed.

Lemma after_movi11100_pc31 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100)) = 31.
Proof. reflexivity. Qed.

Lemma lp_run_nine_eq :
  forall c K,
    lp_run 9 (lp_load_window c K) =
    lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100).
Proof. reflexivity. Qed.

Lemma lp_run_safe_ten :
  forall c K,
    lp_run_safe 10 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (9 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_nine.
  - rewrite (lp_run_nine_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + assert (H31 : 31 < 99) by lia.
      rewrite (after_movi11100_pc31 c K).
      rewrite (run100_entry_decode c K 31 H31).
      reflexivity.
    + rewrite (after_movi11100_pc31 c K). reflexivity.
    + apply LPInstrSide_call.
      rewrite (after_movi11100_pc31 c K). lia.
Qed.

Print Assumptions lp_run_safe_ten.


 (** ** pc 36: LD 1 0 102 *)

Lemma after_call36_pc36 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36)) = 36.
Proof. reflexivity. Qed.

Lemma after_call36_mem :
  forall c K,
    lp_mem (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36)) =
    lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100)).
Proof. reflexivity. Qed.

Lemma after_call36_decode36 :
  forall c K,
    decode_word_p
      (mem_get
        (lp_mem (lp_exec
          (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
          (pCALL 36)))
        (lp_pc (lp_exec
          (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
          (pCALL 36)))) =
    Some (pLD 1 0 102).
Proof.
  intros.
  rewrite (after_call36_pc36 c K).
  change (decode_word_p
    (mem_get (lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))) 36) =
    Some (pLD 1 0 102)).
  assert (H36 : 36 < 99) by lia.
  rewrite (run100_entry_decode c K 36 H36).
  reflexivity.
Qed.

Lemma LPInstrSide_ld :
  forall L d a imm,
    d < 16 -> a < 16 ->
    LPInstrSide L (pLD d a imm).
Proof.
  intros. unfold LPInstrSide. repeat split; assumption.
Qed.

Lemma lp_run_ten_eq :
  forall c K,
    lp_run 10 (lp_load_window c K) =
    lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36).
Proof. reflexivity. Qed.

Lemma lp_run_safe_eleven :
  forall c K,
    lp_run_safe 11 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (10 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_ten.
  - rewrite (lp_run_ten_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_call36_decode36 c K).
    + rewrite (after_call36_pc36 c K). reflexivity.
    + apply LPInstrSide_ld; lia.
Qed.

Print Assumptions lp_run_safe_eleven.


(** ** pc 37: CMP 1 0 *)

Lemma after_ld_pc37 :
  forall c K,
    lp_pc (lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)) = 37.
Proof. reflexivity. Qed.

Lemma after_ld_mem :
  forall c K,
    lp_mem (lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)) =
    lp_mem (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36)).
Proof. reflexivity. Qed.

Lemma after_ld_decode37 :
  forall c K,
    decode_word_p
      (mem_get (lp_mem (lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102))) (lp_pc (lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))) =
    Some (pCMP 1 0).
Proof.
  intros.
  rewrite (after_ld_pc37 c K).
  change (decode_word_p
    (mem_get (lp_mem (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))) 37) =
    Some (pCMP 1 0)).
  rewrite (after_call36_mem c K).
  assert (H37 : 37 < 99) by lia.
  rewrite (run100_entry_decode c K 37 H37).
  reflexivity.
Qed.

Lemma LPInstrSide_cmp :
  forall L a b,
    a < 16 -> b < 16 ->
    LPInstrSide L (pCMP a b).
Proof.
  intros. unfold LPInstrSide. repeat split; assumption.
Qed.

Lemma lp_run_eleven_eq :
  forall c K,
    lp_run 11 (lp_load_window c K) =
    (lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)).
Proof. reflexivity. Qed.

Lemma lp_run_safe_twelve :
  forall c K,
    lp_run_safe 12 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (11 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_eleven.
  - rewrite (lp_run_eleven_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_ld_decode37 c K).
    + rewrite (after_ld_pc37 c K). reflexivity.
    + apply LPInstrSide_cmp; lia.
Qed.

Print Assumptions lp_run_safe_twelve.


(** ** pc 38: JMP pNE 78 *)

Lemma cmp_k_neq3 :
  forall a b,
    pack_k (N.eqb a b) (N.ltb a b) <> 3.
Proof.
  intros a b H.
  unfold pack_k in H.
  destruct (N.eqb a b) eqn:E1;
    destruct (N.ltb a b) eqn:E2; cbn in H.
  - apply N.eqb_eq in E1. apply N.ltb_lt in E2. subst b.
    apply N.lt_irrefl in E2. exact E2.
  - discriminate H.
  - discriminate H.
  - discriminate H.
Qed.

Lemma after_cmp_pc38 :
  forall c K,
    lp_pc (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0)) = 38.
Proof. reflexivity. Qed.

Lemma after_cmp_mem :
  forall c K,
    lp_mem (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0)) =
    lp_mem ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102))).
Proof. reflexivity. Qed.

Lemma after_cmp_decode38 :
  forall c K,
    decode_word_p
      (mem_get (lp_mem (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0))) (lp_pc (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0)))) =
    Some (pJMP pNE 78).
Proof.
  intros.
  rewrite (after_cmp_pc38 c K).
  rewrite (after_cmp_mem c K).
  rewrite (after_ld_mem c K).
  rewrite (after_call36_mem c K).
  assert (H38 : 38 < 99) by lia.
  rewrite (run100_entry_decode c K 38 H38).
  reflexivity.
Qed.

Lemma after_cmp_k :
  forall c K,
    lp_k (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0)) <> 3.
Proof.
  intros.
  change (pack_k
    (N.eqb
      (lget_regN (lp_reg ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))) 1)
      (lget_regN (lp_reg ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))) 0))
    (N.ltb
      (lget_regN (lp_reg ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))) 1)
      (lget_regN (lp_reg ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))) 0)) <> 3).
  apply cmp_k_neq3.
Qed.

Lemma LPInstrSide_jmp :
  forall L p target,
    lp_k L <> 3 ->
    LPInstrSide L (pJMP p target).
Proof.
  intros. unfold LPInstrSide. assumption.
Qed.

Lemma lp_run_twelve_eq :
  forall c K,
    lp_run 12 (lp_load_window c K) =
    (lp_exec
      ((lp_exec
      (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))
      (pLD 1 0 102)))
      (pCMP 1 0)).
Proof. reflexivity. Qed.

Lemma lp_run_safe_thirteen :
  forall c K,
    lp_run_safe 13 (lp_load_window c K) fixture_prog_full.
Proof.
  intros c K.
  change (lp_run_safe (12 + 1) (lp_load_window c K) fixture_prog_full).
  eapply lp_run_safe_append.
  - apply lp_run_safe_twelve.
  - rewrite (lp_run_twelve_eq c K).
    eapply lp_run_safe_one_step.
    + reflexivity.
    + exact (after_cmp_decode38 c K).
    + rewrite (after_cmp_pc38 c K). reflexivity.
    + apply LPInstrSide_jmp. exact (after_cmp_k c K).
Qed.

Print Assumptions lp_run_safe_thirteen.


(** ** Manual halt-cell value *)

Lemma after_st101_regN0 :
  forall c K,
    lget_regN (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0 = 0%N.
Proof.
  intros.
  change (lget_regN
    (lset_word
      (lset_word (lset_word regs0 13 (N.of_nat 1)) 1 (N.of_nat 5))
      1 (N.of_nat 166)) 0 = 0%N).
  repeat rewrite lget_regN_lset_word_neq by lia.
  apply lget_regN_regs0.
Qed.

Lemma halt_word_L6 :
  forall c K,
    mem_get
      (lp_mem (lp_exec (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101)) (pST 0 0 102))) 102 =
    nan_mkwordN 0%N 10.
Proof.
  intros.
  change (mem_get
    (mem_set (lp_mem (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101)))
      (lget_reg (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0 + 102)
      (nan_mkwordN (lget_regN (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0) 10)) 102 =
    nan_mkwordN 0%N 10).
  assert (Haddr : lget_reg (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0 + 102 = 102).
  { rewrite (after_st101_reg0 c K). reflexivity. }
  rewrite Haddr.
  assert (Hval :
    nan_mkwordN (lget_regN (lp_reg (lp_exec
        (lp_exec
          (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                            (pMOVI 1 5))
                   (pST 1 0 100))
          (pMOVI 1 166))
        (pST 1 0 101))) 0) 10 =
    nan_mkwordN 0%N 10).
  { rewrite (after_st101_regN0 c K). reflexivity. }
  rewrite Hval.
  apply mem_get_mem_set_eq.
  - apply MemP_wf_after_five.
  - lia.
Qed.

Print Assumptions halt_word_L6.


(** ** Halt cell after the ten-step entry *)

Lemma mem_get_102_after_ten :
  forall c K,
    mem_get (lp_mem (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))) 102 =
    mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102.
Proof.
  intros.
  change (mem_get (lp_mem (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))) 102 =
          mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102).
  change (mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102 =
          mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102).
  change (mem_get
    (mem_set (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103)))
      (lget_reg (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 0 + 103)
      (nan_mkwordN (lget_regN (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 15) 10)) 102 =
    mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102).
  assert (Hstep :
    mem_get
      (mem_set (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103)))
        (lget_reg (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 0 + 103)
        (nan_mkwordN (lget_regN (lp_reg (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 15) 10)) 102 =
    mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102).
  { apply mem_get_mem_set_neq_all.
     - apply MemP_wf_after_seven.
     - rewrite (after_call_reg0 c K). lia.
     - rewrite (after_call_reg0 c K). lia. }
  rewrite Hstep.
  change (mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102 =
          mem_get (lp_mem (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))) 102).
  reflexivity.
Qed.

Lemma halt_payload_after_ten :
  forall c K,
    word_payload (mem_get (lp_mem (lp_exec
      (lp_exec
      (lp_exec
        (lp_exec
          (lp_exec
            (lp_exec
              (lp_exec
                (lp_exec (lp_exec (lp_exec (lp_load_window c K) (pMOVI 13 1))
                                  (pMOVI 1 5))
                         (pST 1 0 100))
                (pMOVI 1 166))
              (pST 1 0 101))
            (pST 0 0 102))
          (pCALL 29))
        (pST 15 0 103))
      (pMOVI 11 100))
      (pCALL 36))) 102) = 0%N.
Proof.
  intros.
  rewrite (mem_get_102_after_ten c K).
  rewrite (halt_word_L6 c K).
  rewrite nan_mkwordN_payload.
  reflexivity.
Qed.

Print Assumptions halt_payload_after_ten.
