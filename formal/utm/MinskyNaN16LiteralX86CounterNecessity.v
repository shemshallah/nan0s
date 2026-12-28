(** * Necessity of the 32-bit counter bound at the x86 block level

    [x86_repN] requires every represented literal register to be below
    [2^32].  Since loop entry initializes register 11 with the counter,
    any x86 representation of an initialized loop state forces that
    counter below [2^32]. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralFlatMemory
  MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralX86Refine.

Open Scope nat_scope.

Lemma x86_repN_lp_loop_initN_counter_lt32 :
  forall tn c K n head st,
    x86_repN tn (lp_loop_initN tn c K n head) st ->
    (n < 2 ^ 32)%nat.
Proof.
  intros tn c K n head st Hrep.
  destruct Hrep as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  specialize (Hbound 11 ltac:(lia)).
  unfold lp_loop_initN in Hbound.
  cbn [lp_reg] in Hbound.
  rewrite lp_loop_init_regsN_r11 in Hbound.
  pose proof (N_lt_to_nat_lt (N.of_nat n) (2 ^ 32)%N Hbound) as Hnat.
  rewrite Nat2N.id, N_to_nat_two32 in Hnat.
  exact Hnat.
Qed.

Corollary x86_repN_lp_loop_initN_Sm_lt32 :
  forall tn c K m head st,
    x86_repN tn (lp_loop_initN tn c K (S m) head) st ->
    (S m < 2 ^ 32)%nat.
Proof.
  intros tn c K m head st Hrep.
  exact (x86_repN_lp_loop_initN_counter_lt32 tn c K (S m) head st Hrep).
Qed.

Print Assumptions x86_repN_lp_loop_initN_counter_lt32.
Print Assumptions x86_repN_lp_loop_initN_Sm_lt32.
