From Coq Require Import List Arith Bool Lia NArith ZArith String.
Import ListNotations.
Open Scope nat_scope.
From NaNLM Require Import MinskyNaN16LiteralLoopRep MinskyAddressRefinement
  MinskyLeftInfinite MinskyNaN16Universality.

Lemma probe_halted_562 :
  a_halted (address_run 562 address_step_indexed
    (embed_config (lic_native_init always_right_rows
      lic_always_right_start 128) 0)) = true.
Proof. vm_compute. reflexivity. Qed.
