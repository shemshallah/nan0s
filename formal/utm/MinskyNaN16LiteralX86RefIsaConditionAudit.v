(** * Reference condition codes against standard x86-64 conditions

    The independent x86-64 oracle uses the architectural x86 condition
    code definitions on CF and ZF.  The project reference ISA uses the
    NaN16 truth-table spelling [orb zf (negb cf)] for [cc_ae], which is
    tailored to the three-valued packed flag invariant.  This module
    proves that on every admissible flag state, i.e. whenever ZF and CF
    are not both set (the literal side condition excludes packed value
    3), the reference condition codes agree with the standard x86-64
    definitions for all eight [X64CC] values. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86ByteControl MinskyNaN16LiteralX86RefIsaData
  MinskyNaN16LiteralX86RefIsa MinskyNaN16LiteralX86RelocProgram.

Open Scope nat_scope.

Definition x64_std_x86_cc (cc : X64CC) (zf cf : bool) : bool :=
  match cc with
  | cc_o => false
  | cc_no => true
  | cc_b => cf
  | cc_ae => negb cf
  | cc_e => zf
  | cc_ne => negb zf
  | cc_be => orb zf cf
  | cc_a => andb (negb zf) (negb cf)
  end.

Lemma x64_ref_cc_holds_std_of_admissible :
  forall cc zf cf,
    negb (andb zf cf) = true ->
    x64_ref_cc_holds cc zf cf = x64_std_x86_cc cc zf cf.
Proof.
  intros cc zf cf H.
  destruct cc; cbn [x64_ref_cc_holds x64_std_x86_cc]; try reflexivity.
  destruct zf, cf; cbn in *; try discriminate; reflexivity.
Qed.

Theorem x64_ref_cc_holds_matches_independent_x86 :
  forall cc zf cf,
    negb (andb zf cf) = true ->
    x64_ref_cc_holds cc zf cf = x64_std_x86_cc cc zf cf.
Proof.
  exact x64_ref_cc_holds_std_of_admissible.
Qed.

Theorem x64_std_cc_holds_pjmp_of_preg :
  forall p zf cf,
    p <> pALWAYS -> p <> pNEVER ->
    negb (andb zf cf) = true ->
    x64_std_x86_cc (x64_cc_of_preg p) zf cf =
    MinskyNaN16LiteralX86.x86_pred_holds p zf cf.
Proof.
  intros p zf cf H1 H2 Hok.
  rewrite <- (x64_ref_cc_holds_std_of_admissible
    (x64_cc_of_preg p) zf cf Hok).
  rewrite <- x64_ref_cc_holds_eq.
  apply x64_cc_holds_of_preg; assumption.
Qed.

Theorem x64_std_cc_holds_pretp_of_preg :
  forall p zf cf,
    negb (andb zf cf) = true ->
    x64_std_x86_cc (x64_cc_not_of_preg p) zf cf =
    negb (MinskyNaN16LiteralX86.x86_pred_holds p zf cf).
Proof.
  intros p zf cf Hok.
  rewrite <- (x64_ref_cc_holds_std_of_admissible
    (x64_cc_not_of_preg p) zf cf Hok).
  rewrite <- x64_ref_cc_holds_eq.
  apply x64_cc_not_holds_of_preg; exact Hok.
Qed.

Print Assumptions x64_ref_cc_holds_std_of_admissible.
Print Assumptions x64_ref_cc_holds_matches_independent_x86.
Print Assumptions x64_std_cc_holds_pjmp_of_preg.
Print Assumptions x64_std_cc_holds_pretp_of_preg.
