(** * Concrete x86 block refinement for the always-right `N = 512` run

    Specializes the generic loop-init refinement to the concrete
    always-right fixture certified in [MinskyNaN16LiteralUnifiedN]:
    the 526 bounded body iterations reach a loop frame [X], and running
    the concrete x86 block interpreter from [x86_state_of_lp] for the
    same fuel reaches an [x86_repN]-related x86 state.  The safe-run
    certificate for the literal iterations is preserved verbatim. *)

From Coq Require Import List Arith Bool Lia NArith ZArith.
Import ListNotations.

From NaNLM Require Import MinskyNaN16VM MinskyNaN16LiteralUnifiedN
  MinskyNaN16LiteralX86Invariants MinskyNaN16LiteralX86Concrete
  MinskyNaN16LiteralX86Initial MinskyNaN16LiteralX86Refine
  MinskyNaN16LiteralLoopFrameN MinskyAddressRefinement
  MinskyNaN16LiteralFlatMemory MinskyNaN16LiteralX86Output
  MinskyNaN16LiteralMachine
  MinskyNaN16LiteralLoopRep MinskyNaN16RunConcrete MinskyNaN16LiteralPuts
  MinskyNaN16LiteralRunSafeN MinskyNaN16LiteralLoopInitN
  MinskyNaN16LiteralExecN MinskyNaN16Universality MinskyLeftInfinite
  MinskyNaN16LiteralLoopRepN.

Open Scope nat_scope.

Definition always_right_loop_cfg : AddressConfig :=
  embed_config (lic_native_init always_right_rows
    lic_always_right_start 128) 0.

Theorem always_right_lp_runN_512_x86_rep :
  exists k X c' head',
    lp_runN 512 k
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128) = X /\
    LoopFrameN 512 X c' 128 1 head' /\
    c' = address_run 526 address_step_indexed always_right_loop_cfg /\
    nstate_window_rep_boundedN 512 fixture_table_base fixture_tape_base
      128 512 c' (lp_nstateN 512 X head') /\
    lp_run_safeN 512 k
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128)
      fixture_prog_full /\
    x86_repN 512 X
      (x86_run_block k
        (x86_state_of_lp
          (lp_loop_initN 512 always_right_loop_cfg 128 527 128))).
Proof.
  destruct always_right_lp_runN_512_rep as
    [k [X [c' [head' [Hrun [Hfr [Hc [Hwin Hsafe]]]]]]]].
  assert (Hn : 527 < 2 ^ 32).
  { apply Nat.lt_le_trans with (m := 2 ^ 10).
    - apply Nat.ltb_lt. vm_compute. reflexivity.
    - apply Nat.pow_le_mono_r; lia. }
  destruct (lp_loop_initN_x86_run_refines 512 always_right_loop_cfg
    128 527 128 k Hn Hsafe) as [Hx86 _].
  unfold always_right_loop_cfg in *.
  rewrite Hrun in Hx86.
  exists k, X, c', head'.
  split; [exact Hrun|].
  split; [exact Hfr|].
  split; [exact Hc|].
  split; [exact Hwin|].
  split; [exact Hsafe|exact Hx86].
Qed.

Print Assumptions always_right_lp_runN_512_x86_rep.

(** ** Projected x86 facts after the 526 body iterations

    The x86 block run inherits the literal loop-frame projections: it is
    at pc 32, the loop counter [r11] is 1, [r13] is 1, and the x86 halted
    flag is false. *)

Theorem always_right_x86_body_run_state :
  exists k X,
    lp_runN 512 k
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128) = X /\
    x_pc (x86_run_block k
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128))) = 32 /\
    x_reg (x86_run_block k
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128))) 11 =
      N.of_nat 1 /\
    x_reg (x86_run_block k
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128))) 13 =
      1%N /\
    x_halted (x86_run_block k
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128))) = false.
Proof.
  destruct always_right_lp_runN_512_x86_rep as
    [k [X [c' [head' [Hrun [Hfr [Hc [Hwin [Hsafe Hx86]]]]]]]]].
  exists k, X. split; [exact Hrun|].
  destruct Hx86 as [Hpc Hlen Hreg Hbound Hmem Hk Hhalt Hwf].
  split.
  - rewrite Hpc. exact (lfn_pc Hfr).
  - split.
    + rewrite (Hreg 11 ltac:(lia)). exact (lfn_r11 Hfr).
    + split.
      * rewrite (Hreg 13 ltac:(lia)). exact (lfn_r13 Hfr).
      * rewrite Hhalt. exact (lfn_halted Hfr).
Qed.

Print Assumptions always_right_x86_body_run_state.

(** ** Output trace of the x86 body run

    The weak-side trace refinement needs no load-address hypothesis, so
    the 526-iteration body run also records exactly the characters the
    x86 blocks emit.  The loop-entry state has empty output; the trace
    below is therefore the complete literal output of the body run. *)

Theorem always_right_x86_body_run_trace :
  exists k X,
    lp_runN 512 k
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128) = X /\
    lp_out_chars (lp_out X) =
    x86_run_trace k
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128)).
Proof.
  destruct always_right_lp_runN_512_rep as
    [k [X [c' [head' [Hrun [Hfr [Hc [Hwin Hsafe]]]]]]]].
  assert (Hn : 527 < 2 ^ 32).
  { apply Nat.lt_le_trans with (m := 2 ^ 10).
    - apply Nat.ltb_lt. vm_compute. reflexivity.
    - apply Nat.pow_le_mono_r; lia. }
  pose proof (LPReadyN_lp_loop_initN 512 always_right_loop_cfg
    128 527 128 Hn) as Hready.
  destruct Hready as [Hwf Hwords Hlen Hregs].
  assert (Hrep : x86_repN 512
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128)
      (x86_state_of_lp
        (lp_loop_initN 512 always_right_loop_cfg 128 527 128))).
  { apply x86_repN_state_of_lp.
    - exact Hlen.
    - exact Hregs.
    - unfold lp_loop_initN. cbn [lp_k]. lia.
    - exact Hwf. }
  pose proof (x86_run_trace_refines_of_ready_safeN 512 k
    (lp_loop_initN 512 always_right_loop_cfg 128 527 128)
    (x86_state_of_lp
      (lp_loop_initN 512 always_right_loop_cfg 128 527 128))
    fixture_prog_full Hrep ltac:(constructor; assumption) Hsafe) as Htrace.
  unfold always_right_loop_cfg in *.
  rewrite Hrun in Htrace.
  exists k, X. split; [exact Hrun|].
  assert (Hempty : lp_out_chars
      (lp_out (lp_loop_initN 512 always_right_loop_cfg 128 527 128)) = []).
  { reflexivity. }
  rewrite Hempty in Htrace. rewrite app_nil_l in Htrace.
  exact Htrace.
Qed.

Print Assumptions always_right_x86_body_run_trace.
