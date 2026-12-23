(** * Initial x86 state relation for the literal executor

    [x86_state_of_lp] embeds any literal [LPState] into the word-level
    x86 state used by Track D, and [x86_repN_state_of_lp] proves the
    guest representation relation when the literal register file has
    sixteen entries, all raw registers fit in 32 bits, [lp_k] is a valid
    two-bit flag word, and the memory satisfies [MemP_wfN]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralMachine
  MinskyNaN16LiteralMemory MinskyNaN16LiteralDecode
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86
  MinskyNaN16LiteralX86Refine.

Open Scope nat_scope.

Definition x86_state_of_lp (L : LPState) : X86State :=
  {| x_pc := lp_pc L;
     x_reg := fun i => lget_regN (lp_reg L) i;
     x_mem := flat_bytes (flat_wordsN (lp_mem L));
     x_zf := Nat.eqb ((lp_k L / 2) mod 2) 1;
     x_cf := Nat.eqb (lp_k L mod 2) 1;
     x_sf := false;
     x_halted := lp_halted L |}.

Lemma pack_k_bits_of_lt4 :
  forall k,
    k < 4 ->
    pack_k (Nat.eqb ((k / 2) mod 2) 1)
           (Nat.eqb (k mod 2) 1) = k.
Proof.
  intros k Hk.
  destruct k as [|[|[|[|k]]]]; try reflexivity; lia.
Qed.

Lemma x86_repN_state_of_lp :
  forall tn L,
    List.length (lp_reg L) = 16 ->
    (forall i, i < 16 -> (lget_regN (lp_reg L) i < 2 ^ 32)%N) ->
    lp_k L < 4 ->
    MemP_wfN tn (lp_mem L) ->
    x86_repN tn L (x86_state_of_lp L).
Proof.
  intros tn L Hlen Hbound Hk Hwf.
  constructor.
  - reflexivity.
  - exact Hlen.
  - intros i Hi. reflexivity.
  - intros i Hi. exact (Hbound i Hi).
  - reflexivity.
  - unfold x86_state_of_lp. cbn.
    apply pack_k_bits_of_lt4. exact Hk.
  - reflexivity.
  - exact Hwf.
Qed.

Print Assumptions x86_repN_state_of_lp.
