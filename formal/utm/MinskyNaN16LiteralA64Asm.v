(** * Initial AArch64 instruction-encoding model for the A64 track

    This file starts the Coq side of the AArch64 backend.  It defines a
    minimal A64 instruction subset used by the native guest dispatcher
    ([MOVZ] 32-bit, [NOP], [RET]), little-endian 32-bit instruction
    encoding, well-formedness conditions, and concrete byte-smoke
    checks against the existing `aarch64/draft/a64_smoke.hex` stream. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralPuts.

Open Scope N_scope.

Definition a64_le32 (w : N) : list N := pack_word_le_aux 4 w.

Lemma a64_le32_length :
  forall w, length (a64_le32 w) = 4%nat.
Proof.
  intro w. apply pack_word_le_aux_length.
Qed.

Lemma a64_le32_byte_lt :
  forall w b,
    In b (a64_le32 w) ->
    (b < 256)%N.
Proof.
  intros w b Hin.
  assert (H : forall n x, In b (pack_word_le_aux n x) -> (b < 256)%N).
  { induction n as [|n IH]; intros x Hx; simpl in Hx.
    - contradiction.
    - destruct Hx as [Heq | Hrest].
      + subst b. eapply N.le_lt_trans.
        * apply N.land_le_r.
        * vm_compute. reflexivity.
      + apply (IH (N.shiftr x 8)). exact Hrest. }
  apply H with (n := 4%nat) (x := w). exact Hin.
Qed.

Inductive A64Instr :=
| a64_movz_w (rd : nat) (imm16 : N) (hw : nat)
| a64_nop
| a64_ret.

Definition a64_movz_w_word
    (rd : nat) (imm16 : N) (hw : nat) : N :=
  N.lor 0x52800000%N
    (N.lor (N.shiftl (N.land (N.of_nat hw) 3%N) 21)
       (N.lor (N.shiftl (N.land imm16 0xFFFF%N) 5)
              (N.land (N.of_nat rd) 0x1F%N))).

Definition a64_word (i : A64Instr) : N :=
  match i with
  | a64_movz_w rd imm16 hw => a64_movz_w_word rd imm16 hw
  | a64_nop => 0xD503201F%N
  | a64_ret => 0xD65F03C0%N
  end.

Definition a64_encode (i : A64Instr) : list N :=
  a64_le32 (a64_word i).

Definition a64_instr_wf (i : A64Instr) : Prop :=
  match i with
  | a64_movz_w rd imm16 hw =>
      (rd < 32)%nat /\ (imm16 < 2 ^ 16)%N /\ (hw < 4)%nat
  | a64_nop => True
  | a64_ret => True
  end.

Lemma a64_encode_length :
  forall i, length (a64_encode i) = 4%nat.
Proof.
  intro i. unfold a64_encode. apply a64_le32_length.
Qed.

Lemma a64_encode_byte_lt :
  forall i b,
    In b (a64_encode i) ->
    (b < 256)%N.
Proof.
  intros i b Hin. unfold a64_encode in Hin.
  exact (a64_le32_byte_lt (a64_word i) b Hin).
Qed.

Example a64_encode_movz_smoke :
  a64_encode (a64_movz_w 1 0x900%N 1) =
  [0x01%N; 0x20%N; 0xA1%N; 0x52%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_nop_smoke :
  a64_encode a64_nop =
  [0x1F%N; 0x20%N; 0x03%N; 0xD5%N].
Proof. vm_compute. reflexivity. Qed.

Example a64_encode_ret_smoke :
  a64_encode a64_ret =
  [0xC0%N; 0x03%N; 0x5F%N; 0xD6%N].
Proof. vm_compute. reflexivity. Qed.

Print Assumptions a64_le32_length.
Print Assumptions a64_le32_byte_lt.
Print Assumptions a64_encode_length.
Print Assumptions a64_encode_byte_lt.
Print Assumptions a64_encode_movz_smoke.
