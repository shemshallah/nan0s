(** * 32-bit x86-64 address and register requirements

    Collects the arithmetic 32-bit contracts used by the byte-level
    universality theorem: the source-window bounds, readiness of the
    embedded loop initial state, and the register-width consequence of
    [LPReadyN].  The only remaining dynamic 32-bit step obligation is
    isolated by [x64_step_extra_residual]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralPuts MinskyNaN16LiteralDecode
  MinskyNaN16LiteralMemory MinskyNaN16LiteralExecN
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralX86Asm
  MinskyNaN16LiteralX86Exec MinskyNaN16LiteralX86ExecFull
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX64BinaryHalt
  MinskyNaN16LiteralX64Residual
  MinskyNaN16LiteralX86BinaryHalt
  MinskyNaN16LiteralLoopInitN MinskyNaN16LiteralActionPrelude
  MinskyNaN16Action MinskyNaN16RunConcrete MinskyNaN16Universality
  MinskyLeftInfinite MinskyLeftInfiniteEncode MinskyLeftInfiniteLift
  MinskyLeftInfiniteSentinel MinskyLeftInfiniteClockRun
  MinskyBookRawBuffer MinskyWideSource MinskyAddressRefinement
  MinskyTable MinskyTableData.

Open Scope nat_scope.

Definition X64Window32 (tn Kw m : nat) : Prop :=
  Kw < 2 ^ 32 /\
  (m <= Kw)%nat /\
  (Kw + m + 1 < tn)%nat /\
  (264 <= tn)%nat /\
  tape_lo + tn <= 2 ^ 32.

Lemma x64_window32_basic :
  forall tn Kw m,
    X64Window32 tn Kw m ->
    Kw < 2 ^ 32 /\
    S m < 2 ^ 32 /\
    tn <= 2 ^ 32 /\
    tape_lo < 2 ^ 32 /\
    (2 * m + 1 < tn)%nat.
Proof.
  intros tn Kw m (HKw & HmKw & Hlt & Hge & Htn).
  assert (H2m : 2 * m + 1 < tn) by lia.
  assert (Htnle : tn <= 2 ^ 32) by (unfold tape_lo in Htn; lia).
  assert (Hmlt : S m < 2 ^ 32) by lia.
  assert (Htlo : tape_lo < 2 ^ 32).
  { pose proof tape_lo_512_bound as Hb. lia. }
  repeat split; assumption.
Qed.

Lemma x64_window32_triple :
  forall tn Kw m,
    (1 <= m)%nat ->
    X64Window32 tn Kw m ->
    (1 <= m)%nat /\
    (m <= Kw)%nat /\
    tape_lo + Kw + m + 2 <= 2 ^ 32.
Proof.
  intros tn Kw m Hm (HKw & HmKw & Hlt & Hge & Htn).
  split; [exact Hm|]. split; [exact HmKw|]. lia.
Qed.

Lemma x64_window32_ready :
  forall tn rows c Kw m,
    X64Window32 tn Kw m ->
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m).
Proof.
  intros tn rows c Kw m Hw.
  destruct (x64_window32_basic tn Kw m Hw) as
    (_ & HSm & _ & _ & _).
  unfold x64_embedded_loop_init.
  apply LPReadyN_lp_loop_initN. exact HSm.
Qed.

Lemma x64_window32_regs_lt :
  forall tn rows c Kw m i,
    X64Window32 tn Kw m ->
    i < 16 ->
    (lget_regN (lp_reg (x64_embedded_loop_init tn rows c Kw m)) i
      < 2 ^ 32)%N.
Proof.
  intros tn rows c Kw m i Hw Hi.
  destruct (x64_window32_ready tn rows c Kw m Hw) as
    [Hwf Hwords Hlen Hregs].
  apply Hregs. exact Hi.
Qed.

Lemma x64_window32_nat_regs_lt :
  forall tn rows c Kw m i,
    X64Window32 tn Kw m ->
    i < 16 ->
    N.to_nat (lget_regN (lp_reg (x64_embedded_loop_init tn rows c Kw m)) i)
      < x64_lim32.
Proof.
  intros tn rows c Kw m i Hw Hi.
  apply N_to_nat_lt_two32_of_N.
  apply x64_window32_regs_lt with (tn := tn) (rows := rows)
    (c := c) (Kw := Kw) (m := m); assumption.
Qed.

Lemma x64_window32_exists_of_witness :
  forall Kw m,
    (1 <= m)%nat ->
    (m <= Kw)%nat ->
    tape_lo + Kw + m + 2 <= 2 ^ 32 ->
    exists tn, X64Window32 tn Kw m.
Proof.
  intros Kw m Hm HmKw Hsum.
  destruct (le_lt_dec 264 (Kw + m + 2)) as [Hbig | Hsmall].
  - exists (Kw + m + 2).
    split. { lia. }
    split. { exact HmKw. }
    split. { lia. }
    split. { lia. }
    unfold tape_lo in *; lia.
  - exists 264.
    split. { lia. }
    split. { exact HmKw. }
    split. { lia. }
    split. { lia. }
    pose proof tape_lo_512_bound as Hb.
    eapply Nat.le_trans; [|exact Hb]. lia.
Qed.

Lemma x64_window32_of_lt20 :
  forall Kw m,
    (m <= Kw)%nat ->
    (131 <= Kw)%nat ->
    Kw < 2 ^ 20 ->
    X64Window32 (2 * Kw + 2) Kw m.
Proof.
  intros Kw m HmKw Hge Hlt.
  repeat split.
  - eapply Nat.lt_le_trans; [exact Hlt|apply Nat.pow_le_mono_r; lia].
  - exact HmKw.
  - lia.
  - lia.
  - exact (x64_tn_bound_of_lt20 Kw Hlt).
Qed.

Print Assumptions x64_window32_basic.
Print Assumptions x64_window32_triple.
Print Assumptions x64_window32_ready.
Print Assumptions x64_window32_nat_regs_lt.
Print Assumptions x64_window32_exists_of_witness.
Print Assumptions x64_window32_of_lt20.
