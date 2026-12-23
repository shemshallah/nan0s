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
