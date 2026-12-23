(** * Word bounds for the literal NaN16 store constructor

    [nan_mkwordN v n] builds a 64-bit NaN16 word from the four-bit head
    selector [n] and a 32-bit payload value [v].  This module proves the
    resulting word always lies below [2^64], so 64-bit x86 registers and
    byte-addressed stores can carry it without truncation. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralFlatMemory.

Open Scope nat_scope.

Lemma nan_head_le_fff8 :
  forall i,
    (nan_head i <= 0xFFF8)%N.
Proof.
  intro i.
  destruct i as [|[|[|i]]]; apply N.leb_le; vm_compute; reflexivity.
Qed.

Lemma nan_mkwordN_lt_two64 :
  forall v n,
    (nan_mkwordN v n < 2 ^ 64)%N.
Proof.
  intros v n.
  unfold nan_mkwordN.
  set (near := nan_head ((n / 4) mod 4)).
  set (far := swap16 (nan_head (n mod 4))).
  set (p := N.land v word_mask32).
  assert (Hnear : (near <= 0xFFF8)%N).
  { subst near. apply nan_head_le_fff8. }
  assert (Hp : (p <= 0xFFFFFFFF)%N).
  { subst p. unfold word_mask32. apply N.land_le_r. }
  assert (Hfar : (far < 2 ^ 16)%N).
  { subst far. apply nan_head_swap16_lt. }
  rewrite !N.shiftl_mul_pow2.
  assert (Hp48 : (0 < 2 ^ 48)%N) by (vm_compute; reflexivity).
  assert (Hp16 : (0 < 2 ^ 16)%N) by (vm_compute; reflexivity).
  assert (HA : (near * 2 ^ 48 <= 0xFFF8 * 2 ^ 48)%N) by nia.
  assert (Hp16le : (p * 2 ^ 16 <= 0xFFFFFFFF * 2 ^ 16)%N) by nia.
  assert (Hp16lt : (0xFFFFFFFF * 2 ^ 16 < 2 ^ 48)%N)
    by (vm_compute; reflexivity).
  assert (HB : (p * 2 ^ 16 < 2 ^ 48)%N)
    by (eapply N.le_lt_trans; [exact Hp16le | exact Hp16lt]).
  assert (Hconst :
    (0xFFF8 * 2 ^ 48 + 2 ^ 48 + 2 ^ 16 < 2 ^ 64)%N)
    by (vm_compute; reflexivity).
  nia.
Qed.

Lemma nan_mkwordN_word64 :
  forall v n,
    word64 (nan_mkwordN v n) = nan_mkwordN v n.
Proof.
  intros v n.
  unfold word64.
  rewrite N.land_ones.
  apply N.mod_small.
  exact (nan_mkwordN_lt_two64 v n).
Qed.

Print Assumptions nan_mkwordN_lt_two64.
Print Assumptions nan_mkwordN_word64.
