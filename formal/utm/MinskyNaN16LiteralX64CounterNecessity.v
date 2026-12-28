(** * Necessity of the 32-bit loop-counter bound

    [LPReadyN] requires every literal register to be below [2^32].
    Since the embedded loop initializes register 11 with [S m], any
    ready embedded initial state necessarily satisfies [S m < 2^32].
    This isolates why the remaining counter bound in the clock-window
    class cannot simply be dropped from the current 32-bit block
    semantics. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16LiteralMachine
  MinskyNaN16LiteralDecode MinskyNaN16LiteralMemory
  MinskyNaN16LiteralExecN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX64BinaryHalt
  MinskyAddressRefinement MinskyNaN16Universality.

Open Scope nat_scope.

Lemma LPReadyN_lp_loop_initN_counter_lt32 :
  forall tn c K n head,
    LPReadyN tn (lp_loop_initN tn c K n head) ->
    (n < 2 ^ 32)%nat.
Proof.
  intros tn c K n head Hready.
  pose proof (lpr_regs tn (lp_loop_initN tn c K n head) Hready) as Hregs.
  unfold LPRegsBoundedN in Hregs.
  specialize (Hregs 11 ltac:(lia)).
  unfold lp_loop_initN in Hregs.
  cbn [lp_reg] in Hregs.
  rewrite lp_loop_init_regsN_r11 in Hregs.
  pose proof (N_lt_to_nat_lt (N.of_nat n) (2 ^ 32)%N Hregs) as H.
  rewrite Nat2N.id, N_to_nat_two32 in H.
  exact H.
Qed.

Theorem LPReadyN_x64_embedded_loop_init_Sm_lt32 :
  forall tn rows c Kw m,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) ->
    (S m < 2 ^ 32)%nat.
Proof.
  intros tn rows c Kw m Hready.
  unfold x64_embedded_loop_init in Hready.
  exact (LPReadyN_lp_loop_initN_counter_lt32 tn
    (embed_config (lic_native_init rows c Kw) 0) Kw (S m) Kw Hready).
Qed.

Theorem LPReadyN_lp_loop_initN_counter_iff :
  forall tn c K n head,
    LPReadyN tn (lp_loop_initN tn c K n head) <-> (n < 2 ^ 32)%nat.
Proof.
  intros tn c K n head. split.
  - apply LPReadyN_lp_loop_initN_counter_lt32.
  - apply LPReadyN_lp_loop_initN.
Qed.

Theorem LPReadyN_x64_embedded_loop_init_Sm_iff :
  forall tn rows c Kw m,
    LPReadyN tn (x64_embedded_loop_init tn rows c Kw m) <->
    (S m < 2 ^ 32)%nat.
Proof.
  intros tn rows c Kw m.
  unfold x64_embedded_loop_init. split.
  - apply LPReadyN_x64_embedded_loop_init_Sm_lt32.
  - intro H. apply LPReadyN_lp_loop_initN. exact H.
Qed.

Print Assumptions LPReadyN_lp_loop_initN_counter_lt32.
Print Assumptions LPReadyN_lp_loop_initN_counter_iff.
Print Assumptions LPReadyN_x64_embedded_loop_init_Sm_iff.
Print Assumptions LPReadyN_x64_embedded_loop_init_Sm_lt32.
