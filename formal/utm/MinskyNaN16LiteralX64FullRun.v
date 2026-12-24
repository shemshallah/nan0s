(** * Full concrete byte-level run of the N = 256 fixture

    Discharges the explicit address/output bound [x64_run_extra] for the
    checked 21,025-step reset run by a fast boolean checker bounded by
    [x64_extra_bound], then instantiates the initial-state driver
    refinement.  The resulting byte-level full state is related by
    [Z64FullRep] to the halted literal final state, so it halts at pc 28
    and carries the exact PASS output string. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Refine MinskyNaN16LiteralX86Exec
  MinskyNaN16LiteralX86ExecMem MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86ExecControl MinskyNaN16LiteralX86Driver
  MinskyNaN16LiteralX64Initial MinskyNaN16LiteralX86FullRun
  MinskyNaN16LiteralRun.

Open Scope nat_scope.

Opaque x64_driver_run x64_full_state_of_lp.

(** ** Boolean checker for the extra bounds *)

Definition x64_extra_bound : nat := 5000.

Lemma x64_extra_bound_lt_lim32 : x64_extra_bound < x64_lim32.
Proof.
  unfold x64_extra_bound. rewrite x64_lim32_eq.
  eapply Nat.lt_le_trans with (m := 2 ^ 13).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Definition x64_step_extra_bool
    (tn : nat) (L : LPState) (ins : InstrP) : bool :=
  match ins with
  | pLD _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm) x64_extra_bound
  | pST _ a imm =>
      Nat.ltb (N.to_nat (lget_regN (lp_reg L) a) + imm) x64_extra_bound
  | pPUTC d => Nat.ltb d 16
  | _ => true
  end.

Fixpoint x64_run_extra_check (tn : nat) (fuel : nat) (L : LPState) : bool :=
  match fuel with
  | O => true
  | S f =>
      if lp_halted L then true
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_step_extra_bool tn L ins &&
            x64_run_extra_check tn f (lp_execN tn L ins)
        | None => false
        end
  end.

Lemma x64_step_extra_bool_sound :
  forall tn L ins,
    x64_step_extra_bool tn L ins = true ->
    x64_step_extra tn L ins.
Proof.
  intros tn L ins H.
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_step_extra_bool x64_step_extra] in *; try exact I.
  - (* LD *) apply Nat.ltb_lt in H.
    eapply Nat.lt_trans; [exact H|exact x64_extra_bound_lt_lim32].
  - (* ST *) apply Nat.ltb_lt in H.
    eapply Nat.lt_trans; [exact H|exact x64_extra_bound_lt_lim32].
  - (* PUTC *) apply Nat.ltb_lt in H. exact H.
Qed.

Lemma x64_run_extra_check_sound :
  forall tn fuel L,
    x64_run_extra_check tn fuel L = true ->
    x64_run_extra tn fuel L.
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L H.
  - cbn [x64_run_extra]. exact I.
  - cbn [x64_run_extra_check] in H.
    destruct (lp_halted L) eqn:Eh.
    + cbn [x64_run_extra]. rewrite Eh. exact I.
    + destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { discriminate H. }
      apply andb_true_iff in H. destruct H as [Hstep Hrec].
      cbn [x64_run_extra]. rewrite Eh, Hdec. cbn.
      split.
      * apply x64_step_extra_bool_sound. exact Hstep.
      * apply IH. exact Hrec.
Qed.

Lemma fixture_x64_run_extra_check :
  x64_run_extra_check 256 21025 lp_reset = true.
Proof. vm_compute. reflexivity. Qed.

Theorem fixture_x64_run_extra :
  x64_run_extra 256 21025 lp_reset.
Proof.
  apply x64_run_extra_check_sound.
  exact fixture_x64_run_extra_check.
Qed.

(** ** Concrete full byte-state run *)

Theorem fixture_x64_driver_run_rep :
  Z64FullRep 256 (lp_runN 256 21025 lp_reset)
    (x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset)).
Proof.
  apply x64_driver_run_refines_state_of_lp.
  - exact LPReadyN_lp_reset.
  - cbn [lp_reset lp_k]. lia.
  - exact fixture_safeN_reset.
  - exact fixture_x64_run_extra.
Qed.

Theorem fixture_x64_driver_run_halted :
  f_halted (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = true.
Proof.
  pose proof fixture_x64_driver_run_rep as Hrep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  rewrite Hhalt, lp_runN_256_reset_eq.
  destruct literal_full_run_pass as (Hh & _).
  exact Hh.
Qed.

Theorem fixture_x64_driver_run_pc :
  f_pc (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = 28.
Proof.
  pose proof fixture_x64_driver_run_rep as Hrep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  rewrite Hpc, lp_runN_256_reset_eq.
  destruct literal_full_run_pass as (_ & HpcL & _).
  exact HpcL.
Qed.

Theorem fixture_x64_driver_run_out :
  f_out (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = pass_string.
Proof.
  pose proof fixture_x64_driver_run_rep as Hrep.
  destruct Hrep as [Hmem Hpc Hhalt Hout].
  rewrite Hout, lp_runN_256_reset_eq.
  destruct literal_full_run_pass as
    (_ & _ & _ & _ & _ & HoutL & _).
  exact HoutL.
Qed.

Theorem fixture_x64_driver_run_final :
  Z64FullRep 256 (lp_runN 256 21025 lp_reset)
    (x64_driver_run 21025 fixture_prog_full
      (x64_full_state_of_lp 256 lp_reset)) /\
  f_halted (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = true /\
  f_pc (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = 28 /\
  f_out (x64_driver_run 21025 fixture_prog_full
    (x64_full_state_of_lp 256 lp_reset)) = pass_string.
Proof.
  exact (conj fixture_x64_driver_run_rep
    (conj fixture_x64_driver_run_halted
      (conj fixture_x64_driver_run_pc fixture_x64_driver_run_out))).
Qed.

Print Assumptions x64_step_extra_bool_sound.
Print Assumptions x64_run_extra_check_sound.
Print Assumptions fixture_x64_run_extra_check.
Print Assumptions fixture_x64_run_extra.
Print Assumptions fixture_x64_driver_run_rep.
Print Assumptions fixture_x64_driver_run_halted.
Print Assumptions fixture_x64_driver_run_pc.
Print Assumptions fixture_x64_driver_run_out.
Print Assumptions fixture_x64_driver_run_final.
