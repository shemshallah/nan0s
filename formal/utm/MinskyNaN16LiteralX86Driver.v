(** * Driver loop for byte-level full-state execution

    Packages the per-instruction byte semantics into a repeated
    program-list driver: [x64_driver_run fuel prog s] fetches the next
    literal instruction from [prog] at the guest program counter and
    executes its encoded block via [x64_full_step_all], stopping on the
    guest halted flag or at a missing program entry.  The theorem
    [x64_driver_run_refines] proves that this driver refines
    [lp_runN] along any safe literal run satisfying the explicit
    [x64_run_extra] bounds (32-bit load/store addresses and bounded
    [PUTC] register). *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
From Coq Require Import Strings.String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralPuts MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Invariants
  MinskyNaN16LiteralX86Asm MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecMem
  MinskyNaN16LiteralX86ExecFull MinskyNaN16LiteralX86ExecControl.

Open Scope nat_scope.

(** ** Extra bounds needed by the full-state byte side predicate *)

Definition x64_step_extra (tn : nat) (L : LPState) (ins : InstrP) : Prop :=
  match ins with
  | pLD d a imm =>
      N.to_nat (lget_regN (lp_reg L) a) + imm < x64_lim32
  | pST d a imm =>
      N.to_nat (lget_regN (lp_reg L) a) + imm < x64_lim32
  | pPUTC d => d < 16
  | _ => True
  end.

Fixpoint x64_run_extra (tn : nat) (fuel : nat) (L : LPState) : Prop :=
  match fuel with
  | O => True
  | S f =>
      if lp_halted L then True
      else
        match decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)) with
        | Some ins =>
            x64_step_extra tn L ins /\ x64_run_extra tn f (lp_execN tn L ins)
        | None => False
        end
  end.

Lemma x64_lt_100_two32 : 100 < 2 ^ 32.
Proof.
  apply Nat.lt_le_trans with (m := 2 ^ 8).
  - apply Nat.ltb_lt. vm_compute. reflexivity.
  - apply Nat.pow_le_mono_r; lia.
Qed.

Lemma x64_full_side_of_LPInstrSideN :
  forall tn L ins,
    LPReadyN tn L ->
    LPInstrSideN tn L ins ->
    x64_step_extra tn L ins ->
    x64_full_side_all tn L ins.
Proof.
  intros tn L ins Hready Hside Hextra.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  destruct ins as [a b | p t | d a imm | d a imm | d a b | d a b
                 | d a imm | d a imm | d imm | tbl d a b | d | t | | p |];
    cbn [x64_full_side_all x64_full_side x64_step_extra LPInstrSideN] in *.
  - (* CMP *) exact Hside.
  - (* JMP *) exact Hside.
  - (* SHL *) destruct Hside as [Hd [Hd15 [Ha Hrest]]].
    split; [exact Hd|exact Ha].
  - (* SHR *) destruct Hside as [Hd [Hd15 [Ha Hrest]]].
    split; [exact Hd|exact Ha].
  - (* ADD *) destruct Hside as [Hd [Hd15 [Ha [Hb Hrest]]]].
    repeat split; assumption.
  - (* SUB *) destruct Hside as [Hd [Hd15 [Ha [Hb Hrest]]]].
    repeat split; assumption.
  - (* LD *) destruct Hside as [Hd Ha].
    repeat split; assumption.
  - (* ST *) destruct Hside as [Hd [Ha Haddr]].
    split; [exact Hd|].
    split; [exact Ha|].
    split; [exact Haddr|].
    split; [exact Hextra|exact Hwf].
  - (* MOVI *) destruct Hside as [Hd [Hd15 Himm]].
    split; [exact Hd|]. rewrite x64_lim32_eq. exact Himm.
  - (* BOOL *) destruct Hside as [Htbl [Hd [Hd15 [Ha [Hb Hvb]]]]].
    repeat split; assumption.
  - (* PUTC *) exact Hextra.
  - (* CALL *) pose proof x64_lt_100_two32. lia.
  - (* RET *) exact I.
  - (* RETP *) exact Hside.
  - (* HALT *) exact I.
Qed.

(** ** Program-list driver *)

Fixpoint x64_driver_run
    (fuel : nat) (prog : list InstrP) (s : X64FullState) : X64FullState :=
  match fuel with
  | O => s
  | S f =>
      if f_halted s then s
      else
        match nth_error prog (f_pc s) with
        | Some ins => x64_driver_run f prog (x64_full_step_all ins s)
        | None => s
        end
  end.

Theorem x64_driver_run_refines :
  forall tn fuel L s prog,
    Z64FullRep tn L s ->
    LPReadyN tn L ->
    lp_run_safeN tn fuel L prog ->
    x64_run_extra tn fuel L ->
    Z64FullRep tn (lp_runN tn fuel L) (x64_driver_run fuel prog s).
Proof.
  intros tn fuel.
  induction fuel as [|f IH]; intros L s prog Hrep Hready Hsafe Hextra.
  - cbn [lp_runN x64_driver_run]. exact Hrep.
  - pose proof Hrep as HrepKeep.
    destruct (lp_halted L) eqn:Eh.
    + destruct Hrep as [_ _ Hh _].
      assert (Esh : f_halted s = true) by (rewrite Hh; exact Eh).
      cbn [lp_runN x64_driver_run]. rewrite Eh, Esh. exact HrepKeep.
    + cbn [lp_run_safeN] in Hsafe. rewrite Eh in Hsafe.
      destruct (decode_word_p (mem_getN tn (lp_mem L) (lp_pc L)))
        as [ins|] eqn:Hdec.
      2: { cbn in Hsafe. contradiction. }
      cbn in Hsafe.
      destruct Hsafe as [Hnth [Hside HsafeTail]].
      cbn [x64_run_extra] in Hextra. rewrite Eh in Hextra.
      rewrite Hdec in Hextra. cbn in Hextra.
      destruct Hextra as [HextraIns HextraTail].
      destruct Hrep as [Hmem Hpc Hhalt Hout].
      assert (Esh : f_halted s = false) by (rewrite Hhalt; exact Eh).
      assert (Hfetch : nth_error prog (f_pc s) = Some ins)
        by (rewrite Hpc; exact Hnth).
      assert (HrunL : lp_runN tn (S f) L = lp_runN tn f (lp_execN tn L ins)).
      { rewrite (lp_run_succN tn f L Eh). unfold lp_stepN. rewrite Hdec. reflexivity. }
      assert (HrunX : x64_driver_run (S f) prog s =
          x64_driver_run f prog (x64_full_step_all ins s)).
      { cbn [x64_driver_run]. rewrite Esh, Hfetch. reflexivity. }
      rewrite HrunL, HrunX.
      eapply IH with (L := lp_execN tn L ins)
                     (s := x64_full_step_all ins s)
                     (prog := prog).
      * apply x64_full_step_all_refines; [exact HrepKeep|].
        apply x64_full_side_of_LPInstrSideN; assumption.
      * apply LPReadyN_lp_execN; assumption.
      * exact HsafeTail.
      * exact HextraTail.
Qed.

Print Assumptions x64_lt_100_two32.
Print Assumptions x64_full_side_of_LPInstrSideN.
Print Assumptions x64_driver_run_refines.
