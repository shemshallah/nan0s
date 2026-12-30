(** * Round-trip facts for the native A64 `mkhead` and `cls` helpers

    Packages the algebraic header/class correspondence proved by the
    symbolic helper routines: every class below four maps to a valid
    NaN16 header and classifies back to the same class, and every valid
    header classifies to its class and reconstructs the same header. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralDecode
  MinskyNaN16LiteralA64Decode
  MinskyNaN16LiteralA64Helpers MinskyNaN16LiteralA64Cls.

Open Scope N_scope.

Lemma N_lt4_cases :
  forall c : N,
    (c < 4)%N ->
    c = 0%N \/ c = 1%N \/ c = 2%N \/ c = 3%N.
Proof.
  intros c Hc.
  pose proof (N_lt_to_nat_lt c 4%N Hc) as Hn.
  change (N.to_nat c < 4)%nat in Hn.
  assert (Hc_eq : c = N.of_nat (N.to_nat c)).
  { symmetry. apply N2Nat.id. }
  destruct (N.to_nat c) as [|n] eqn:En.
  - left. rewrite Hc_eq, En. reflexivity.
  - destruct n as [|n].
    + right; left. rewrite Hc_eq, En. reflexivity.
    + destruct n as [|n].
      * right; right; left. rewrite Hc_eq, En. reflexivity.
      * destruct n as [|n].
        -- right; right; right. rewrite Hc_eq, En. reflexivity.
        -- exfalso. lia.
Qed.

Lemma a64_head_class_roundtrip :
  forall c : N,
    (c < 4)%N ->
    a64_cls_zf (a64_mkhead_head c) = true /\
    a64_cls_success (a64_mkhead_head c) = c.
Proof.
  intros c Hc.
  destruct (N_lt4_cases c Hc) as [-> | [-> | [-> | ->]]];
    vm_compute; split; reflexivity.
Qed.

Lemma a64_class_head_roundtrip :
  forall h : N,
    h = 0x7FF1%N \/ h = 0xFFF1%N \/ h = 0x7FF8%N \/ h = 0xFFF8%N ->
    a64_cls_zf h = true /\
    a64_mkhead_head (a64_cls_success h) = h.
Proof.
  intros h Hh.
  destruct Hh as [-> | [-> | [-> | ->]]];
    vm_compute; split; reflexivity.
Qed.

Lemma a64_cls_invalid_7ff0 :
  a64_cls_zf 0x7FF0%N = false.
Proof. vm_compute. reflexivity. Qed.

Lemma a64_cls_invalid_7fff :
  a64_cls_zf 0x7FFF%N = false.
Proof. vm_compute. reflexivity. Qed.

Print Assumptions N_lt4_cases.
Print Assumptions a64_head_class_roundtrip.
Print Assumptions a64_class_head_roundtrip.
Print Assumptions a64_cls_invalid_7ff0.
Print Assumptions a64_cls_invalid_7fff.
